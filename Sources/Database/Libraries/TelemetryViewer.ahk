;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - Telemetry Viewer                ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2027) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\..\Framework\Extensions\Task.ahk"
#Include "..\..\Framework\Extensions\HTMLViewer.ahk"
#Include "..\..\Framework\Extensions\GDIP.ahk"
#Include "SessionDatabase.ahk"
#Include "SessionDatabaseBrowser.ahk"
#Include "TelemetryCollector.ahk"
#Include "TelemetryAnalyzer.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                          Public Classes Section                         ;;;
;;;-------------------------------------------------------------------------;;;

class TelemetryChart {
	iTelemetryViewer := false

	iChartArea := false

	iWidthZoom := 100
	iHeightZoom := 100

	TelemetryViewer {
		Get {
			return this.iTelemetryViewer
		}
	}

	Window {
		Get {
			return this.TelemetryViewer.Window
		}
	}

	ChartArea {
		Get {
			return this.iChartArea
		}
	}

	WidthZoom {
		Get {
			return this.iWidthZoom
		}

		Set {
			return (this.iWidthZoom := value)
		}
	}

	HeightZoom {
		Get {
			return this.iHeightZoom
		}

		Set {
			return (this.iHeightZoom := value)
		}
	}

	__New(telemetryViewer, chartArea := false) {
		this.iTelemetryViewer := telemetryViewer
		this.iChartArea := chartArea
	}

	showTelemetryChart(cluster, channels, lapFileName, referenceLapFileName := false, distanceCorrection := 0) {
		eventHandler(event, arguments*) {
			local telemetryViewer := this.TelemetryViewer
			local row := false
			local data, posX

			try {
				if (event = "Select") {
					row := string2Values(";", arguments[1])

					if ((row.Length > 0) && (StrLen(Trim(row[1])) > 0)) {
						row := string2Values("|", row[1])[1]

						if isNumber(row) {
							row := (row + 1)

							data := telemetryViewer.Data

							if data.Has(telemetryViewer.SelectedLap[true]) {
								data := data[telemetryViewer.SelectedLap[true]]

								if (data.Length > 1000)
									row *= (Round(data.Length / 1000) + 1)

								this.selectRow(row)

								if (data.Has(row) && (data[row].Length > 11)) {
									posX := data[row][12]

									if isNumber(posX) {
										if telemetryViewer.TrackMap
											telemetryViewer.TrackMap.updateTrackPosition(posX, data[row][13])

										if telemetryViewer.SuspensionInspector
											telemetryViewer.SuspensionInspector.positionSelected(posX, data[row][13])
									}
								}
							}
						}
					}
				}
			}
			catch Any as exception {
				logError(exception)
			}
		}

		if this.ChartArea {
			this.ChartArea.document.open()
			this.ChartArea.document.write(this.createTelemetryChart(cluster, channels, lapFileName, referenceLapFileName, distanceCorrection))
			this.ChartArea.document.close()

			this.ChartArea.document.parentWindow.eventHandler := eventHandler
		}
	}

	createTelemetryChart(cluster, channels, lapFileName, referenceLapFileName := false
					   , distanceCorrection := 0, margin := 0, hScale := 1, wScale := 1) {
		local chartArea := this.ChartArea
		local key := (lapFileName . referenceLapFileName . values2String(".", distanceCorrection, margin
																		    , hScale, wScale))
		local channelCount := choose(channels, (c) => (c != "|")).Length
		local lapTelemetry := []
		local referenceLapTelemetry := false
		local html := ""
		local chartAreas := []
		local chartFunctions := []
		local areaWidth, areaHeight, width, height
		local clusterIndex, currentCluster, clusterChannels, drawChartFunction
		local before, after, margins
		local entry, index, field, running, count

		static drawerCache := Cache(3)
		static lastCluster := false
		static lastChannels := false
		static lastWidth := 0
		static lastHeight := 0
		static lastWidthZoom := 0
		static lastHeightZoom := 0

		areaWidth := (chartArea ? chartArea.getWidth() : 0)
		areaHeight := (chartArea ? chartArea.getHeight() : 0)

		if ((cluster != lastCluster) || (channels != lastChannels)
									 || (areaWidth != lastWidth)
									 || (areaHeight != lastHeight)
									 || (this.WidthZoom != lastWidthZoom)
									 || (this.HeightZoom != lastHeightZoom))
			drawerCache.Clear()

		lastCluster := cluster
		lastChannels := channels
		lastWidth := areaWidth
		lastHeight := areaHeight

		if chartArea {
			if drawerCache.Has(key) {
				if isDebug()
					logMessage(kLogDebug, "Cache hit in TelemetryViewer.createTelemetryChart...")

				chartFunctions := drawerCache[key]

				chartAreas := chartFunctions[2]
				chartFunctions := chartFunctions[1]
			}
			else {
				if isDebug()
					logMessage(kLogDebug, "Cache miss in TelemetryViewer.createTelemetryChart...")

				if lapFileName
					lapTelemetry := this.TelemetryViewer.loadData(lapFileName)

				if referenceLapFileName {
					referenceLapTelemetry := Map()

					loop Read, referenceLapFileName {
						entry := string2Values(";", A_LoopReadLine)

						running := kNull

						for index, value in entry {
							if (InStr(value, ":")) {
								value := string2Values(":", value)

								value := ((value[1] * 60000) + (StrReplace(value[2], ",", ".") * 1000))
							}

							if !isNumber(value)
								entry[index] := kNull
							else if (index = 1)
								running := entry[index] := (Round((entry[index] + distanceCorrection) / 7.5) * 7.5)
						}

						referenceLapTelemetry[running] := entry
					}
				}

				loop cluster {
					currentCluster := 1
					clusterIndex := A_index

					clusterChannels := choose(collect(channels, (c) {
						if (c = "|")
							currentCluster += 1
						else if (clusterIndex = currentCluster)
							return c

						return false
					}), (c) => c)

					if (clusterChannels.Length > 0) {
						width := ((areaWidth - 4) / 100 * this.WidthZoom * wScale)
						height := ((areaHeight - 4) / 100 * this.HeightZoom * hScale) * (clusterChannels.Length / channelCount)

						chartAreas.Push(this.createChannelChart(width, height, A_Index, clusterChannels
															  , lapTelemetry, referenceLapTelemetry, &drawChartFunction))
						chartFunctions.Push(drawChartFunction)
					}
				}

				drawerCache[key] := Values(chartFunctions, chartAreas)
			}

			before := "
			(
				<meta charset='utf-8'>
				<head>
					<style>
						.headerStyle { height: 25; font-size: 11px; font-weight: 500; background-color: #%headerBackColor%; }
						.rowStyle { font-size: 11px; color: #%fontColor%; background-color: #%evenRowBackColor%; }
						.oddRowStyle { font-size: 11px; color: #%fontColor%; background-color: #%oddRowBackColor%; }
					</style>
					%chartScript%
					<script type="text/javascript">
						%chartLoad%
			)"

			before := substituteVariables(before, {chartScript: getGoogleChartsScriptTag()
												 , chartLoad: getGoogleChartsLoadStatement("drawChart"
																						 , "corechart", "table", "scatter")
												 , fontColor: this.Window.Theme.TextColor
												 , headerBackColor: this.Window.Theme.ListBackColor["Header"]
												 , evenRowBackColor: this.Window.Theme.ListBackColor["EvenRow"]
												 , oddRowBackColor: this.Window.Theme.ListBackColor["OddRow"]})

			after := "
			(
					</script>
				</head>
			)"

			margins := substituteVariables("style='overflow: auto' leftmargin='%margin%' topmargin='%margin%' rightmargin='%margin%' bottommargin='%margin%'"
										 , {margin: margin})

			before .= "`n function drawChart() {"

			loop chartFunctions.Length
				before .= (" drawChart" . A_Index . "();")

			before .= " }`n"

			before .= "`n function selectTelemetry(row) {"

			loop chartFunctions.Length
				before .= (" selectTelemetry" . A_Index . "(row);")

			before .= " }`n"

			return ("<html>" . before . values2String(A_Space, chartFunctions*) . after . "<body style='background-color: #" . this.Window.AltBackColor . "' " . margins . "><style> div, table { color: '" . this.Window.Theme.TextColor . "'; font-family: Arial, Helvetica, sans-serif; font-size: 11px }</style><style> #header { font-size: 12px; } table, p, div { color: #" . this.Window.Theme.TextColor . " } </style>" . values2String("", chartAreas*) . "</body></html>")
		}
		else
			return "<html></html>"
	}

	createChannelChart(width, height, cluster, channels, lapTelemetry, referenceLapTelemetry, &drawChartFunction) {
		local channelsCount := channels.Length
		local channelsEstate := 0
		local axisCount := 0
		local currentCluster := 1
		local ignore, index, offset, data, refData, axes, color, running, refRunning, values
		local theChannel, theName, theIndex, theValue, theConverter, theMinValue, minValue, maxValue, spread
		local count, first

		channels := collect(channels, (c) {
			local minValues := []
			local maxValues := []

			c := c.Clone()

			channelsEstate += c.Size

			c.MinValue := kUndefined
			c.MaxValue := kUndefined

			axisCount += c.Indices.Length

			return c
		})

		drawChartFunction := ("function drawChart" . cluster . "() {`nvar data = new google.visualization.DataTable();")

		drawChartFunction .= ("`ndata.addColumn('number', '" . translate("Distance") . "');")

		if referenceLapTelemetry
			for ignore, theChannel in channels
				for ignore, theName in theChannel.Channels
					drawChartFunction .= ("`ndata.addColumn('number', '" . translate(theName) . translate(" (Reference)") . "');")

		for ignore, theChannel in channels
			for ignore, theName in theChannel.Channels
				drawChartFunction .= ("`ndata.addColumn('number', '" . translate(theName) . "');")

		drawChartFunction .= "`ndata.addRows(["

		first := true

		if (lapTelemetry.Length > 1000) {
			count := 0
			skip := Round(lapTelemetry.Length / 1000)
		}

		for ignore, data in lapTelemetry {
			if first {
				first := false

				continue
			}
			else {
				if (isSet(count) && (++count != 1)) {
					if (count > skip)
						count := 0

					continue
				}

				if (A_Index > 2)
					drawChartFunction .= ", "
			}

			running := data[1]
			refRunning := kNull

			if referenceLapTelemetry {
				refRunning := (Round(running / 7.5) * 7.5)

				if !referenceLapTelemetry.Has(refRunning)
					refRunning := kNull
			}

			values := []

			if (refRunning != kNull) {
				refData := referenceLapTelemetry[refRunning]

				for ignore, theChannel in channels
					if theChannel.HasProp("Function") {
						theValue := theChannel.Function.Call(refData)

						if isNumber(theValue)
							if (theChannel.MinValue = kUndefined) {
								theChannel.MinValue := theValue
								theChannel.MaxValue := theValue
							}
							else {
								theChannel.MinValue := Min(theChannel.MinValue, theValue)
								theChannel.MaxValue := Max(theChannel.MaxValue, theValue)
							}

						values.Push(theValue)
					}
					else
						for ignore, theIndex in theChannel.Indices
							if refData.Has(theIndex) {
								if theChannel.HasProp("Converter")
									theValue := theChannel.Converter[A_Index](refData[theIndex])
								else
									theValue := refData[theIndex]

								if isNumber(theValue)
									if (theChannel.MinValue = kUndefined) {
										theChannel.MinValue := theValue
										theChannel.MaxValue := theValue
									}
									else {
										theChannel.MinValue := Min(theChannel.MinValue, theValue)
										theChannel.MaxValue := Max(theChannel.MaxValue, theValue)
									}

								values.Push(theValue)
							}
							else
								values.Push(kNull)
			}
			else if referenceLapTelemetry
				loop channels.Length
					loop channels[A_Index].Indices.Length
						values.Push(kNull)

			for ignore, theChannel in channels
				if theChannel.HasProp("Function") {
					theValue := theChannel.Function.Call(data)

					if isNumber(theValue)
						if (theChannel.MinValue = kUndefined) {
							theChannel.MinValue := theValue
							theChannel.MaxValue := theValue
						}
						else {
							theChannel.MinValue := Min(theChannel.MinValue, theValue)
							theChannel.MaxValue := Max(theChannel.MaxValue, theValue)
						}

					values.Push(theValue)
				}
				else
					for ignore, theIndex in theChannel.Indices
						if data.Has(theIndex) {
							if theChannel.HasProp("Converter")
								theValue := theChannel.Converter[A_Index](data[theIndex])
							else
								theValue := data[theIndex]

							if isNumber(theValue)
								if (theChannel.MinValue = kUndefined) {
									theChannel.MinValue := theValue
									theChannel.MaxValue := theValue
								}
								else {
									theChannel.MinValue := Min(theChannel.MinValue, theValue)
									theChannel.MaxValue := Max(theChannel.MaxValue, theValue)
								}

							values.Push(theValue)
						}
						else
							values.Push(kNull)

			drawChartFunction .= ("[" . running . ", " . values2String(", ", values*) . "]")
		}

		axes := "series: { "

		index := 0

		if referenceLapTelemetry {
			color := this.Window.Theme.TextColor["Disabled"]

			loop axisCount {
				if (index > 0)
					axes .= ", "

				axes .= (index . ": {targetAxisIndex: " . (A_Index - 1) . ", color: '" . color . "'}")

				index += 1
			}
		}

		loop axisCount {
			if (index > 0)
				axes .= ", "

			axes .= (index . ": {targetAxisIndex: " . (A_Index - 1) . "}")

			index += 1
		}

		axes .= " },`nhAxes: { gridlines: { count: 0 }, ticks: []}, vAxes: { "

		index := 0

		if referenceLapTelemetry {
			for ignore, theChannel in channels {
				offset := (A_Index - 1)

				minValue := theChannel.MinValue

				loop theChannel.Indices.Length {
					if (index > 0)
						axes .= ", "

					axes .= (index . ": { baselineColor: '" . this.Window.AltBackColor . "', viewWindowMode: 'maximized', gridlines: { count: 0 }, ticks: []")

					if (minValue != kUndefined) {
						maxValue := theChannel.MaxValue
						spread := (maxValue - minValue)

						axes .= (", minValue: " . (minValue - ((channelsCount - offset - 1) * spread / theChannel.Size)) . ", maxValue: " . (maxValue + (offset * spread / theChannel.Size)))
					}

					axes .= " }"

					index += 1
				}
			}
		}

		for ignore, theChannel in channels {
			offset := (A_Index - 1)

			minValue := theChannel.MinValue

			loop theChannel.Indices.Length {
				if (index > 0)
					axes .= ", "

				axes .= (index . ": { baselineColor: '" . this.Window.AltBackColor . "', gridlines: { count: 0 }, viewWindowMode: 'maximized', ticks: []")

				if (minValue != kUndefined) {
					maxValue := theChannel.MaxValue
					spread := (maxValue - minValue)

					axes .= (", minValue: " . (minValue - ((channelsCount - offset - 1) * spread / theChannel.Size)) . ", maxValue: " . (maxValue + (offset * spread / theChannel.Size)))
				}

				axes .= " }"

				index += 1
			}
		}

		axes .= " }"

		drawChartFunction .= ("]);`nvar options = { interpolateNulls: true, " . axes . ", legend: { position: 'bottom', textStyle: { color: '" . this.Window.Theme.TextColor . "'} }, chartArea: { left: '2%', top: '5%', right: '2%', bottom: '10%' }, backgroundColor: '" . this.Window.AltBackColor . "' };`n")

		drawChartFunction .= ("`nvar chart = new google.visualization.LineChart(document.getElementById('chart" . cluster . "')); chart.draw(data, options); document.telemetryChart" . cluster . " = chart;")
		drawChartFunction .= "`nfunction selectHandler(e) { var cSelection = chart.getSelection(); var selection = ''; for (var i = 0; i < cSelection.length; i++) { var item = cSelection[i]; if (i > 0) selection += ';'; selection += (item.row + '|' + item.column); } try { eventHandler('Select', selection); } catch(e) {} }"

		drawChartFunction .= "`ngoogle.visualization.events.addListener(chart, 'select', selectHandler); }"

		drawChartFunction .= ("`nfunction selectTelemetry" . cluster . "(row) {`ndocument.telemetryChart" . cluster . ".setSelection([{row: row, column: null}]); }")

		return ("<div id=`"chart" . cluster . "`" style=`"width: " . Round(width) . "px; height: " . Round(height) . "px`"></div>")
	}

	selectRow(row, scale := true) {
		local data := this.TelemetryViewer.Data[this.TelemetryViewer.SelectedLap[true]]
		local settings, x, chartRow

		static htmlViewer := false

		if !htmlViewer {
			settings := readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))

			htmlViewer := getMultiMapValue(settings, "HTML", "Viewer." . StrSplit(A_ScriptName, ".")[1]
												   , getMultiMapValue(settings, "HTML", "Viewer.*"
																			  , getMultiMapValue(settings, "HTML", "Viewer", "IE11")))
		}

		if (scale && (data.Length > 1000))
			chartRow := Round(row / (Round(data.Length / 1000) + 1))
		else
			chartRow := row

		if (htmlViewer = "WebView2") {
			; this.ChartArea.HTMLViewer.WebView2.Core().ExecuteScript("selectTelemetry(" . chartRow . ")", false)
		}
		else
			this.ChartArea.document.parentWindow.selectTelemetry(chartRow)

		if (data.Has(row) && (data[row].Length > 11)) {
			x := data[row][12]

			if isNumber(x)
				this.TelemetryViewer.showSectionInfo(x, data[row][13], true)
		}
	}

	selectPosition(posX, posY, threshold := 40) {
		local telemetryViewer := this.TelemetryViewer
		local data := telemetryViewer.Data[this.TelemetryViewer.SelectedLap[true]]
		local lastX := kUndefined
		local lastY := kUndefined
		local row := false
		local coordX, coordY, dx, dy, deltaX, deltaY, row

		if telemetryViewer.TrackMap
			threshold /= (telemetryViewer.TrackMap.Window["zoomEdit"].Value / 100)

		if ((data.Length > 0) && data[1].Length > 11) {
			loop data.Length {
				coordX := data[A_Index][12]
				coordY := data[A_Index][13]

				dX := Abs(coordX - posX)
				dY := Abs(coordY - posY)

				if ((dX <= threshold) && (dY <= threshold) && ((lastX == kUndefined) || ((dx + dy) < (deltaX + deltaY)))) {
					lastX := coordX
					lastY := coordY
					deltaX := dX
					deltaY := dY

					row := A_Index
				}
			}

			if row
				this.selectRow(row - 1)
		}

		if telemetryViewer.SuspensionInspector
			telemetryViewer.SuspensionInspector.positionSelected(posX, posY)
	}
}

class TelemetryViewer {
	iManager := false

	iTelemetryDirectory := false
	iTelemetryCollector := false

	iOwnedTelemetryCollector := true

	iCollectingNotifier := false

	iWindow := false

	iTelemetryChart := false

	iMode := "Last"

	iLaps := []
	iImportedLaps := []

	iLap := false
	iReferenceLap := false

	iDistanceCorrection := 0

	iCollect := false
	iSynchronize := false
	iSuspension := false

	iSynchronizeTask := false

	iSuspensionInspector := false
	iTrackMap := false

	iData := Cache(4)

	iLayouts := CaseInsensitiveMap()
	iSelectedLayout := false

	iTelemetryCache := Cache(2)

	class TelemetryViewerWindow extends Window {
		iViewer := false
		iActivationTask := false

		__New(viewer, arguments*) {
			local lastButton := A_TickCount
			local lastActivation := A_TickCount

			this.iViewer := viewer

			this.iActivationTask := PeriodicTask(() {
										local ignore, button

										try {
											for ignore, button in ["LButton", "MButton", "RButton"]
												if GetKeyState(button) {
													lastButton := A_TickCount

													return
												}

											if (WinActive(this) && (A_TickCount > (lastButton + 5000)))
												if (A_TickCount > (lastActivation + 2000)) {
													lastActivation := A_TickCount

													Task.startTask(() => SectionInfoViewer.bringToFront())
												}
											}
											catch Any as exception {
												logError(exception)

												this.iActivationTask.stop()
											}
									}, 50, kInterruptPriority)

			this.iActivationTask.start()

			super.__New(arguments*)
		}

		Close(*) {
			this.iActivationTask.stop()
			this.iViewer.close()
		}
	}

	class TelemetryViewerResizer extends Window.Resizer {
		iTelemetryViewer := false
		iRedraw := false

		__New(telemetryViewer, arguments*) {
			this.iTelemetryViewer := telemetryViewer

			super.__New(telemetryViewer.Window, arguments*)

			Task.startTask(ObjBindMethod(this, "RedrawHTMLViewer"), 500, kHighPriority)
		}

		Resize(deltaWidth, deltaHeight) {
			this.iRedraw := true
		}

		RedrawHTMLViewer() {
			if this.iRedraw
				try {
					local ignore, button

					for ignore, button in ["LButton", "MButton", "RButton"]
						if GetKeyState(button)
							return Task.CurrentTask

					this.iRedraw := false

					this.iTelemetryViewer.TelemetryChart.ChartArea.Resized()

					Task.startTask(ObjBindMethod(this.iTelemetryViewer, "updateTelemetryChart", true))
				}
				catch Any as exception {
					logError(exception)

					return false
				}
				finally {
					this.iRedraw := false
				}

			return Task.CurrentTask
		}
	}

	Manager {
		Get {
			return this.iManager
		}
	}

	TelemetryDirectory {
		Get {
			return this.iTelemetryDirectory
		}
	}

	Mode {
		Get {
			return this.iMode
		}
	}

	TelemetryCollector[detach := false] {
		Get {
			this.iOwnedTelemetryCollector := (this.iTelemetryCollector && detach)

			return this.iTelemetryCollector
		}
	}

	Window {
		Get {
			return this.iWindow
		}
	}

	CollectingNotifier {
		Get {
			return this.iCollectingNotifier
		}
	}

	Control[name] {
		Get {
			return this.Window[name]
		}
	}

	TelemetryChart {
		Get {
			return this.iTelemetryChart
		}
	}

	Laps {
		Get {
			return this.iLaps
		}

		Set {
			return (this.iLaps := value)
		}
	}

	ImportedLaps {
		Get {
			return this.iImportedLaps
		}

		Set {
			return (this.iImportedLaps := value)
		}
	}

	SelectedLap[path := false] {
		Get {
			if isNumber(this.iLap)
				return (this.iLap ? (path ? (this.TelemetryDirectory . "Lap " . this.iLap . ".telemetry")
										  : this.iLap)
								  : false)
			else
				return (path ? this.iLap[5] : this.iLap)
		}

		Set {
			this.iLap := value

			this.selectedLapChanged()

			return value
		}
	}

	SelectedReferenceLap[path := false] {
		Get {
			if isNumber(this.iReferenceLap)
				return (this.iReferenceLap ? (path ? (this.TelemetryDirectory . "Lap " . this.iReferenceLap . ".telemetry")
												   : this.iReferenceLap)
										   : false)
			else
				return (path ? this.iReferenceLap[5] : this.iReferenceLap)
		}

		Set {
			this.iReferenceLap := value

			this.updateTelemetryChart(true)

			return value
		}
	}

	TelemetryCache {
		Get {
			return this.iTelemetryCache

		}
	}

	DistanceCorrection {
		Get {
			return this.iDistanceCorrection
		}
	}

	Collect {
		Get {
			return this.iCollect
		}
	}

	Synchronize {
		Get {
			return this.iSynchronize
		}
	}

	Suspension {
		Get {
			return this.iSuspension
		}
	}

	SynchronizeTask {
		Get {
			return this.iSynchronizeTask
		}
	}

	SuspensionInspector {
		Get {
			return this.iSuspensionInspector
		}
	}

	TrackMap {
		Get {
			return this.iTrackMap
		}
	}

	Layouts {
		Get {
			return this.iLayouts
		}
	}

	SelectedLayout {
		Get {
			return this.iSelectedLayout
		}
	}

	Data[key?] {
		Get {
			return (isSet(key) ? this.iData[key] : this.iData)
		}

		Set {
			return (isSet(key) ? (this.iData[key] := value) : (this.iData := value))
		}
	}

	__New(manager, directory, synchronize := true, collect := true, suspension := false) {
		this.iManager := manager
		this.iTelemetryDirectory := (normalizeDirectoryPath(directory) . "\")

		this.iSynchronize := synchronize
		this.iCollect := collect
		this.iSuspension := suspension

		this.iMode := getSetting("Telemetry Viewer", "Mode", "Last")

		this.loadLayouts()
	}

	loadLayouts() {
		local configuration := readMultiMap(kUserConfigDirectory . "Telemetry.layouts")
		local layouts := CaseInsensitiveMap()
		local name, definition, ignore, button, clusterCount

		if (configuration.Count > 0)
			for name, definition in getMultiMapValues(configuration, "Layouts")
				try {
					clusterCount := 1

					layouts[name] := {Name: name
									, WidthZoom: getMultiMapValue(configuration, "Zoom", name . ".Width", 100)
									, HeightZoom: getMultiMapValue(configuration, "Zoom", name . ".Height", 100)
									, Channels: choose(collect(string2Values(",", definition), (name) {
														   if (name = "|") {
															   clusterCount += 1

															   return name
														   }
														   else
															   return choose(kTelemetryChannels, (c) => c.Name = name)[1]
													   })
													 , (c) => ((c = "|") ? c : c.HasProp("Size")))}

					layouts[name].Cluster := clusterCount
				}
				catch Any as exception {
					logError(exception)
				}

		if (layouts.Count = 0)
			layouts := CaseInsensitiveMap(translate("Standard")
									, {Name: translate("Standard")
									 , WidthZoom: 100, HeightZoom: 100
									 , Cluster: 1
									 , Channels: choose(kTelemetryChannels
													  , (c) => (!inList(["Speed", "Throttle", "Brake", "TC", "ABS"
																	   , "Long G", "Lat G", "YawRate"
																	   , "SuspDefl FL", "SuspDefl FR"
																	   , "SuspDefl RL", "SuspDefl RR"], c.Name) && c.HasProp("Size")))})

		this.iLayouts := layouts
		this.iSelectedLayout := getMultiMapValue(configuration, "Selected", "Layout", translate("Standard"))

		if !layouts.Has(this.iSelectedLayout)
			if layouts.Has(translate("Standard"))
				this.iSelectedLayout := translate("Standard")
			else
				this.iSelectedLayout := getKeys(layouts)[1]
	}

	saveLayouts() {
		local configuration := newMultiMap()
		local name, layout

		for name, layout in this.Layouts {
			setMultiMapValue(configuration, "Layouts", name, values2String(",", collect(layout.Channels, (c) => ((c = "|") ? c : c.Name))*))

			setMultiMapValue(configuration, "Zoom", name . ".Width", layout.WidthZoom)
			setMultiMapValue(configuration, "Zoom", name . ".Height", layout.HeightZoom)
		}

		setMultiMapValue(configuration, "Selected", "Layout", this.SelectedLayout)

		writeMultiMap(kUserConfigDirectory . "Telemetry.layouts", configuration)
	}

	createGui() {
		local viewerGui := TelemetryViewer.TelemetryViewerWindow(this, {Descriptor: "Telemetry Browser", Closeable: true, Resizeable:  "Deferred"})
		local viewerControl

		changeWidthZoom(*) {
			this.TelemetryChart.WidthZoom := viewerGui["zoomWSlider"].Value

			this.Layouts[this.SelectedLayout].WidthZoom := this.TelemetryChart.WidthZoom

			this.saveLayouts()

			this.updateTelemetryChart(true)
		}

		changeHeightZoom(*) {
			this.TelemetryChart.HeightZoom := viewerGui["zoomHSlider"].Value

			this.Layouts[this.SelectedLayout].HeightZoom := this.TelemetryChart.HeightZoom

			this.saveLayouts()

			this.updateTelemetryChart(true)
		}

		chooseLap(*) {
			local lap := viewerGui["lapDropDown"].Text
			local chosen

			if (lap != translate("---------------------------------------------") . translate("---------------------------------------------"))
				if (viewerGui["lapDropDown"].Value <= this.Laps.Length)
					this.selectLap(string2Values(":", lap)[1])
				else {
					chosen := viewerGui["lapDropDown"].Value

					if (this.Laps.Length > 0)
						chosen -= (this.Laps.Length + 1)

					this.selectLap(this.ImportedLaps[chosen])
				}
		}

		chooseReferenceLap(*) {
			local chosen := viewerGui["referenceLapDropDown"].Value
			local lap := viewerGui["referenceLapDropDown"].Text

			if (chosen = 1)
				this.selectReferenceLap(false)
			else if (lap != translate("---------------------------------------------") . translate("---------------------------------------------")) {
				chosen -= 1

				if (chosen <= this.Laps.Length)
					this.selectReferenceLap(string2Values(":", lap)[1])
				else {
					if (this.Laps.Length > 0)
						chosen -= (1 + this.Laps.Length)

					this.selectReferenceLap(this.ImportedLaps[chosen])
				}
			}
		}

		deleteLap(*) {
			local all := (this.Collect && GetKeyState("Ctrl"))
			local msgResult

			if this.SelectedLap {
				if isNumber(this.SelectedLap) {
					msgResult := withBlockedWindows(MsgDlg, translate("Do you really want to delete the selected data?")
														  , translate("Delete")
														  , {Options: 262436, Mode: "Question"
														   , Buttons: collect(["Yes", "No"], translate)})

					if (msgResult = translate("Yes"))
						if all
							this.clear()
						else
							this.deleteLap()
				}
				else if all
					this.clear()
				else
					this.deleteLap()
			}
		}

		loadLap(*) {
			this.loadLap()
		}

		saveLap(*) {
			this.saveLap()
		}

		openTrackMap(*) {
			this.openTrackMap()
		}

		openSuspensionInspector(*) {
			this.openSuspensionInspector()
		}

		selectLayout(*) {
			local configuration := readMultiMap(kUserConfigDirectory . "Telemetry.layouts")

			this.iSelectedLayout := viewerGui["layoutDropDown"].Text

			this.TelemetryChart.WidthZoom := this.Layouts[this.SelectedLayout].WidthZoom
			this.TelemetryChart.HeightZoom := this.Layouts[this.SelectedLayout].HeightZoom

			this.Window["zoomWSlider"].Value := this.TelemetryChart.WidthZoom
			this.Window["zoomHSlider"].Value := this.TelemetryChart.HeightZoom

			setMultiMapValue(configuration, "Selected", "Layout", this.SelectedLayout)

			writeMultiMap(kUserConfigDirectory . "Telemetry.layouts", configuration)

			this.updateTelemetryChart(true)
		}

		editLayouts(*) {
			local selectedLayout := this.SelectedLayout
			local newLayouts := editLayoutSettings(this, this.Layouts, &selectedLayout)

			if newLayouts {
				this.iLayouts := newLayouts
				this.iSelectedLayout := selectedLayout

				viewerGui["layoutDropDown"].Delete()
				viewerGui["layoutDropDown"].Add(getKeys(newLayouts))

				newLayouts := getKeys(newLayouts)

				this.iSelectedLayout := newLayouts[inList(newLayouts, this.SelectedLayout) || inList(newLayouts, translate("Standard")) || 1]

				this.TelemetryChart.WidthZoom := this.Layouts[this.SelectedLayout].WidthZoom
				this.TelemetryChart.HeightZoom := this.Layouts[this.SelectedLayout].HeightZoom

				viewerGui["zoomWSlider"].Value := this.TelemetryChart.WidthZoom
				viewerGui["zoomHSlider"].Value := this.TelemetryChart.HeightZoom

				viewerGui["layoutDropDown"].Choose(inList(newLayouts, this.SelectedLayout))

				this.saveLayouts()

				this.updateTelemetryChart(true)
			}
		}

		shiftLeft(*) {
			this.iDistanceCorrection -= (GetKeyState("Ctrl") ? (GetKeyState("Shift") ? 50 : 10) : 1)

			this.updateTelemetryChart(true)
		}

		shiftRight(*) {
			this.iDistanceCorrection += (GetKeyState("Ctrl") ? (GetKeyState("Shift") ? 50 : 10) : 1)

			this.updateTelemetryChart(true)
		}

		this.iWindow := viewerGui

		viewerGui.SetFont("s10 Bold", "Arial")

		viewerGui.Add("Text", "w696 H:Center Center", translate("Modular Simulator Controller System")).OnEvent("Click", moveByMouse.Bind(viewerGui, "Telemetry Browser"))

		viewerGui.SetFont("s9 Norm", "Arial")

		viewerGui.Add("Documentation", "x201 YP+20 w351 H:Center Center", translate("Telemetry Viewer")
					 , "https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Database#telemetry-viewer")

		button := viewerGui.Add("Button", "x683 yp+5 w23 h23 X:Move" . (!this.Collect ? " Disabled" : ""))
		button.OnEvent("Click", (*) {
			local provider := getSetting("Telemetry Viewer", "Provider", "Internal")
			local collector

			viewerGui.Block()

			try {
				if editTelemetrySettings(this, this.Collect) {
					this.iMode := getSetting("Telemetry Viewer", "Mode", "Last")

					if (getSetting("Telemetry Viewer", "Provider", "Internal") != provider) {
						collector := this.TelemetryCollector

						if collector {
							this.shutdownCollector()

							this.restart(this.TelemetryDirectory)

							this.startupCollector(collector.Simulator, collector.Track, collector.TrackLength)
						}
					}
				}
			}
			finally {
				viewerGui.Unblock()
			}
		})
		setButtonIcon(button, kIconsDirectory . "General Settings.ico", 1)

		viewerGui.Add("Text", "x8 yp+25 w706 W:Grow 0x10")

		viewerGui.SetFont("s8 Norm", "Arial")

		viewerGui.Add("Text", "x16 yp+20 w80", translate("Lap"))
		viewerGui.Add("DropDownList", "x98 yp-4 w250 vlapDropDown", collect(this.Laps, (l) => this.lapLabel(l))).OnEvent("Change", chooseLap)

		viewerGui.Add("Button", "x350 yp w23 h23 Center +0x200 Disabled vloadButton").OnEvent("Click", loadLap)
		setButtonIcon(viewerGui["loadButton"], kIconsDirectory . "Load.ico", 1, "L4 T4 R4 B4")
		viewerGui.Add("Button", "x374 yp w23 h23 Center +0x200 Disabled vsaveButton").OnEvent("Click", saveLap)
		setButtonIcon(viewerGui["saveButton"], kIconsDirectory . "Save.ico", 1, "L4 T4 R4 B4")
		viewerGui.Add("Button", "x400 yp w23 h23 Center +0x200 vdeleteButton").OnEvent("Click", deleteLap)
		setButtonIcon(viewerGui["deleteButton"], kIconsDirectory . "Minus.ico", 1, "L4 T4 R4 B4")

		if this.Suspension {
			viewerGui.Add("Button", "x425 yp w47 h47 +0x200 vsuspensionButton").OnEvent("Click", openSuspensionInspector)
			setButtonIcon(viewerGui["suspensionButton"], kIconsDirectory . "Suspension.ico", 1, "W32 H32")
		}

		viewerGui.Add("Text", "x515 yp+4 w63 X:Move", translate("Layout"))
		viewerGui.Add("DropDownList", "x586 yp-4 w96 Choose" . inList(getKeys(this.Layouts), this.SelectedLayout) . " X:Move vlayoutDropDown", getKeys(this.Layouts)).OnEvent("Change", selectLayout)

		viewerGui.Add("Button", "x683 yp w23 h23 +0x200 Center X:Move vlayoutButton", translate("...")).OnEvent("Click", editLayouts)

		if this.Suspension
			this.iCollectingNotifier := viewerGui.Add("HTMLViewer", "x475 yp+9 w30 h30 vcollectingNotifier Hidden")
		else
			this.iCollectingNotifier := viewerGui.Add("HTMLViewer", "x426 yp+9 w30 h30 vcollectingNotifier Hidden")

		this.CollectingNotifier.document.open()
		this.CollectingNotifier.document.write("<html><body style='background-color: #" . this.Window.Theme.WindowBackColor . "' style='overflow: auto' leftmargin='0' topmargin='0' rightmargin='0' bottommargin='0'> </body></html>")
		this.CollectingNotifier.document.close()

		viewerGui.Add("Text", "x16 yp+19 w80", translate("Reference"))
		viewerGui.Add("DropDownList", "x98 yp-4 w225 Choose1 vreferenceLapDropDown", concatenate([translate("None")], collect(this.Laps, (l) => this.lapLabel(l)))).OnEvent("Change", chooseReferenceLap)

		viewerGui.Add("Button", "x324 yp w12 h23 Center +0x200 Disabled vleftShiftButton").OnEvent("Click", shiftLeft)
		setButtonIcon(viewerGui["leftShiftButton"], kIconsDirectory . "Previous.ico", 1, "L4 T4 R4 B4")
		viewerGui.Add("Button", "x337 yp w12 h23 Center +0x200 Disabled vrightShiftButton").OnEvent("Click", shiftRight)
		setButtonIcon(viewerGui["rightShiftButton"], kIconsDirectory . "Next.ico", 1, "L4 T4 R4 B4")

		viewerGui.Add("Button", "x350 yp w73 h23 vtrackButton", translate("Map...")).OnEvent("Click", openTrackMap)

		viewerGui.Add("Text", "x515 yp+4 w63 X:Move", translate("Zoom"))
		viewerGui.Add("Slider", "Center Thick15 x586 yp-2 X:Move w59 0x10 Range100-400 ToolTip vzoomWSlider", 100).OnEvent("Change", changeWidthZoom)
		viewerGui.Add("Slider", "Center Thick15 x647 yp X:Move w59 0x10 Range100-400 ToolTip vzoomHSlider", 100).OnEvent("Change", changeHeightZoom)

		viewerControl := viewerGui.Add("HTMLViewer", "x16 yp+24 w690 h480 W:Grow H:Grow Border")

		viewerControl.document.open()
		viewerControl.document.write("")
		viewerControl.document.close()

		this.iTelemetryChart := TelemetryChart(this, viewerControl)

		viewerGui.Add(TelemetryViewer.TelemetryViewerResizer(this))

		if (this.Laps.Length > 0)
			this.selectLap(this.Laps[1])
		else
			this.updateState()
	}

	show() {
		local x, y, w, h

		this.createGui()

		if getWindowPosition("Telemetry Browser", &x, &y)
			this.Window.Show("x" . x . " y" . y)
		else
			this.Window.Show()

		if getWindowSize("Telemetry Browser", &w, &h)
			this.Window.Resize("Initialize", w, h)

		this.Window.Opt("+OwnDialogs")

		this.loadTelemetry()

		if this.SelectedLayout {
			this.TelemetryChart.WidthZoom := this.Layouts[this.SelectedLayout].WidthZoom
			this.TelemetryChart.HeightZoom := this.Layouts[this.SelectedLayout].HeightZoom

			this.Window["zoomWSlider"].Value := this.TelemetryChart.WidthZoom
			this.Window["zoomHSlider"].Value := this.TelemetryChart.HeightZoom
		}

		this.updateTelemetryChart(true)

		if this.Synchronize {
			if this.SynchronizeTask
				this.SynchronizeTask.stop()

			this.iSynchronizeTask := PeriodicTask(ObjBindMethod(this, "loadTelemetry"), 10000, kLowPriority)

			this.SynchronizeTask.start()
		}
	}

	close() {
		this.shutdownCollector()

		if this.SynchronizeTask {
			this.SynchronizeTask.stop()

			this.iSynchronizeTask := false
		}

		this.Manager.closedTelemetryViewer()

		if this.TrackMap
			this.closeTrackMap()

		if this.SuspensionInspector
			this.closeSuspensionInspector()

		SectionInfoViewer.closeSectionInfo()

		this.Window.Destroy()
	}

	updateState() {
		local simulator, car, track, descriptor

		static sessionDB := SessionDatabase()

		this.Control["loadButton"].Enabled := true

		if this.SelectedLap
			this.Control["deleteButton"].Enabled := true
		else
			this.Control["deleteButton"].Enabled := false

		this.getSessionInformation(&simulator, &car, &track)

		if (this.SelectedLap && car && track) {
			if isNumber(this.SelectedLap)
				this.Control["saveButton"].Enabled := true
			else {
				descriptor := this.SelectedLap

				this.Control["saveButton"].Enabled := !SessionDatabase().hasTelemetry(simulator, car, track, true, false, descriptor[1])
			}

			if this.Suspension
				this.Control["suspensionButton"].Enabled := true
		}
		else {
			this.Control["saveButton"].Enabled := false

			if this.Suspension
				this.Control["suspensionButton"].Enabled := true
		}

		if this.SelectedReferenceLap {
			this.Control["leftShiftButton"].Enabled := true
			this.Control["rightShiftButton"].Enabled := true
		}
		else {
			this.Control["leftShiftButton"].Enabled := false
			this.Control["rightShiftButton"].Enabled := false
		}

		this.Control["trackButton"].Enabled := sessionDB.hasTrackMap(simulator, track)
	}

	getSessionInformation(&simulator, &car, &track) {
		this.Manager.getSessionInformation(&simulator, &car, &track)
	}

	getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes
					, &fuel?, &weather?, &airT?, &trackT?) {
		local result, info, mFuel, mWeather, mAirT, mTrackT

		if isObject(lap) {
			driver := lap[2]
			lapTime := ((lap[3] != translate("-")) ? lap[3] : false)
			sectorTimes := lap[4]

			fuel := false
			weather := false
			airT := false
			trackT := false

			result := true
		}
		else if this.Manager.getLapInformation(lap, &driver, &lapTime, &sectorTimes
												  , &mFuel, &mWeather, &mAirT, &mTrackT) {
			if !isNumber(mFuel)
				mFuel := false

			if !isNumber(mAirT)
				mAirT := false

			if !isNumber(mTrackT)
				mTrackT := false

			if !inList(kWeatherConditions, mWeather)
				mWeather := false

			fuel := mFuel
			weather := mWeather
			airT := mAirT
			trackT := mTrackT

			result := true
		}
		else if (fileName && FileExist(fileName . ".info")) {
			info := readMultiMap(fileName . ".info")

			driver := getMultiMapValue(info, "Lap", "Driver"
										   , getMultiMapValue(info, "Info", "Driver", false))

			lapTime := getMultiMapValue(info, "Lap", "LapTime"
											, getMultiMapValue(info, "Info", "LapTime", false))
			sectorTimes := getMultiMapValue(info, "Lap", "SectorTimes"
												, getMultiMapValue(info, "Info", "SectorTimes", false))

			if sectorTimes
				sectorTimes := string2Values(",", sectorTimes)

			fuel := (hasMultiMapValue(info, "Info", "Fuel") ? getMultiMapValue(info, "Info", "Fuel") : false)
			weather := (hasMultiMapValue(info, "Info", "Weather") ? getMultiMapValue(info, "Info", "Weather") : false)
			airT := (hasMultiMapValue(info, "Info", "AirTemperature") ? getMultiMapValue(info, "Info", "AirTemperature") : false)
			trackT := (hasMultiMapValue(info, "Info", "TrackTemperature") ? getMultiMapValue(info, "Info", "TrackTemperature") : false)

			result := true
		}
		else {
			driver := false
			lapTime := false
			sectorTimes := false
			fuel := false
			weather := false
			airT := false
			trackT := false

			result := false
		}

		if !driver
			driver := SessionDatabase.getName("Driver")

		if !lapTime
			lapTime := translate("-")

		if !sectorTimes
			sectorTimes := ["-"]

		return result
	}

	createTelemetry(simulator, track, lap) {
		local fileName := this.SelectedLap[true]
		local driver, lapTime, sectorTimes, telemetry, index, section

		if !fileName
			return false

		if this.TelemetryCache.Has(fileName) {
			if isDebug()
				logMessage(kLogDebug, "Cache hit in TelemetryViewer.createTelemetry...")

			return this.TelemetryCache[fileName]
		}
		else if isDebug()
			logMessage(kLogDebug, "Cache miss in TelemetryViewer.createTelemetryChart...")

		this.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes)

		if (sectorTimes && !first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
			sectorTimes := false

		telemetry := TelemetryAnalyzer(simulator, track).createTelemetry(false, fileName
																			  , driver, lapTime, sectorTimes)

		this.TelemetryCache[fileName] := telemetry

		return telemetry
	}

	selectedLapChanged() {
		this.updateTelemetryChart(true)

		if this.SuspensionInspector
			this.SuspensionInspector.telemetryChanged()
	}

	startupCollector(simulatorOrCollector, track?, trackLength?) {
		if this.Collect {
			if isDebug()
				logMessage(kLogWarn, "Startup collector in TelemetryViewer...")

			if isInstance(simulatorOrCollector, TelemetryCollector) {
				this.iTelemetryCollector := simulatorOrCollector
				this.iOwnedTelemetryCollector := false
			}
			else if !this.TelemetryCollector {
				this.iTelemetryCollector := TelemetryCollector(getSetting("Telemetry Viewer", "Provider", "Internal")
															 , this.TelemetryDirectory
															 , simulatorOrCollector, track, trackLength)
				this.iOwnedTelemetryCollector := true

				this.TelemetryCollector.startup()
			}
			else if this.iOwnedTelemetryCollector {
				if ((this.TelemetryCollector.Simulator != simulatorOrCollector)
				 || (this.TelemetryCollector.Track != track)
				 || (this.TelemetryCollector.TrackLength != trackLength)) {
					this.TelemetryCollector.initialize(simulatorOrCollector, track, trackLength)

					this.TelemetryCollector.startup(true)
				}
				else
					this.TelemetryCollector.startup()
			}
		}

		this.updateCollecting(this.TelemetryCollector)
	}

	shutdownCollector() {
		if isDebug()
			logMessage(kLogWarn, "Shutdown collector in TelemetryViewer...")

		if this.TelemetryCollector {
			if this.iOwnedTelemetryCollector
				this.TelemetryCollector.shutdown()

			this.updateCollecting()
		}
	}

	updateCollecting(collector := false) {
		if (collector && collector.Collecting) {
			this.CollectingNotifier.show()

			this.CollectingNotifier.document.open()
			this.CollectingNotifier.document.write("<html><body style='background-color: #" . this.Window.Theme.WindowBackColor . "' style='overflow: auto' leftmargin='0' topmargin='0' rightmargin='0' bottommargin='0'><img src='" . (kResourcesDirectory . "Wait.gif?" . Random(1, 10000)) . "' width=28 height=28 border=0 padding=0></body></html>")
			this.CollectingNotifier.document.close()
		}
		else
			this.CollectingNotifier.hide()
	}

	openSuspensionInspector() {
		local simulator, car, track

		if this.SuspensionInspector
			activateWindow(this.SuspensionInspector.Window)
		else {
			this.getSessionInformation(&simulator, &car, &track)

			this.iSuspensionInspector := SuspensionInspector(this, simulator, car, track)

			this.SuspensionInspector.show()
		}
	}

	closeSuspensionInspector() {
		if this.SuspensionInspector {
			this.SuspensionInspector.close()

			this.iSuspensionInspector := false
		}
	}

	closedSuspensionInspector() {
		this.iSuspensionInspector := false
	}

	openTrackMap() {
		local simulator, car, track

		if this.TrackMap
			activateWindow(this.TrackMap.Window)
		else {
			this.getSessionInformation(&simulator, &car, &track)

			this.iTrackMap := TrackMap(simulator, track, this)

			this.TrackMap.show()
		}
	}

	closeTrackMap() {
		if this.TrackMap {
			this.TrackMap.close()

			this.iTrackMap := false
		}
	}

	closedTrackMap() {
		this.iTrackMap := false
	}

	trackMapChanged(trackMap) {
		local x, y

		if (this.TrackMap && this.TrackMap.getSelectedTrackPosition(&x, &y))
			this.showSectionInfo(x, y, false)
		else
			SectionInfoViewer.closeSectionInfo()
	}

	restart(directory) {
		local simulator, car, track

		this.selectLap(false, true)
		this.selectReferenceLap(false, true)

		this.Laps := []
		this.ImportedLaps := []

		this.Data := Cache(4)

		this.iTelemetryDirectory := (normalizeDirectoryPath(directory) . "\")

		if this.Window {
			this.Control["lapDropDown"].Delete()
			this.Control["referenceLapDropDown"].Delete()

			this.Control["referenceLapDropDown"].Add([translate("None")])
			this.Control["referenceLapDropDown"].Choose(1)

			this.updateState()
		}

		if this.TrackMap {
			this.getSessionInformation(&simulator, &car, &track)

			if SessionDatabase().hasTrackMap(simulator, track)
				this.TrackMap.updateTrackMap(simulator, track)
			else
				this.closeTrackMap()
		}

		SectionInfoViewer.closeSectionInfo()
	}

	clear() {
		this.selectLap(false, true)
		this.selectReferenceLap(false, true)

		this.Laps := []
		this.ImportedLaps := []

		loop Files, this.TelemetryDirectory . "*.telemetry"
			deleteFile(A_LoopFileFullPath)

		this.loadTelemetry()

		this.updateState()
	}

	loadData(fileName) {
		local data, entry

		if this.Data.Has(fileName)
			return this.Data[fileName]
		else {
			data := []

			loop Read, fileName {
				entry := string2Values(";", A_LoopReadLine)

				for index, value in entry {
					if (InStr(value, ":")) {
						value := string2Values(":", value)

						value := ((value[1] * 60000) + (StrReplace(value[2], ",", ".") * 1000))
					}

					if !isNumber(value)
						entry[index] := kNull
				}

				data.Push(entry)
			}

			this.Data[fileName] := data

			return data
		}
	}

	loadLap(fileName := false, driver := false) {
		local info := false
		local lap := false
		local sessionDB := SessionDatabase()
		local simulator, car, track

		processFile(fileName, info) {
			local theDriver := driver
			local theLapTime := false
			local theSectorTimes := false
			local telemetry := false
			local name, directory, dataFile, file, size, lap, tDriver

			createDirectory(this.TelemetryDirectory . "Imported")

			if info {
				info := readMultiMap(info)

				if driver
					theDriver := driver
				else
					theDriver := getMultiMapValue(info, "Lap", "Driver"
													  , getMultiMapValue(info, "Info", "Driver", false))

				theLapTime := getMultiMapValue(info, "Lap", "LapTime"
												   , getMultiMapValue(info, "Info", "LapTime", false))
				theSectorTimes := getMultiMapValue(info, "Lap", "SectorTimes"
													   , getMultiMapValue(info, "Info", "SectorTimes", false))

				if getMultiMapValue(info, "Info", "Lap", false) {
					FileCopy(fileName, this.TelemetryDirectory . "Imported\Lap " . getMultiMapValue(info, "Info", "Lap") . ".telemetry", 1)

					fileName := (this.TelemetryDirectory . "Imported\Lap " . getMultiMapValue(info, "Info", "Lap") . ".telemetry")
				}
				else {
					SplitPath(fileName, , , , &name)

					FileCopy(fileName, this.TelemetryDirectory . "Imported\" . name . ".telemetry", 1)

					fileName := (this.TelemetryDirectory . "Imported\" . name . ".telemetry")
				}

				writeMultiMap(fileName . ".info", info)
			}
			else {
				SplitPath(fileName, , , , &name)

				FileCopy(fileName, this.TelemetryDirectory . "Imported\" . name . ".telemetry", 1)

				fileName := (this.TelemetryDirectory . "Imported\" . name . ".telemetry")
			}

			if (fileName && (fileName != "")) {
				SplitPath(fileName, , &directory, , &fileName)

				if (normalizeDirectoryPath(directory) = normalizeDirectoryPath(sessionDB.getTelemetryDirectory(simulator, car, track, "User"))) {
					dataFile := (this.TelemetryDirectory . "Imported\" . fileName . ".telemetry")
					; dataFile := temporaryFileName("Lap Telemetry", "telemetry")

					try {
						telemetry := sessionDB.readTelemetry(simulator, car, track, fileName, &size)

						file := FileOpen(dataFile, "w", "")

						if file {
							file.RawWrite(telemetry, size)

							file.Close()

							name := fileName
							telemetry := dataFile
							info := sessionDB.readTelemetryInfo(simulator, car, track, fileName)

							theDriver := getMultiMapValue(info, "Lap", "Driver", false)
							theLapTime := getMultiMapValue(info, "Lap", "LapTime", false)
							theSectorTimes := getMultiMapValue(info, "Lap", "SectorTimes", false)
						}
						else
							telemetry := false
					}
					catch Any as exception {
						logError(exception)

						telemetry := false
					}
				}
				else {
					name := fileName
					telemetry := (directory . "\" . fileName . ".telemetry")

					if FileExist(telemetry . ".info") {
						info := readMultiMap(telemetry . ".info")

						theDriver := getMultiMapValue(info, "Lap", "Driver", getMultiMapValue(info, "Info", "Driver", false))
						theLapTime := getMultiMapValue(info, "Lap", "LapTime", getMultiMapValue(info, "Info", "LapTime", false))
						theSectorTimes := getMultiMapValue(info, "Lap", "SectorTimes", getMultiMapValue(info, "Info", "SectorTimes", false))
					}
					else
						info := false
				}
			}

			if telemetry {
				if theSectorTimes {
					theSectorTimes := string2Values(",", theSectorTimes)

					if !first(theSectorTimes, (s) => (isNumber(s) && (s != 0)))
						theSectorTimes := false
				}

				if info {
					tDriver := getMultiMapValue(info, "Info", "Driver", getMultiMapValue(info, "Telemetry", "Driver", false))

					lap := [name, theDriver ? theDriver : SessionDatabase.getDriverName(simulator, tDriver)
						  , theLapTime ? theLapTime : "-"
						  , theSectorTimes ? theSectorTimes : []
						  , telemetry]
				}
				else
					lap := [name, theDriver ? theDriver : "John Doe (JD)"
						  , theLapTime ? theLapTime : "-"
						  , theSectorTimes ? theSectorTimes : []
						  , telemetry]

				this.ImportedLaps.Push(lap)

				return lap
			}
			else
				return false
		}

		this.getSessionInformation(&simulator, &car, &track)

		if !fileName {
			this.Window.Opt("+OwnDialogs")

			this.Window.Block()

			try {
				fileName := browseLapTelemetries(this.Window, &simulator, &car, &track, &info)
			}
			finally {
				this.Window.Unblock()
			}
		}
		else
			info := false

		if (fileName && (fileName != "")) {
			if isObject(fileName) {
				loop fileName.Length
					lap := (processFile(fileName[A_Index], info ? info[A_Index] : false) || lap)
			}
			else
				lap := (processFile(fileName, info) || lap)

			this.loadTelemetry(lap)
		}
	}

	saveLap(lap := false, prompt := true) {
		local fileName := false
		local simulator, car, track
		local sessionDB, dirName, fileName, newFileName, file, folder, telemetry, driver, lapTime, sectorTimes
		local originalFileName, nickName, fuel, weather, airT, trackT, creator

		this.getSessionInformation(&simulator, &car, &track)

		if !lap {
			lap := this.SelectedLap
			fileName := this.SelectedLap[true]
		}

		if lap {
			if (simulator && car && track) {
				dirName := SessionDatabase().getTelemetryDirectory(simulator, car, track, "User")

				createDirectory(dirName)
			}
			else
				dirName := ""

			if isNumber(lap) {
				if this.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes
													   , &fuel, &weather, &airT, &trackT) {
					driver := SessionDatabase.getName("Creator", driver)

					parseDriverName(driver, , , &nickname)

					if (fuel && weather && airT && trackT)
						fileName := (dirName . "\" . StrUpper(nickName) . A_Space
												   . Round(airT) . A_Space . Round(trackT) . A_Space
												   . weather . A_Space . Round(fuel, 0) . "L" . " - "
												   . Round(lapTime, 2))
					else
						fileName := (dirName . "\Lap " . lap . translate(" (") . driver . translate(")"))
				}
				else
					fileName := (dirName . "\Lap " . lap . translate(" (") . "John Doe (JD)" . translate(")"))
			}
			else {
				SplitPath(lap[1], , , , &newFileName)

				fileName := (dirName . "\" . newFileName . translate(" (") . lap[2] . ((lap[3] != "-") ? (" - " . lap[3]) : "") . translate(")"))
			}

			newFileName := (fileName . ".telemetry")

			while FileExist(newFileName)
				newFileName := (fileName . " (" . (A_Index + 1) . ")" . ".telemetry")

			fileName := newFileName

			if prompt {
				this.Window.Opt("+OwnDialogs")

				OnMessage(0x44, translateSaveCancelButtons)
				fileName := withBlockedWindows(FileSelect, "S17", fileName, translate("Save Telemetry..."), "Lap Telemetry (*.telemetry)")
				OnMessage(0x44, translateSaveCancelButtons, 0)
			}

			if (fileName != "")
				try {
					sessionDB := SessionDatabase()

					SplitPath(fileName, , &folder, , &fileName)

					if (normalizeDirectoryPath(folder) = normalizeDirectoryPath(sessionDB.getTelemetryDirectory(simulator, car, track, "User"))) {
						if isNumber(lap)
							originalFileName := (this.TelemetryDirectory . "Lap " . lap . ".telemetry")
						else
							originalFileName := lap[5]

						file := FileOpen(originalFileName, "r-wd")

						if file {
							size := file.Length

							telemetry := Buffer(size)

							file.RawRead(telemetry, size)

							file.Close()

							if isNumber(lap)
								driver := SessionDatabase.ID
							else {
								driver := SessionDatabase.getDriverID(simulator, lap[2])

								if !driver
									driver := SessionDatabase.ID
							}

							sessionDB.writeTelemetry(simulator, car, track, fileName, telemetry, size
												   , sessionDB.getShareDefault("Lap Telemetries")
												   , sessionDB.getSynchronizeDefault("Lap Telemetries")
												   , driver)

							info := sessionDB.readTelemetryInfo(simulator, car, track, fileName)

							if isNumber(lap) {
								driver := sessionDB.getDriverName(simulator, driver)

								setMultiMapValue(info, "Creator", "ID", SessionDatabase.ID)
								setMultiMapValue(info, "Creator", "Name"
													 , SessionDatabase.getName("Creator", driver))

								setMultiMapValue(info, "Lap", "Driver", driver)

								if (lapTime && (lapTime != "-"))
									setMultiMapValue(info, "Lap", "LapTime", lapTime)

								if (sectorTimes && (sectorTimes.Length > 0) && first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
									setMultiMapValue(info, "Lap", "SectorTimes", values2String(",", sectorTimes*))
							}
							else {
								setMultiMapValue(info, "Creator", "ID", SessionDatabase.ID)
								setMultiMapValue(info, "Creator", "Name"
													 , SessionDatabase.getName("Creator", lap[2]))

								setMultiMapValue(info, "Lap", "Driver", lap[2])

								if (lap[3] && (lap[3] != "-"))
									setMultiMapValue(info, "Lap", "LapTime", lap[3])

								if ((lap[4].Length > 0) && first(lap[4], (s) => (isNumber(s) && (s != 0))))
									setMultiMapValue(info, "Lap", "SectorTimes", values2String(",", lap[4]*))
							}

							sessionDB.writeTelemetryInfo(simulator, car, track, fileName, info)

							return
						}
					}

					createDirectory(folder)

					if isNumber(lap)
						FileCopy(this.TelemetryDirectory . "Lap " . lap . ".telemetry"
							   , folder . "\" . fileName . ".telemetry", 1)
					else
						FileCopy(lap[5], folder . "\" . fileName . ".telemetry", 1)
				}
				catch Any as exception {
					logError(exception)
				}
		}
	}

	deleteLap(lap := false) {
		local selectedLap := this.SelectedLap
		local selectedReferenceLap := this.SelectedReferenceLap

		if !lap
			lap := selectedLap

		if (lap = selectedLap)
			this.selectLap(false, true)

		if (lap = selectedReferenceLap)
			this.selectReferenceLap(false, true)

		if isNumber(lap) {
			deleteFile(this.TelemetryDirectory . "Lap " . lap . ".telemetry")

			this.Laps := remove(this.Laps, lap)
		}
		else
			this.ImportedLaps := remove(this.ImportedLaps, lap)

		this.loadTelemetry()

		if (selectedLap && (inList(this.Laps, selectedLap) || inList(this.ImportedLaps, selectedLap)))
			this.selectLap(selectedLap, true)

		if (selectedReferenceLap && (inList(this.Laps, selectedReferenceLap) || inList(this.ImportedLaps, selectedReferenceLap)))
			this.selectReferenceLap(selectedReferenceLap, true)

		this.updateState()
	}

	selectLap(lap, force := false) {
		local index := 0
		local x, y

		if (force || (lap != this.SelectedLap)) {
			this.SelectedLap := lap

			if this.Window {
				index := inList(this.Laps, lap)

				if !index {
					index := inList(this.ImportedLaps, lap)

					if (index && (this.Laps.Length > 0))
						index += (this.Laps.Length + 1)
				}

				this.Control["lapDropDown"].Choose(index)

				if this.TrackMap {
					this.TrackMap.updateTrackPosition()

					if (this.TrackMap.getSelectedTrackPosition(&x, &y))
						this.showSectionInfo(x, y, false)
					else
						SectionInfoViewer.closeSectionInfo()
				}

				this.updateState()
			}
		}
	}

	selectReferenceLap(lap, force := false) {
		local index := 0

		if (lap = translate("None"))
			lap := false

		if (force || (lap != this.SelectedReferenceLap)) {
			this.SelectedReferenceLap := lap

			if this.Window {
				index := inList(this.Laps, lap)

				if !index {
					index := inList(this.ImportedLaps, lap)

					if (index && (this.Laps.Length > 0))
						index += (this.Laps.Length + 1)
				}

				this.Control["referenceLapDropDown"].Choose(index + 1)

				if this.TrackMap {
					this.TrackMap.updateTrackPosition()

					if (this.TrackMap.getSelectedTrackPosition(&x, &y))
						this.showSectionInfo(x, y, false)
					else
						SectionInfoViewer.closeSectionInfo()
				}

				this.updateState()
			}
		}
	}

	showSectionInfo(x, y, open := true) {
		local fileName := this.SelectedLap[true]
		local referenceTelemetry := false
		local simulator, car, track, analyzer, telemetry, section, referenceLap, driver, lapTime, sectorTimes

		try {
			this.getSessionInformation(&simulator, &car, &track)

			analyzer := TelemetryAnalyzer(simulator, track)

			this.getLapInformation(this.SelectedLap, fileName, &driver, &lapTime, &sectorTimes)

			if (sectorTimes && !first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
				sectorTimes := false

			if this.TelemetryCache.Has(fileName) {
				if isDebug()
					logMessage(kLogDebug, "Cache hit in TelemetryViewer.showSectionInfo...")

				telemetry := this.TelemetryCache[fileName]
			}
			else {
				if isDebug()
					logMessage(kLogDebug, "Cache miss in TelemetryViewer.showSectionInfo...")

				telemetry := analyzer.createTelemetry(false, fileName, driver, lapTime, sectorTimes)

				this.TelemetryCache[fileName] := telemetry
			}

			if (analyzer.TrackSections.Length = 0) {
				withBlockedWindows(() {
					withTask(ProgressTask(StrReplace(translate("Scanning track..."), "...", "")), () {
						analyzer.requireTrackSections(telemetry)

						telemetry := analyzer.createTelemetry(false, fileName, driver, lapTime, sectorTimes)

						this.TelemetryCache[fileName] := telemetry
					})
				})
			}

			referenceLap := this.SelectedReferenceLap

			if referenceLap {
				fileName := this.SelectedReferenceLap[true]

				this.getLapInformation(referenceLap, fileName, &driver, &lapTime, &sectorTimes)

				if (sectorTimes && !first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
					sectorTimes := false

				if this.TelemetryCache.Has(fileName)
					referenceTelemetry := this.TelemetryCache[fileName]
				else {
					referenceTelemetry := analyzer.createTelemetry(false, fileName, driver, lapTime, sectorTimes)

					this.TelemetryCache[fileName] := referenceTelemetry
				}
			}

			if telemetry {
				section := telemetry.findSection(x, y)

				if section
					SectionInfoViewer.showSectionInfo(section, referenceTelemetry ? referenceTelemetry.findSection(x, y) : false, open)
			}
		}
		catch Any as exception {
			logError(exception)
		}
	}

	lapLabel(lap) {
		local fileName := false
		local theLap, driver, lapTime, sectorTimes

		lapTimeDisplayValue(lapTime) {
			local seconds, fraction, minutes

			if ((lapTime = "-") || isNull(lapTime))
				return "-"
			else if isNumber(lapTime)
				return ((lapTime = 0) ? "-" : displayValue("Time", lapTime))
			else
				return lapTime
		}

		if isInteger(lap)
			fileName := (this.TelemetryDirectory . "Lap " . lap . ".telemetry")

		this.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes)

		if isNumber(lap)
			theLap := lap
		else
			theLap := lap[1]

		if (sectorTimes && !first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
			sectorTimes := false

		if (lapTime != "-")
			return (theLap . translate(":") . A_Space . driver . translate(" - ") . lapTimeDisplayValue(lapTime) . (sectorTimes ? (A_Space . translate("[") . values2String(", ", collect(sectorTimes, lapTimeDisplayValue)*) . translate("]")) : ""))
		else if !InStr(driver, "John Doe")
			return (theLap . translate(":") . A_Space . driver)
		else
			return theLap
	}

	lapLapTime(lap) {
		local fileName := false
		local theLap, driver, lapTime, sectorTimes

		if isInteger(lap)
			fileName := (this.TelemetryDirectory . "Lap " . lap . ".telemetry")

		this.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes)

		if (lapTime && isNumber(lapTime))
			return lapTime
		else
			return false
	}

	loadTelemetry(select := false) {
		local laps := []
		local lap, name, index, driver, lapTime, sectorTimes, info
		local bestLap, bestLapTime, lastLap, candidate

		newLap(lap) {
			local file, fileName, analyzer, telemetry, lapTime
			local simulator, car, track, fuel, weather, airT, trackT

			if !inList(this.Laps, lap) {
				try {
					fileName := (this.TelemetryDirectory . "Lap " . lap . ".telemetry")
					file := FileOpen(fileName, "r-wd")

					if file {
						file.Close()

						if !FileExist(fileName . ".info") {
							info := newMultiMap()

							if this.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes
																   , &fuel, &weather, &airT, &trackT) {
								setMultiMapValue(info, "Info", "Driver", driver)
								setMultiMapValue(info, "Info", "LapTime", lapTime)

								if isObject(sectorTimes)
									setMultiMapValue(info, "Info", "SectorTimes", values2String(",", sectorTimes*))

								if fuel
									setMultiMapValue(info, "Info", "Fuel", fuel)

								if weather
									setMultiMapValue(info, "Info", "Weather", weather)

								if airT
									setMultiMapValue(info, "Info", "AirTemperature", airT)

								if trackT
									setMultiMapValue(info, "Info", "TrackTemperature", trackT)
							}
							else {
								setMultiMapValue(info, "Info", "Driver", SessionDatabase.getName("Driver"))

								this.getSessionInformation(&simulator, &car, &track)

								analyzer := TelemetryAnalyzer(simulator, track)
								telemetry := analyzer.createTelemetry(false, fileName, driver, lapTime, sectorTimes)

								if (telemetry && telemetry.Data && (telemetry.Data.Length > 0)) {
									lapTime := telemetry.getValue(1, "Time", kUndefined)

									if (lapTime != kUndefined) {
										lapTime := 0

										loop telemetry.Data.Length
											lapTime := Max(lapTime, telemetry.getValue(A_Index, "Time"))

										setMultiMapValue(info, "Info", "LapTime", Round(lapTime / 1000, 1))
									}
								}
							}

							writeMultiMap(fileName . ".info", info)
						}

						return true
					}
					else
						return false
				}
				catch Any {
					return false
				}
			}
			else
				return false
		}

		loop Files, this.TelemetryDirectory . "*.telemetry" {
			SplitPath(A_LoopFileName, , , , &name)

			lap := Integer(StrReplace(name, "Lap ", ""))

			if newLap(lap)
				laps.Push(lap)
		}

		laps := bubbleSort(&laps)

		this.Laps := concatenate(this.Laps, laps)

		lastLap := ((laps.Length > 0) ? laps[laps.Length] : false)

		if this.Window {
			laps := collect(this.Laps, (l) => this.lapLabel(l))

			this.Control["lapDropDown"].Delete()
			this.Control["referenceLapDropDown"].Delete()

			this.Control["lapDropDown"].Add(laps)
			this.Control["referenceLapDropDown"].Add(concatenate([translate("None")], laps))

			if (this.ImportedLaps.Length > 0) {
				if (laps.Length > 0) {
					this.Control["lapDropDown"].Add([translate("---------------------------------------------") . translate("---------------------------------------------")])
					this.Control["referenceLapDropDown"].Add([translate("---------------------------------------------") . translate("---------------------------------------------")])
				}

				this.Control["lapDropDown"].Add(collect(this.ImportedLaps, (d) => this.lapLabel(d)))
				this.Control["referenceLapDropDown"].Add(collect(this.ImportedLaps, (d) => this.lapLabel(d)))
			}

			if select {
				this.selectLap(select, true)
				this.selectReferenceLap(false, true)
			}
			else if (lastLap && (this.Mode = "Fastest")) {
				bestLap := false

				for index, candidate in this.Laps {
					lapTime := this.lapLapTime(candidate)

					if (lapTime && (!bestLap || (lapTime < bestLapTime))) {
						bestLap := candidate
						bestLapTime := lapTime
					}
				}

				this.selectLap(bestLap ? bestLap : lastLap)
				this.selectReferenceLap(false, true)
			}
			else if (lastLap && (this.Mode = "Last")) {
				this.selectLap(lastLap)
				this.selectReferenceLap(false, true)
			}
			else if (!this.SelectedLap && (laps.Length > 0)) {
				this.selectLap(this.Laps[1])
				this.selectReferenceLap(false, true)
			}
			else if (!this.SelectedLap && (this.ImportedLaps.Length > 0)) {
				this.selectLap(this.ImportedLaps[1])
				this.selectReferenceLap(false, true)
			}
			else {
				index := inList(this.Laps, this.SelectedLap)

				if !index {
					index := inList(this.ImportedLaps, this.SelectedLap)

					if (index && (this.Laps.Length > 0))
						index += (this.Laps.Length + 1)
				}

				this.Control["lapDropDown"].Choose(index)

				index := inList(this.Laps, this.SelectedReferenceLap)

				if !index {
					index := inList(this.ImportedLaps, this.SelectedReferenceLap)

					if (index && (this.Laps.Length > 0))
						index += (this.Laps.Length + 1)
				}

				this.Control["referenceLapDropDown"].Choose(1 + index)
			}

			this.updateState()
		}
	}

	updateTelemetryChart(redraw := false) {
		static drawing := false

		if (this.TelemetryChart && redraw) {
			drawing := true

			try {
				this.TelemetryChart.showTelemetryChart(this.Layouts[this.SelectedLayout].Cluster, this.Layouts[this.SelectedLayout].Channels
													 , this.SelectedLap[true], this.SelectedReferenceLap[true], this.DistanceCorrection)

				this.updateState()
			}
			finally {
				drawing := false
			}
		}
	}
}

class SectionInfoViewer {
	static Instance := false

	iWindow := false
	iInfoViewer := false

	iSection := false
	iReferenceSection := false

	class SectionInfoWindow extends Window {
		iViewer := false

		__New(viewer, arguments*) {
			this.iViewer := viewer

			super.__New(arguments*)
		}

		Close(*) {
			this.iViewer.close()
		}
	}

	class SectionInfoResizer extends Window.Resizer {
		iViewer := false

		__New(viewer, arguments*) {
			this.iViewer := viewer

			super.__New(viewer.Window, arguments*)
		}

		Resize(deltaWidth, deltaHeight) {
			this.iViewer.InfoViewer.Resized()

			if this.iViewer.Section
				this.iViewer.showSectionInfo(this.iViewer.Section, this.iViewer.ReferenceSection)
		}
	}

	Window {
		Get {
			return this.iWindow
		}
	}

	InfoViewer {
		Get {
			return this.iInfoViewer
		}
	}

	Section {
		Get {
			return this.iSection
		}
	}

	ReferenceSection {
		Get {
			return this.iReferenceSection
		}
	}

	static bringToFront() {
		if SectionInfoViewer.Instance
			activateWindow(SectionInfoViewer.Instance.Window)
	}

	static showSectionInfo(section, referenceSection := false, open := true) {
		if (!SectionInfoViewer.Instance && open) {
			SectionInfoViewer.Instance := SectionInfoViewer()

			SectionInfoViewer.Instance.show()
		}

		if SectionInfoViewer.Instance
			SectionInfoViewer.Instance.showSectionInfo(section, referenceSection)
	}

	static closeSectionInfo() {
		if SectionInfoViewer.Instance
			SectionInfoViewer.Instance.close()
	}

	createGui() {
		local infoGui := SectionInfoViewer.SectionInfoWindow(this, {Descriptor: "Telemetry Browser.Info Viewer", Closeable: true, Resizeable: true, Options: "ToolWindow"}, translate("Section"))

		this.iWindow := infoGui

		infoGui.MarginX := 0
		infoGui.MarginY := 0

		this.iInfoViewer := infoGui.Add("HTMLViewer", "x0 y0 w240 h" . Round(240 * 1.618) . " W:Grow H:Grow")

		infoGui.Add(SectionInfoViewer.SectionInfoResizer(this))
	}

	show() {
		this.createGui()

		if getWindowPosition("Telemetry Browser.Info Viewer", &x, &y)
			this.Window.Show("x" . x . " y" . y)
		else
			this.Window.Show()

		if getWindowSize("Telemetry Browser.Info Viewer", &w, &h)
			this.Window.Resize("Initialize", w, h)
	}

	close() {
		SectionInfoViewer.Instance := false

		this.Window.Destroy()
	}

	getTableCSS() {
		local script

		script := "
		(
			.table-std, .th-std, .td-std {
				border-collapse: collapse;
				padding: .3em .5em;
			}

			.th-std, .td-std {
				text-align: center;
				color: #%textColor%;
			}

			.th-std, .caption-std {
				background-color: #%headerBackColor%;
				color: #%textColor%;
				border: thin solid #%frameColor%;
			}

			.td-std {
				border: none;
			}

			.th-left {
				text-align: left;
			}

			.td-left {
				text-align: left;
			}

			.th-right {
				text-align: right;
			}

			.td-right {
				text-align: right;
			}

			tfoot {
				border-bottom: thin solid #%frameColor%;
			}

			.caption-std {
				font-size: 1.5em;
				border-radius: .5em .5em 0 0;
				padding: .5em 0 0 0
			}

			.table-std tbody tr:nth-child(even) {
				background-color: #%evenRowColor%;
			}

			.table-std tbody tr:nth-child(odd) {
				background-color: #%evenRowColor%;
			}
		)"

		return substituteVariables(script, {evenRowColor: this.Window.Theme.ListBackColor["EvenRow"]
										  , oddRowColor: this.Window.Theme.ListBackColor["OddRow"]
										  , altBackColor: this.Window.AltBackColor, backColor: this.Window.BackColor
										  , textColor: this.Window.Theme.TextColor
										  , headerBackColor: this.Window.Theme.TableColor["Header"], frameColor: this.Window.Theme.TableColor["Frame"]})
	}

	createSectionInfo(section, referenceSection := false) {
		local html, name

		nullZero(value) {
			return (isNull(value) ? 0 : value)
		}

		nullRound(value, precision := 0) {
			if isNumber(value)
				return Round(value, precision)
			else
				return value
		}

		stdCell(name, unit := false) {
			unit := (unit ? (A_Space . translate(unit)) : "")

			if referenceSection
				return ("<td class=`"td-std td-left`">" . section.%name% . unit . "</td><td class=`"td-std td-left`">" . referenceSection.%name% . unit . "</td>")
			else
				return ("<td class=`"td-std td-left`">" . section.%name% . unit . "</td>")
		}

		unitCell(name, unit) {
			local value := (convertUnit(unit, nullRound(section.%name%)) . A_Space . getUnit(unit, true))
			local referenceValue

			if referenceSection {
				referenceValue := (convertUnit(unit, nullRound(referenceSection.%name%)) . A_Space . getUnit(unit, true))

				return ("<td class=`"td-std td-left`">" . value . "</td><td class=`"td-std td-left`">" . referenceValue . "</td>")
			}
			else
				return ("<td class=`"td-std td-left`">" . value . "</td>")
		}

		numberCell(name, precision := 2, scale := 1, unit := false) {
			unit := (unit ? (A_Space . translate(unit)) : "")

			if referenceSection
				return ("<td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(section.%name%, precision) : Round(section.%name% / scale, precision)) . unit
					  . "</td><td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(referenceSection.%name%, precision) : Round(referenceSection.%name% / scale, precision)) . unit . "</td>")
			else
				return ("<td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(section.%name%, precision) : Round(section.%name% / scale, precision)) . unit . "</td>")
		}

		fieldCell(name, field, precision := 2, scale := 1, unit := false) {
			unit := (unit ? (A_Space . translate(unit)) : "")

			if referenceSection
				return ("<td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(section.%name%[field], precision) : Round(section.%name%[field] / scale, precision)) . unit
					  . "</td><td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(referenceSection.%name%[field], precision) : Round(referenceSection.%name%[field] / scale, precision)) . unit . "</td>")
			else
				return ("<td class=`"td-std td-left`">" . ((scale = 1) ? nullRound(section.%name%[field], precision) : Round(section.%name%[field] / scale, precision)) . unit . "</td>")
		}

		startCell(name) {
			local value := (convertUnit("Length", Round(section.Start[name], 1)) . A_Space . getUnit("Length", true))
			local referenceValue

			if referenceSection {
				referenceValue := (convertUnit("Length", referenceSection.Start[name]) . A_Space . getUnit("Length", true))

				return ("<td class=`"td-std td-left`">" . value . "</td><td class=`"td-std td-left`">" . referenceValue . "</td>")
			}
			else
				return ("<td class=`"td-std td-left`">" . value . "</td>")
		}

		unitFieldCell(name, field, unit, precision := 1) {
			local value := (convertUnit(unit, nullRound(section.%name%[field], precision)) . A_Space . getUnit(unit, true))
			local referenceValue

			if referenceSection {
				referenceValue := (convertUnit(unit, nullRound(referenceSection.%name%[field], precision)) . A_Space . getUnit(unit, true))

				return ("<td class=`"td-std td-left`">" . value . "</td><td class=`"td-std td-left`">" . referenceValue . "</td>")
			}
			else
				return ("<td class=`"td-std td-left`">" . value . "</td>")
		}

		if (section.Type = "Corner") {
			if (section.HasProp("Name") && section.Name)
				name := (A_Space . section.Name)
			else
				name := ""

			this.Window.Title := (translate("Corner") . name . translate(" (") . translate(section.Direction) . translate(")"))

			html := "<table class=`"table-std`">"

			html .= ("<tr><th class=`"th-std th-left`">" . translate("Nr.") . "</th>" . stdCell("Nr") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Length") . "</th>" . unitCell("Length", "Length") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Time") . "</th>" . numberCell("Time", 2, 1000, "Seconds") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Curvature") . "</th>" . numberCell("Curvature") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Steering Corrections") . "</th>" . stdCell("SteeringCorrections") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Steering Smoothness") . "</th>" . numberCell("SteeringSmoothness", 0, 1, "\%") . "</tr>")

			html .= "</table>"

			if (section.Start["Entry"] && (section.Start["Entry"] != kNull)) {
				html .= ("<br><br><i>" . translate("Entry") . "</i><br><br>")
				html .= "<table class=`"table-std`">"

				html .= ("<tr><th class=`"th-std th-left`">" . translate("Time") . "</th>" . fieldCell("Time", "Entry", 2, 1000, "Seconds") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Braking Point") . "</th>" . startCell("Entry") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Braking Distance") . "</th>" . unitFieldCell("Length", "Entry", "Length") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Brake Pressure") . "</th>" . numberCell("MaxBrakePressure", 0, 1, "\%") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Brake Rampup") . "</th>" . unitCell("BrakePressureRampUp", "Length") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Brake Corrections") . "</th>" . stdCell("BrakeCorrections") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Brake Smoothness") . "</th>" . numberCell("BrakeSmoothness", 0, 1, "\%") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("ABS Activations") . "</th>" . stdCell("ABSActivations", "\%") . "</tr>")

				html .= "</table>"
			}

			if (section.Start["Apex"] && (section.Start["Apex"] != kNull)) {
				html .= ("<br><br><i>" . translate("Apex") . "</i><br><br>")
				html .= "<table class=`"table-std`">"

				html .= ("<tr><th class=`"th-std th-left`">" . translate("Time") . "</th>" . fieldCell("Time", "Apex", 2, 1000, "Seconds") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Rolling Start") . "</th>" . startCell("Apex") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Rolling Distance") . "</th>" . unitFieldCell("Length", "Apex", "Length") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Gear") . "</th>" . stdCell("RollingGear") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("RPM") . "</th>" . stdCell("RollingRPM") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Speed") . "</th>" . unitCell("MinSpeed", "Speed") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Lateral G-Force") . "</th>" . numberCell("AvgLateralGForce", 2) . "</tr>")

				html .= "</table>"
			}

			if (section.Start["Exit"] && (section.Start["Exit"] != kNull)) {
				html .= ("<br><br><i>" . translate("Exit ") . "</i><br><br>")
				html .= "<table class=`"table-std`">"

				html .= ("<tr><th class=`"th-std th-left`">" . translate("Time") . "</th>" . fieldCell("Time", "Exit", 2, 1000, "Seconds") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Acceleration Start") . "</th>" . startCell("Exit") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Acceleration Distance") . "</th>" . unitFieldCell("Length", "Exit", "Length") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Gear") . "</th>" . stdCell("AcceleratingGear") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("RPM") . "</th>" . stdCell("AcceleratingRPM") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Speed") . "</th>" . unitCell("AcceleratingSpeed", "Speed") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Throttle Corrections") . "</th>" . stdCell("ThrottleCorrections") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("Throttle Smoothness") . "</th>" . numberCell("ThrottleSmoothness", 0, 1, "\%") . "</tr>")
				html .= ("<tr><th class=`"th-std th-left`">" . translate("TC Activations") . "</th>" . stdCell("TCActivations", "\%") . "</tr>")

				html .= "</table>"
			}
		}
		else {
			if (section.HasProp("Name") && section.Name)
				name := (A_Space . section.Name)
			else
				name := ""

			this.Window.Title := (translate("Straight") . name)

			html := "<table class=`"table-std`">"

			html .= ("<tr><th class=`"th-std th-left`">" . translate("Nr.") . "</th>" . stdCell("Nr") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Length") . "</th>" . unitCell("Length", "Length") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Time") . "</th>" . numberCell("Time", 2, 1000, "Seconds") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Min Speed") . "</th>" . unitCell("MinSpeed", "Speed") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Max Speed") . "</th>" . unitCell("MaxSpeed", "Speed") . "</tr>")
			html .= ("<tr><th class=`"th-std th-left`">" . translate("Avg Speed") . "</th>" . unitCell("AvgSpeed", "Speed") . "</tr>")

			html .= "</table>"
		}

		return html
	}

	showSectionInfo(section, referenceSection := false) {
		local infoText := "<html><style>" . this.getTableCSS() . "</style><body style='background-color: #%backColor%' style='overflow: auto' leftmargin='3' topmargin='3' rightmargin='3' bottommargin='3'><style> table, p { color: #%fontColor%; font-family: Arial, Helvetica, sans-serif; font-size: 11px }</style><p>" . this.createSectionInfo(section, referenceSection) . "</p></body></html>"

		this.iSection := section
		this.iReferenceSection := referenceSection

		this.InfoViewer.document.open()
		this.InfoViewer.document.write(StrReplace(substituteVariables(infoText, {fontColor: this.Window.Theme.TextColor
																			   , backColor: this.Window.AltBackColor})
												, "\%", "%"))
		this.InfoViewer.document.close()
	}
}

class SuspensionInspector {
	static Colors := ["#3366cc", "#dc3912", "#ff9900", "#109618", "#990099", "#0099c6", "#dd4477", "#66aa00"
					, "#b82e2e", "#316395", "#994499", "#22aa99", "#aaaa11", "#6633cc", "#e67300", "#8b0707"
					, "#651067", "#329262", "#5574a6", "#3b3eac", "#b77322", "#16d620", "#b91383", "#f4359e"
					, "#9c5935", "#a9c413", "#2a778d", "#668d1c", "#bea413", "#0c5922", "#743411"]
	static WheelTypes := CaseInsensitiveMap("FrontLeft", "FL", "FrontRight", "FR"
									  , "RearLeft", "RL", "RearRight", "RR"
									  , "Front Left", "FL", "Front Right", "FR"
									  , "Rear Left", "RL", "Rear Right", "RR"
									  , "FL", "Front Left", "FR", "Front Right"
									  , "RL", "Rear Left", "RR", "Rear Right"
									  , "FL", "FL", "FR", "FR", "RL", "RL", "RR", "RR")

	iTelemetryViewer := false

	iWindow := false

	iSimulator := false
	iCar := false
	iTrack := false

	iVelocityHistograms := false
	iDetailsChart := false

	iLogarithmic := true
	iFrontHighSpeedThreshold := 25
	iRearHighSpeedThreshold := 25

	iWheels := ["Front Left", "Front Right", "Rear Left", "Rear Right"]
	iChartType := "Velocity"

	iPositionX := kUndefined
	iPositionY := kUndefined

	class InspectorWindow extends Window {
		iInspector := false

		__New(inspector, arguments*) {
			this.iInspector := inspector

			super.__New(arguments*)
		}

		Close(*) {
			if !this.iInspector.TelemetryViewer
				return true
			else
				this.iInspector.close()
		}
	}

	class InspectorResizer extends Window.Resizer {
		iInspector := false
		iRedraw := false

		__New(inspector, arguments*) {
			this.iInspector := inspector

			super.__New(inspector.Window, arguments*)

			Task.startTask(ObjBindMethod(this, "RedrawInspector"), 500, kHighPriority)
		}

		Resize(deltaWidth, deltaHeight) {
			this.iRedraw := true
		}

		RedrawInspector() {
			local ignore, button

			if this.iRedraw {
				for ignore, button in ["LButton", "MButton", "RButton"]
					if GetKeyState(button)
						return Task.CurrentTask

				this.iRedraw := false

				this.iInspector.windowResized()

				try {
					WinRedraw(this.iInspector.Window)
				}
				catch Any as exception {
					logError(exception)

					return false
				}
			}

			return Task.CurrentTask
		}
	}

	Window {
		Get {
			return this.iWindow
		}
	}

	TelemetryViewer {
		Get {
			return this.iTelemetryViewer
		}
	}

	Simulator {
		Get {
			return this.iSimulator
		}
	}

	Car {
		Get {
			return this.iCar
		}
	}

	Track {
		Get {
			return this.iTrack
		}
	}

	Telemetry {
		Get {
			local telemetry := this.TelemetryViewer.SelectedLap

			return (telemetry ? this.TelemetryViewer.createTelemetry(this.Simulator, this.Track, telemetry) : false)
		}
	}

	Logarithmic {
		Get {
			return this.iLogarithmic
		}

		Set {
			local oldValue := this.Logarithmic

			this.iLogarithmic := value

			if (value != oldValue)
				this.updateCharts()

			return value
		}
	}

	Mode {
		Get {
			return ((this.Window["scopeDropDown"].Value == 1) ? "Lap" : "Position")
		}
	}

	Range {
		Get {
			return this.Window["scopeRangeEdit"].Text
		}
	}

	Wheels {
		Get {
			return this.iWheels
		}
	}

	ChartType {
		Get {
			return this.iChartType
		}
	}

	HighSpeedThreshold[axle] {
		Get {
			return ((axle = "Front") ? this.iFrontHighSpeedThreshold : this.iRearHighSpeedThreshold)
		}

		Set {
			local oldValue := this.HighSpeedThreshold[axle]

			if (axle = "Front")
				this.iFrontHighSpeedThreshold := value
			else
				this.iRearHighSpeedThreshold := value

			if (value != oldValue)
				this.updateCharts()

			return value
		}
	}

	TrackPosition {
		Get {
			if (this.iPositionX != kUndefined)
				return {X: this.iPositionX, Y: this.iPositionY}
			else
				return false
		}

		Set {
			local lastX := this.iPositionX
			local lastY := this.iPositionY

			if !value {
				this.iPositionX := kUndefined
				this.iPositionY := kUndefined
			}
			else {
				this.iPositionX := value.X
				this.iPositionY := value.Y
			}

			if ((this.iPositionX != lastX) || (this.iPositionY != lastY))
				this.updateCharts()

			return value
		}
	}

	__New(telemetryViewer, simulator, car, track) {
		this.iTelemetryViewer := telemetryViewer

		this.iSimulator := simulator
		this.iCar := car
		this.iTrack := track
	}

	createGui() {
		local inspectorGui, tabView

		validateInteger(minValue, maxValue, field, operation, value?) {
			if (operation = "Validate")
				return (isInteger(value) && (value >= minValue) && (value <= maxValue))
		}

		inspectorGui := SuspensionInspector.InspectorWindow(this, {Descriptor: "Telemetry Browser.Suspension Inspector"
																 , Closeable: (this.TelemetryViewer != false)
																 , Resizeable:  "Deferred", Scrollable: false})

		this.iWindow := inspectorGui

		inspectorGui.SetFont("s10 Bold", "Arial")

		inspectorGui.Add("Text", "x8 w480 Center H:Center", translate("Modular Simulator Controller System")).OnEvent("Click", moveByMouse.Bind(inspectorGui, "Telemetry Browser.Layouts"))

		inspectorGui.SetFont("s9 Norm", "Arial")

		inspectorGui.Add("Documentation", "x158 YP+20 w180 Center H:Center", translate("Suspension Dynamics")
					   , "https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#analyzing-suspension-dynamics")

		inspectorGui.SetFont("s8 Norm", "Arial")

		inspectorGui.Add("Text", "x8 yp+30 w480 0x10 W:Grow")

		inspectorGui.Add("Text", "x8 yp+20 w100 Section", translate("Highspeed (Front)"))
		inspectorGui.Add("Text", "x110 yp w18", translate(">"))
		inspectorGui.Add("Edit", "x130 yp-2 w50 Number vfrontHSThresholdEdit", 25).OnEvent("LoseFocus", (*) {
			if !validateInteger(10, 100, inspectorGui["frontHSThresholdEdit"], "Validate"
									   , inspectorGui["frontHSThresholdEdit"].Value)
				inspectorGui["frontHSThresholdEdit"].Text := 25
			else
				this.HighspeedThreshold["Front"] := inspectorGui["frontHSThresholdEdit"].Value
		})
		inspectorGui.Add("UpDown", "x130 yp w50 h23 Range10-100", 25)
		inspectorGui.Add("Text", "x182 yp+2 w40 ", translate("mm/s"))

		inspectorGui.Add("Text", "x8 yp+24 w100", translate("Highspeed (Rear)"))
		inspectorGui.Add("Text", "x110 yp w18", translate(">"))
		inspectorGui.Add("Edit", "x130 yp-2 w50 Number vrearHSThresholdEdit", 25).OnEvent("LoseFocus", (*) {
			if !validateInteger(10, 100, inspectorGui["rearHSThresholdEdit"], "Validate"
									   , inspectorGui["rearHSThresholdEdit"].Value)
				inspectorGui["rearHSThresholdEdit"].Text := 25
			else
				this.HighspeedThreshold["Rear"] := inspectorGui["rearHSThresholdEdit"].Value
		})
		inspectorGui.Add("UpDown", "x130 yp w50 h23 Range10-100", 25)
		inspectorGui.Add("Text", "x182 yp+2 w40 ", translate("mm/s"))

		inspectorGui.Add("DropDownList", "x257 ys w100 X:Move Choose1 vscopeDropDown", collect(["Full Lap", "Track Position"], translate)).OnEvent("Change", (*) {
			this.updateState()

			this.updateCharts()
		})
		inspectorGui.Add("Text", "x359 yp+2 w20 Right X:Move", translate("+/-"))
		inspectorGui.Add("Edit", "x380 yp-2 w40 Number X:Move vscopeRangeEdit", 100).OnEvent("LoseFocus", (*) {
			if !validateInteger(50, 500, inspectorGui["scopeRangeEdit"], "Validate"
									   , inspectorGui["scopeRangeEdit"].Text)
				inspectorGui["scopeRangeEdit"].Text := 100

			this.updateCharts()

			this.updateState()
		})
		inspectorGui.Add("Text", "x422 yp+2 w65 X:Move", translate("Meter"))

		tabView := inspectorGui.Add("Tab3", "x8 ys+50 w480 h480 W:Grow H:Grow Section", collect(["Histogram", "Details"], translate))

		tabView.UseTab(1)

		inspectorGui.Add("Text", "x257 ys+30 w120 X:Move", translate("Scale (Y-Axis)"))
		inspectorGui.Add("DropDownList", "x380 yp-4 w100 X:Move Choose1 vlayoutDropDown", collect(["Logarithmic", "Linear"], translate)).OnEvent("Change", (*) {
			this.Logarithmic := (inspectorGui["layoutDropDown"].Value == 1)
		})

		this.iVelocityHistograms := inspectorGui.Add("HTMLViewer", "x16 yp+26 w464 h414 W:Grow H:Grow Border vhistogramViewer")

		this.iVelocityHistograms.document.open()
		this.iVelocityHistograms.document.write("")
		this.iVelocityHistograms.document.close()

		tabView.UseTab(2)

		inspectorGui.Add("Text", "x16 ys+30 w80", translate("Wheel(s)"))
		inspectorGui.Add("DropDownList", "x98 yp-4 w100 Choose1 vwheelsDropDown", collect(["All", "Front", "Rear", "Front Left", "Front Right", "Rear Left", "Rear Right"], translate)).OnEvent("Change", (*) {
			local chosen := inspectorGui["wheelsDropDown"].Value

			if (chosen == 1)
				this.iWheels := ["Front Left", "Front Right", "Rear Left", "Rear Right"]
			else if (chosen == 2)
				this.iWheels := ["Front Left", "Front Right"]
			else if (chosen == 3)
				this.iWheels := ["Rear Left", "Rear Right"]
			else
				this.iWheels := [["Front Left"], ["Front Right"], ["Rear Left"], ["Rear Right"]][chosen - 3]

			this.updateDetails()

			this.updateState()
		})

		inspectorGui.Add("Text", "x257 ys+30 w120 X:Move", translate("Suspension Dynamics"))
		inspectorGui.Add("DropDownList", "x380 yp-4 w100 X:Move Choose2 vDisplayDropDown", collect(["Deflection", "Velocity", "Acceleration", "HS / LS"], translate)).OnEvent("Change", (*) {
			this.iChartType := ["Deflection", "Velocity"
							  , "Acceleration", "HS / LS"][inspectorGui["displayDropDown"].Value]

			this.updateDetails()

			this.updateState()
		})

		this.iDetailsChart := inspectorGui.Add("HTMLViewer", "x16 yp+26 w464 h414 W:Grow H:Grow Border vdetailsViewer")

		this.iDetailsChart.document.open()
		this.iDetailsChart.document.write("")
		this.iDetailsChart.document.close()

		inspectorGui.Add(SuspensionInspector.InspectorResizer(this))

		this.updateState()
	}

	show() {
		local x, y, w, h

		this.createGui()

		if getWindowPosition("Telemetry Browser.Suspension Inspector", &x, &y)
			this.Window.Show("x" . x . " y" . y)
		else
			this.Window.Show()

		if getWindowSize("Telemetry Browser.Suspension Inspector", &w, &h)
			this.Window.Resize("Initialize", w, h)

		this.updateCharts()
	}

	close() {
		if this.TelemetryViewer
			this.TelemetryViewer.closedSuspensionInspector()

		this.Window.Destroy()
	}

	updateState() {
		if (this.Window["scopeDropDown"].Value = 1) {
			this.Window["scopeRangeEdit"].Enabled := false
			this.Window["scopeRangeEdit"].Text := ""
		}
		else {
			this.Window["scopeRangeEdit"].Enabled := true

			if (this.Window["scopeRangeEdit"].Text = "")
				this.Window["scopeRangeEdit"].Text := 100
		}
	}

	updateCharts() {
		this.updateHistogram()
		this.updateDetails()
	}

	updateHistogram() {
		this.showSuspensionHistogram(this.Telemetry)

		this.updateState()
	}

	updateDetails() {
		this.showSuspensionDetails(this.Telemetry)

		this.updateState()
	}

	windowResized() {
		this.iVelocityHistograms.Resized()

		this.updateCharts()
	}

	telemetryChanged() {
		this.iPositionX := kUndefined
		this.iPositionY := kUndefined

		this.updateCharts()
	}

	positionSelected(posX, posY) {
		this.TrackPosition := {X: posX, Y: posY}
	}

	showSuspensionHistogram(telemetry, referenceTelemetry := false) {
		local chartArea := this.iVelocityHistograms

		if chartArea {
			chartArea.document.open()
			chartArea.document.write(this.createSuspensionHistogram(telemetry, referenceTelemetry))
			chartArea.document.close()
		}
	}

	showSuspensionDetails(telemetry, referenceTelemetry := false) {
		local chartArea := this.iDetailsChart

		if chartArea {
			chartArea.document.open()
			chartArea.document.write(this.createSuspensionDetails(telemetry, referenceTelemetry))
			chartArea.document.close()
		}
	}

	createSuspensionHistogram(telemetry, referenceTelemetry := false, margin := 0) {
		local key := ((telemetry ? ObjPtr(telemetry) : false)
					. (referenceTelemetry ? ObjPtr(referenceTelemetry) : false)
					. margin . this.Logarithmic . this.HighSpeedThreshold["Front"] . this.HighSpeedThreshold["Rear"]
					. this.Mode . this.Range . this.iPositionX . this.iPositionY)
		local drawChartFunctions := []
		local counts, maxSpeed, maxCount, sumCount, drawChartFunction, before, after, speeds
		local ignore, wheel, w, h, hsThreshold, frontHSThreshold, rearHSThreshold, color1, color2, position
		local position, startIndex, endIndex

		static drawerCache := Cache(10)

		if drawerCache.Has(key) {
			if isDebug()
				logMessage(kLogDebug, "Cache hit in SuspensionInspector.createSuspensionHistogram...")

			drawChartFunctions := drawerCache[key]
		}
		else {
			if isDebug()
				logMessage(kLogDebug, "Cache miss in SuspensionInspector.createSuspensionHistogram...")

			frontHSThreshold := this.HighSpeedThreshold["Front"]
			rearHSThreshold := this.HighSpeedThreshold["Rear"]

			color1 := Random(1, SuspensionInspector.Colors.Length)

			loop
				color2 := Random(1, SuspensionInspector.Colors.Length)
			until (color1 != color2)

			color1 := SuspensionInspector.Colors[color1]
			color2 := SuspensionInspector.Colors[color2]

			position := this.TrackPosition

			if (position && (this.Mode = "Position") && telemetry) {
				if !telemetry.TelemetryAnalyzer.findTrackRange(telemetry, position.X, position.Y, this.Range
															 , &startIndex, &endIndex) {
					startIndex := 1
					endIndex := telemetry.Data.Length
				}
			}
			else if telemetry {
				startIndex := 1
				endIndex := telemetry.Data.Length
			}
			else {
				startIndex := 0
				endIndex := 0
			}

			for ignore, wheel in ["FL", "FR", "RL", "RR"] {
				drawChartFunction := ("function drawChart" . wheel . "() {")

				speeds := TelemetryAnalyzer.computeSuspensionSpeedDeltas(telemetry, wheel, startIndex, endIndex)
				counts := TelemetryAnalyzer.computeMovementDistribution(speeds, 10, , &maxSpeed, , &sumCount)

				drawChartFunction .= "`nvar data = google.visualization.arrayToDataTable(["
				drawChartFunction .= "`n['" . translate("Speed (mm/s)") . "', '" . translate(this.Logarithmic ? "log #" : "#") . "', { role: 'style' } ]"

				hsThreshold := (((wheel = "FL") || (wheel = "FR")) ? frontHsThreshold : rearHSThreshold)

				loop 21 {
					speed := (- maxSpeed + ((A_Index / 21) * 2 * maxSpeed))

					drawChartFunction .= (",`n[" . speed . ", "
												 . ((sumCount > 0) ? (counts[A_Index] / sumCount * 100) : 0) . ", '"
												 . ("color: " . ((Abs(speed) > hsThreshold) ? color1 : color2)) . "']")
				}

				drawChartFunction .= "`n]);"

				drawChartFunction .= ("`nvar options = { title: '" . translate(this.Logarithmic ? "log %" : "%") . "', titlePosition: 'in', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "', bold: false }, legend: 'none', backgroundColor: '#" . this.Window.AltBackColor . "', vAxis: { " . (this.Logarithmic ? "logScale: true, " : "") . "minValue: 0, titleTextStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}, gridlines: { count: 0 }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}}, hAxis: { minValue: " . -maxSpeed . ", maxValue: " . maxSpeed . ", gridlines: { count: 5, color: '#" . this.Window.Theme.GridColor . "', textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'} }, title: '" . translate("Speed (mm/s)") . "', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "' }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "' } } };")
				drawChartFunction .= "`nvar chart = new google.visualization.ColumnChart(document.getElementById('chart" . wheel . "')); chart.draw(data, options); }"

				drawChartFunctions.Push(drawChartFunction)
			}

			drawerCache[key] := drawChartFunctions
		}

		before := "
		(
			<meta charset='utf-8'>
			<head>
				<style>
					.headerStyle { height: 25; font-size: 11px; font-weight: 500; background-color: #%headerBackColor%; }
					.rowStyle { font-size: 11px; color: #%fontColor%; background-color: #%evenRowBackColor%; }
					.oddRowStyle { font-size: 11px; color: #%fontColor%; background-color: #%oddRowBackColor%; }
				</style>
				%chartScript%
				<script type="text/javascript">
					%chartLoad%
		)"

		before := substituteVariables(before, {chartScript: getGoogleChartsScriptTag()
											 , chartLoad: getGoogleChartsLoadStatement("drawChart"
																					 , "corechart", "table", "scatter")
											 , fontColor: this.Window.Theme.TextColor
											 , headerBackColor: this.Window.Theme.ListBackColor["Header"]
											 , evenRowBackColor: this.Window.Theme.ListBackColor["EvenRow"]
											 , oddRowBackColor: this.Window.Theme.ListBackColor["OddRow"]})

		after := "
		(
				</script>
			</head>
		)"

		before .= ("function drawChart() { drawChartFL(); drawChartFR(); drawChartRL(); drawChartRR(); } "
				 . values2String(A_Space, drawChartFunctions*))

		margins := substituteVariables("style='overflow: auto' leftmargin='%margin%' topmargin='%margin%' rightmargin='%margin%' bottommargin='%margin%'"
									 , {margin: margin})

		ControlGetPos( , , &w, &h, this.Window["histogramViewer"])

		w := Round((w / 2) - 8)
		h := Round((h / 2) - 8)

		return ("<html>" . before . after . "<body style='background-color: #" . this.Window.AltBackColor . "' " . margins . "><style> div, table { color: '" . this.Window.Theme.TextColor . "'; font-family: Arial, Helvetica, sans-serif; font-size: 11px }</style><style> #header { font-size: 12px; } table, p, div { color: #" . this.Window.Theme.TextColor . " } </style><table><tr><td><div id=`"chartFL`" style=`"width: " . w . "; height: " . h . "`"></div></td><td><div id=`"chartFR`" style=`"width: " . w . "; height: " . h . "`"></div></td></tr><tr><td><div id=`"chartRL`" style=`"width: " . w . "; height: " . h . "`"></div></td><td><div id=`"chartRR`" style=`"width: " . w . "; height: " . h . "`"></div></td></tr></table></body></html>")
	}

	createSuspensionDetails(telemetry, referenceTelemetry := false, margin := 0) {
		local key := ((telemetry ? ObjPtr(telemetry) : false)
					. (referenceTelemetry ? ObjPtr(referenceTelemetry) : false)
					. margin . this.Logarithmic . this.HighSpeedThreshold["Front"] . this.HighSpeedThreshold["Rear"]
					. this.Mode . this.Range . this.iPositionX . this.iPositionY
					. values2String(".", this.Wheels*) . this.ChartType)
		local drawChartFunction, before, after, values, series, speed
		local ignore, wheel, w, h, hsThreshold, frontHSThreshold, rearHSThreshold, color1, color2, range
		local position, index, rowIndex, startIndex, endIndex, distance, lastDistance, startDistance, count, skip
		local flLSCount, flHSCount, frLSCount, frHSCount, rlLSCount, rlHSCount, rrLSCount, rrHSCount

		static valueTypes := CaseInsensitiveMap("Deflection", "mm", "Velocity", "mm/s", "Acceleration", "m/s²")
		static drawerCache := Cache(10)

		if drawerCache.Has(key) {
			if isDebug()
				logMessage(kLogDebug, "Cache hit in SuspensionInspector.createSuspensionDetails...")

			drawChartFunction := drawerCache[key]
		}
		else {
			if isDebug()
				logMessage(kLogDebug, "Cache miss in SuspensionInspector.createSuspensionDetails...")

			frontHSThreshold := this.HighSpeedThreshold["Front"]
			rearHSThreshold := this.HighSpeedThreshold["Rear"]

			color1 := Random(1, SuspensionInspector.Colors.Length)

			loop
				color2 := Random(1, SuspensionInspector.Colors.Length)
			until (color1 != color2)

			color1 := SuspensionInspector.Colors[color1]
			color2 := SuspensionInspector.Colors[color2]

			position := this.TrackPosition
			range := false

			if (position && (this.Mode = "Position") && telemetry) {
				range := this.Range

				if !telemetry.TelemetryAnalyzer.findTrackRange(telemetry, position.X, position.Y, range
															 , &startIndex, &endIndex) {
					startIndex := 1
					endIndex := telemetry.Data.Length
				}
			}
			else if telemetry {
				startIndex := 1
				endIndex := telemetry.Data.Length
			}
			else {
				startIndex := 0
				endIndex := 0
			}

			if (this.ChartType = "HS / LS") {
				drawChartFunction .= "function drawChart() {"

				drawChartFunction .= "`nvar data = google.visualization.arrayToDataTable(["
				drawChartFunction .= ("`n['" . translate("Meter") . "','" . translate("HS") . "','" . translate("LS") . "']")

				series := []
				flLSCount := 0
				flHSCount := 0
				frLSCount := 0
				frHSCount := 0
				rlLSCount := 0
				rlHSCount := 0
				rrLSCount := 0
				rrHSCount := 0

				for ignore, wheel in this.Wheels
					series.Push(TelemetryAnalyzer.computeSuspensionSpeeds(telemetry, wheel, startIndex, endIndex))

				startDistance := kUndefined

				if (telemetry && (telemetry.Data.Length > 0) && (telemetry.getValue(1, "Distance") != kUndefined)) {
					index := startIndex - 1

					count := 0
					skip := Round(telemetry.Data.Length / 500)

					loop (endIndex - startIndex) {
						index += 1

						rowIndex := A_Index

						for ignore, wheel in this.Wheels {
							wheel := SuspensionInspector.WheelTypes[wheel]
							speed := series[A_Index][rowIndex]

							if inList(["FL", "FR"], wheel) {
								if (speed > frontHSThreshold)
									%wheel%HSCount += 1
								else
									%wheel%LSCount += 1
							}
							else {
								if (speed > rearHSThreshold)
									%wheel%HSCount += 1
								else
									%wheel%LSCount += 1
							}
						}

						if (isSet(count) && (++count != 1)) {
							if (count > skip)
								count := 0

							continue
						}

						distance := telemetry.getValue(index, "Distance")

						if (startDistance == kUndefined)
							startDistance := distance

						drawChartFunction .= (",`n[" . (range ? (distance - startDistance - range) : distance) . ","
													 . (flHSCount + frHSCount + rlHSCount + rrHSCount) . ","
													 . (flLSCount + frLSCount + rlLSCount + rrLSCount) . "]")

						flLSCount := 0
						flHSCount := 0
						frLSCount := 0
						frHSCount := 0
						rlLSCount := 0
						rlHSCount := 0
						rrLSCount := 0
						rrHSCount := 0
					}
				}
				else {
					values := []

					for ignore, wheel in this.Wheels
						values.Push(0)

					drawChartFunction .= (",`n[0,0,0]")
				}

				drawChartFunction .= "`n]);"

				if (startDistance == kUndefined)
					startDistance := 0

				drawChartFunction .= ("`nvar options = { curveType: 'function', title: '" . translate("#") . "', titlePosition: 'in', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "', bold: false }, backgroundColor: '#" . this.Window.AltBackColor . "', vAxis: { minValue: 0, titleTextStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}, gridlines: { count: 0 }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}}, hAxis: { " . (!range ? ("minValue: " . startDistance . ",") : "") . " gridlines: { color: '#" . this.Window.Theme.GridColor . "', textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'} }, chartArea: { left: '0%', right: '20%', top: '0%', bottom: '0%' }, title: '" . translate("Meter") . "', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "' }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "' } } };")
				drawChartFunction .= "`nvar chart = new google.visualization.LineChart(document.getElementById('chart')); chart.draw(data, options); }"
			}
			else {
				drawChartFunction .= "function drawChart() {"

				drawChartFunction .= "`nvar data = google.visualization.arrayToDataTable(["
				drawChartFunction .= ("`n['" . translate("Meter") . "'")

				for ignore, wheel in this.Wheels
					drawChartFunction .= (", '" . translate(SuspensionInspector.WheelTypes[wheel]) . "'")

				drawChartFunction .= "]"

				series := []

				for ignore, wheel in this.Wheels {
					switch this.ChartType, false {
						case "Deflection":
							values := TelemetryAnalyzer.computeSuspensionDeflections(telemetry, wheel, startIndex, endIndex)
						case "Velocity":
							values := TelemetryAnalyzer.computeSuspensionSpeeds(telemetry, wheel, startIndex, endIndex)
						case "Acceleration":
							values := TelemetryAnalyzer.computeSuspensionAccelerations(telemetry, wheel, startIndex, endIndex)
					}

					series.Push(values)
				}

				startDistance := kUndefined

				if (telemetry && (telemetry.Data.Length > 0) && (telemetry.getValue(1, "Distance") != kUndefined)) {
					index := startIndex - 1
					lastDistance := 0

					if (telemetry.Data.Length > 1000) {
						count := 0
						skip := Round(telemetry.Data.Length / 2000)
					}

					loop (endIndex - startIndex) {
						index += 1

						if (isSet(count) && (++count != 1)) {
							if (count > skip)
								count := 0

							continue
						}

						distance := telemetry.getValue(index, "Distance")

						if (startDistance == kUndefined)
							startDistance := distance

						if (distance > lastDistance) {
							rowIndex := A_Index
							values := []

							for ignore, wheel in this.Wheels
								try {
									values.Push(series[A_Index][rowIndex])
								}
								catch Any {
									values.Push(kNull)
								}

							if exist(values, (v) => ((v = kNull) || (v = 0)))
								continue

							drawChartFunction .= (",`n[" . (range ? (distance - startDistance - range) : distance) . ","
														 . values2String(", ", values*) . "]")

							lastDistance := distance
						}
					}
				}
				else {
					values := []

					for ignore, wheel in this.Wheels
						values.Push(0)

					drawChartFunction .= (",`n[" . 0 . "," . values2String(", ", values*) . "]")
				}

				drawChartFunction .= "`n]);"

				if (startDistance == kUndefined)
					startDistance := 0

				drawChartFunction .= ("`nvar options = { legend: {position: 'right', textStyle: { color: '" . this.Window.Theme.TextColor . "'}}, curveType: 'function', title: '" . translate(valueTypes[this.ChartType]) . "', titlePosition: 'in', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "', bold: false }, backgroundColor: '#" . this.Window.AltBackColor . "', vAxis: { titleTextStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}, gridlines: { count: 0 }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'}}, hAxis: { " . (!range ? ("minValue: " . startDistance . ",") : "") . "gridlines: { color: '#" . this.Window.Theme.GridColor . "', textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "'} }, chartArea: { left: '0%', right: '20%', top: '0%', bottom: '0%' }, title: '" . translate("Meter") . "', titleTextStyle: { color: '" . this.Window.Theme.TextColor . "' }, textStyle: { color: '" . this.Window.Theme.TextColor["Grid"] . "' } } };")
				drawChartFunction .= "`nvar chart = new google.visualization.LineChart(document.getElementById('chart')); chart.draw(data, options); }"
			}

			drawerCache[key] := drawChartFunction
		}

		before := "
		(
			<meta charset='utf-8'>
			<head>
				<style>
					.headerStyle { height: 25; font-size: 11px; font-weight: 500; background-color: #%headerBackColor%; }
					.rowStyle { font-size: 11px; color: #%fontColor%; background-color: #%evenRowBackColor%; }
					.oddRowStyle { font-size: 11px; color: #%fontColor%; background-color: #%oddRowBackColor%; }
				</style>
				%chartScript%
				<script type="text/javascript">
					%chartLoad%
		)"

		before := substituteVariables(before, {chartScript: getGoogleChartsScriptTag()
											 , chartLoad: getGoogleChartsLoadStatement("drawChart"
																					 , "corechart", "table", "scatter")
											 , fontColor: this.Window.Theme.TextColor
											 , headerBackColor: this.Window.Theme.ListBackColor["Header"]
											 , evenRowBackColor: this.Window.Theme.ListBackColor["EvenRow"]
											 , oddRowBackColor: this.Window.Theme.ListBackColor["OddRow"]})

		after := "
		(
				</script>
			</head>
		)"

		before .= drawChartFunction

		margins := substituteVariables("style='overflow: auto' leftmargin='%margin%' topmargin='%margin%' rightmargin='%margin%' bottommargin='%margin%'"
									 , {margin: margin})

		ControlGetPos( , , &w, &h, this.Window["detailsViewer"])

		w := w - 8
		h := h - 8

		return ("<html>" . before . after . "<body style='background-color: #" . this.Window.AltBackColor . "' " . margins . "><style> div, table { color: '" . this.Window.Theme.TextColor . "'; font-family: Arial, Helvetica, sans-serif; font-size: 11px }</style><style> #header { font-size: 12px; } table, p, div { color: #" . this.Window.Theme.TextColor . " } </style><div id=`"chart`" style=`"width: " . w . "; height: " . h . "`"></div></body></html>")
	}
}

class TrackMap {
	iTelemetryViewer := false

	iWindow := false

	iSimulator := false
	iTrack := false

	iTrackDisplay := false
	iTrackDisplayArea := false

	iTrackMap := false
	iTrackImage := false

	iTrackMapMode := "Position"

	iTrackSections := []

	iLastTrackPosition := false

	iEditorTask := false

	iClosed := false

	class TrackMapWindow extends Window {
		iMap := false

		__New(map, arguments*) {
			this.iMap := map

			super.__New(arguments*)
		}

		Close(*) {
			if !this.iMap.TelemetryViewer
				return true
			else
				this.iMap.close()
		}
	}

	class TrackMapResizer extends Window.Resizer {
		iTrackMap := false
		iRedraw := false

		__New(trackMap, arguments*) {
			this.iTrackMap := trackMap

			super.__New(trackMap.Window, arguments*)

			Task.startTask(ObjBindMethod(this, "RedrawTrackMap"), 500, kHighPriority)
		}

		Resize(deltaWidth, deltaHeight) {
			this.iRedraw := true
		}

		RedrawTrackMap() {
			local ignore, button

			if this.iRedraw {
				for ignore, button in ["LButton", "MButton", "RButton"]
					if GetKeyState(button)
						return Task.CurrentTask

				this.iRedraw := false

				this.iTrackMap.updateTrackMap()

				try {
					WinRedraw(this.iTrackMap.Window)
				}
				catch Any as exception {
					logError(exception)

					return false
				}
			}

			return Task.CurrentTask
		}
	}

	TelemetryViewer {
		Get {
			return this.iTelemetryViewer
		}
	}

	Window {
		Get {
			return this.iWindow
		}
	}

	Control[name] {
		Get {
			return this.Window[name]
		}
	}

	Simulator {
		Get {
			return this.iSimulator
		}
	}

	Track {
		Get {
			return this.iTrack
		}
	}

	TrackMap {
		Get {
			return this.iTrackMap
		}
	}

	TrackImage {
		Get {
			return this.iTrackImage
		}
	}

	TrackMapMode {
		Get {
			return this.iTrackMapMode
		}
	}

	TrackSections[key?] {
		Get {
			return (isSet(key) ? this.iTrackSections[key] : this.iTrackSections)
		}

		Set {
			return (isSet(key) ? (this.iTrackSections[key] := value) : (this.iTrackSections := value))
		}
	}

	__New(simulator, track, telemetryViewer := false) {
		this.iTelemetryViewer := telemetryViewer

		this.iSimulator := simulator
		this.iTrack := track

		if !telemetryViewer
			this.iTrackMapMode := "Sections"
	}

	createGui() {
		local mapGui

		validateZoom(field, operation, value?) {
			if (operation = "Validate")
				return (isInteger(value) && (value >= 100) && (value <= 400))
		}

		selectTrackPosition(*) {
			local coordinateX := false
			local coordinateY := false
			local scrollbar := this.Window.Scrollbar
			local scrollX := scrollbar.GetScrollInfo(scrollbar.SB_HORZ).Pos
			local scrollY := scrollbar.GetScrollInfo(scrollbar.SB_VERT).Pos
			local action := false
			local section := false
			local x, y, moved, startX, startY, originalX, originalY, currentX, currentY, msgResult

			MouseGetPos(&x, &y)

			x := screen2Window(x)
			y := screen2Window(y)

			startX := x
			startY := y

			moved := false

			if this.findTrackCoordinate(x - this.iTrackDisplayArea[1], y - this.iTrackDisplayArea[2], &coordinateX, &coordinateY) {
				if (this.TrackMapMode = "Position")
					this.trackClicked(coordinateX, coordinateY)
				else {
					section := this.findTrackSection(coordinateX, coordinateY)

					if section {
						if (false && GetKeyState("Ctrl")) {
							msgResult := withBlockedWindows(MsgDlg, translate("Do you really want to delete the selected section?")
																  , translate("Delete")
																  , {Options: 262436, Mode: "Question"
																   , Buttons: collect(["Yes", "No"], translate)})

							if (msgResult = translate("Yes"))
								this.deleteTrackSection(section)
						}
						else {
							originalX := section.X
							originalY := section.Y

							while (GetKeyState("LButton")) {
								MouseGetPos(&x, &y)

								x := screen2Window(x)
								y := screen2Window(y)

								if ((Abs(startX - x) > 15) || (Abs(startY - y) > 15))
									moved := true

								if this.findTrackCoordinate(x - this.iTrackDisplayArea[1], y - this.iTrackDisplayArea[2], &coordinateX, &coordinateY) {
									section.X := coordinateX
									section.Y := coordinateY

									this.updateTrackMap()
								}
							}

							currentX := section.X
							currentY := section.Y

							section.X := originalX
							section.Y := originalY

							if moved {
								section.X := currentX
								section.Y := currentY

								this.updateTrackSections()
							}
							else {
								this.updateTrackMap()

								this.sectionClicked(originalX, originalY, section)
							}
						}
					}
					else
						this.trackClicked(coordinateX, coordinateY)
				}
			}
		}

		toggleMode(*) {
			if (this.TrackMapMode = "Position") {
				this.iTrackMapMode := "Sections"

				this.Control["editButton"].Text := translate("Save")

				this.updateTrackMap()
			}
			else {
				this.iTrackMapMode := "Position"

				this.Control["editButton"].Text := translate("Edit")

				if !GetKeyState("Ctrl")
					this.updateTrackSections(true, false)

				this.updateTrackMap(this.Simulator, this.Track)
			}
		}

		save(*) {
			this.updateTrackSections(true, false)

			this.TelemetryViewer.TelemetryCache.Clear()

			this.close(true)
		}

		cancel(*) {
			this.close()
		}

		autoSections(*) {
			this.Window.Block()

			try {
				withBlockedWindows(() {
					withTask(ProgressTask(StrReplace(translate("Scanning track..."), "...", "")), () {
						local trackMap := this.TrackMap
						local lap := this.TelemetryViewer.SelectedLap
						local fileName := this.TelemetryViewer.SelectedLap[true]
						local analyzer := TelemetryAnalyzer(this.Simulator, this.Track)
						local driver, lapTime, sectorTimes, telemetry, index, section

						this.TelemetryViewer.getLapInformation(lap, fileName, &driver, &lapTime, &sectorTimes)

						if (sectorTimes && !first(sectorTimes, (s) => (isNumber(s) && (s != 0))))
							sectorTimes := false

						if this.TelemetryViewer.TelemetryCache.Has(fileName) {
							if isDebug()
								logMessage(kLogDebug, "Cache hit in TelemetryMap.createGui.autoSections...")

							telemetry := this.TelemetryViewer.TelemetryCache[fileName]
						}
						else {
							if isDebug()
								logMessage(kLogDebug, "Cache miss in TelemetryMap.createGui.autoSections...")

							telemetry := analyzer.createTelemetry(false, fileName, driver, lapTime, sectorTimes)
						}

						removeMultiMapValues(trackMap, "Sections")

						this.iTrackSections := analyzer.findTrackSections(telemetry)

						this.updateTrackSections(false)

						for index, section in this.TrackSections {
							setMultiMapValue(trackMap, "Sections", index . ".Index", section.Index)
							setMultiMapValue(trackMap, "Sections", index . ".Nr", section.Nr)
							setMultiMapValue(trackMap, "Sections", index . ".Type", section.Type)
							setMultiMapValue(trackMap, "Sections", index . ".Active", section.Active)
							setMultiMapValue(trackMap, "Sections", index . ".X", section.X)
							setMultiMapValue(trackMap, "Sections", index . ".Y", section.Y)

							if (section.HasProp("Name") && (Trim(section.Name) != ""))
								setMultiMapValue(trackMap, "Sections", index . ".Name", section.Name)
						}

						this.updateTrackMap()
					})
				})
			}
			finally {
				this.Window.Unblock()
			}
		}

		mapGui := TrackMap.TrackMapWindow(this, {Descriptor: "Telemetry Browser.Track Map"
											   , Closeable: (this.TelemetryViewer != false)
											   , Resizeable:  "Deferred", Scrollable: true})

		this.iWindow := mapGui

		this.iTrackDisplayArea := [480, 480, 480, 380]

		mapGui.Add("Picture", "x0 y50 w579 h479 W:Grow H:Grow vtrackDisplayArea")

		this.iTrackDisplay := mapGui.Add("Picture", "x579 y479 BackgroundTrans vtrackDisplay")
		this.iTrackDisplay.OnEvent("Click", selectTrackPosition)

		mapGui.Add("Text", "x0 y0 w588 h40 W:Grow vheaderBackground")

		mapGui.Add("Text", "x148 y6 w286 H:Center Center vtrackNameDisplay")

		mapGui.Add("Text", "x16 yp w46 X:Move(0) vzoomLabel", translate("Zoom"))

		mapGui.Add("Button", "x63 yp-2 w23 h23 Center +0x200 vresizeButton").OnEvent("Click", (*) => mapGui.MinWidth[true] := mapGui.MinWidth)
		setButtonIcon(mapGui["resizeButton"], kIconsDirectory . "Renew.ico", 1, "L4 T4 R4 B4")

		mapGui.Add("Edit", "x88 yp w50 X:Move(0) Number Limit3 vzoomEdit", 100).OnEvent("Change", (*) => this.updateTrackMap())
		mapGui["zoomEdit"].OnValidate("LoseFocus", validateZoom)
		mapGui.Add("UpDown", "xp+32 yp w18 X:Move(0) Range100-400 vzoomUpDown", 100)
		mapGui.Add("Text", "x140 yp+2 w23 X:Move(0) vzoomPercent", translate("%"))

		if this.TelemetryViewer {
			mapGui.Add("Button", "x415 yp h20 w80 Center +0x200 X:Move vscanButton Hidden", translate("Scan")).OnEvent("Click", autoSections)
			mapGui.Add("Button", "x499 yp h20 w80 Center +0x200 X:Move veditButton", translate("Edit")).OnEvent("Click", toggleMode)
		}
		else {
			mapGui.Add("Button", "x415 yp h20 w80 Center +0x200 X:Move vsaveButton", translate("Save")).OnEvent("Click", save)
			mapGui.Add("Button", "x499 yp h20 w80 Center +0x200 X:Move vcancelButton", translate("Cancel")).OnEvent("Click", cancel)
		}

		mapGui.Add("Text", "x8 yp+29 w580 W:Grow 0x10 vdividerLine")

		mapGui.Add(TrackMap.TrackMapResizer(this))
	}

	show(wait := false) {
		local sessionDB := SessionDatabase()
		local x, y, w, h

		showPositionInfo(*) {
			global gPositionInfoEnabled

			local x, y, coordinateX, coordinateY, window

			static currentAction := false
			static previousAction := false
			static currentSection := false
			static previousSection := false
			static positionInfo := ""

			displayToolTip() {
				SetTimer(displayToolTip, 0)

				ToolTip(positionInfo)

				SetTimer(removeToolTip, 10000)
			}

			removeToolTip() {
				SetTimer(removeToolTip, 0)

				ToolTip()
			}

			MouseGetPos(&x, &y)

			x := screen2Window(x)
			y := screen2Window(y)

			coordinateX := false
			coordinateY := false

			try {
				if this.findTrackCoordinate(x - this.iTrackDisplayArea[1], y - this.iTrackDisplayArea[2], &coordinateX, &coordinateY) {
					previousAction := false

					currentSection := this.findTrackSection(coordinateX, coordinateY)

					if !currentSection
						currentSection := (coordinateX . ";" . coordinateY)

					if (currentSection && (currentSection != previousSection)) {
						ToolTip()

						if isObject(currentSection) {
							if currentSection.HasProp("Nr") {
								if (currentSection.HasProp("Name") && currentSection.Name && (Trim(currentSection.Name) != ""))
									positionInfo := (translate(" (") . currentSection.Name . translate(")"))
								else
									positionInfo := ""

								switch currentSection.Type, false {
									case "Corner":
										positionInfo := (translate("Corner") . A_Space . currentSection.Nr . positionInfo . translate(": "))
									case "Straight":
										positionInfo := (translate("Straight") . A_Space . currentSection.Nr . positionInfo . translate(": "))
									default:
										throw "Unknown section type detected in SessionDatabaseEditor.show..."
								}

								positionInfo .= (Round(currentSection.X, 3) . translate(", ") . Round(currentSection.Y, 3))
							}
							else
								return
						}
						else
							positionInfo := (Round(string2Values(";", currentSection)[1], 3) . translate(", ") . Round(string2Values(";", currentSection)[2], 3))

						SetTimer(removeToolTip, 0)
						SetTimer(displayToolTip, 1000)

						previousSection := currentSection
					}
					else if !currentSection {
						ToolTip()

						SetTimer(removeToolTip, 0)

						previousSection := false
					}
				}
				else {
					ToolTip()

					SetTimer(removeToolTip, 0)

					previousAction := false
					previousSection := false
				}
			}
			catch Any {
				OnMessage(0x0200, showPositionInfo, 0)
			}
		}

		this.createGui()

		if isInstance(wait, Window)
			this.Window.Opt("+Owner" . wait.Hwnd)

		if getWindowPosition("Telemetry Browser.Track Map", &x, &y)
			this.Window.Show("x" . x . " y" . y)
		else
			this.Window.Show()

		this.Window.Scrollbar.AddFixedControls(collect(["headerBackground", "trackNameDisplay", "resizeButton"
													  , "zoomLabel", "zoomEdit", "zoomUpDown", "zoomPercent"
													  , "dividerLine"]
													 , (c) => this.Window[c])*)

		if this.TelemetryViewer
			this.Window.Scrollbar.AddFixedControls(collect(["scanButton", "editButton"], (c) => this.Window[c])*)
		else
			this.Window.Scrollbar.AddFixedControls(collect(["saveButton", "cancelButton"], (c) => this.Window[c])*)

		if getWindowSize("Telemetry Browser.Track Map", &w, &h)
			this.Window.Resize("Initialize", w, h)

		this.loadTrackMap(sessionDB.getTrackMap(this.Simulator, this.Track)
						, sessionDB.getTrackImage(this.Simulator, this.Track))

		this.iEditorTask := PeriodicTask(() {
								local scrollbar, scrollInfo, scrollX, scrollY

								if this.TelemetryViewer {
									if (this.TrackMapMode = "Sections")
										this.Control["editButton"].Text := translate(GetKeyState("Ctrl") ? "Cancel" : "Save")

									if WinActive(this.Window)
										OnMessage(0x0200, showPositionInfo)
									else
										OnMessage(0x0200, showPositionInfo, 0)
								}

								if (GetKeyState("MButton") && WinActive(this.Window)) {
									scrollbar := this.Window.Scrollbar

									scrollX := scrollbar.GetScrollInfo(scrollbar.SB_HORZ).Pos
									scrollY := scrollbar.GetScrollInfo(scrollbar.SB_VERT).Pos

									trackMouse("MButton", (startX, startY, newX, newY) {
										scrollbar.ScrollTo(scrollbar.SB_HORZ, scrollX + (startX - newX))
										scrollbar.ScrollTo(scrollbar.SB_VERT, scrollY + (startY - newY))
									})
								}
							}, 100, kHighPriority)

		this.iEditorTask.start()

		setHotkey("WheelUp", (*) {
			if WinActive(this.Window) {
				this.Window["zoomEdit"].Value := Min(400, this.Window["zoomEdit"].Value + 10)

				this.updateTrackMap()
			}
		}, "On")

		setHotkey("WheelDown", (*) {
			if WinActive(this.Window) {
				this.Window["zoomEdit"].Value := Max(100, this.Window["zoomEdit"].Value - 10)

				this.updateTrackMap()
			}
		}, "On")

		if wait
			while !this.iClosed
				Sleep(100)
	}

	close(saved := false) {
		if this.iEditorTask {
			this.iEditorTask.stop()

			this.iEditorTask := false
		}

		setHotkey("WheelUp", "Off")
		setHotkey("WheelDown", "Off")

		if this.TelemetryViewer
			this.TelemetryViewer.closedTrackMap()

		this.Window.Destroy()

		this.iClosed := (saved ? "Save" : "Cancel")
	}

	editSections(owner := false) {
		this.show(owner ? owner : true)

		return (this.iClosed = "Save")
	}

	getSelectedTrackPosition(&x, &y) {
		if this.iLastTrackPosition {
			x := this.iLastTrackPosition[1]
			y := this.iLastTrackPosition[2]

			return true
		}
		else
			return false
	}

	findTrackSection(coordinateX, coordinateY, threshold := 40) {
		local trackMap := this.TrackMap
		local candidate, deltaX, deltaY, dX, dY
		local index, section

		threshold /= (this.Window["zoomEdit"].Value / 100)

		if ((this.TrackMapMode = "Sections") && trackMap) {
			candidate := false
			deltaX := false
			deltaY := false

			threshold := (threshold / getMultiMapValue(trackMap, "Map", "Scale"))

			for index, section in this.TrackSections {
				dX := Abs(coordinateX - section.X)
				dY := Abs(coordinateY - section.Y)

				if ((dX <= threshold) && (dY <= threshold) && (!candidate || ((dX + dy) < (deltaX + deltaY)))) {
					candidate := section

					deltaX := dx
					deltaY := dy
				}
			}

			return candidate
		}
		else
			return false
	}

	getTrackCoordinateIndex(x, y, threshold := 5) {
		local trackMap := this.TrackMap
		local index := false
		local candidateX, candidateY, deltaX, deltaY, coordX, coordY, dX, dY

		threshold /= (this.Window["zoomEdit"].Value / 100)

		if trackMap {
			candidateX := kUndefined
			candidateY := false
			deltaX := false
			deltaY := false

			loop getMultiMapValue(trackMap, "Map", "Points") {
				coordX := getMultiMapValue(trackMap, "Points", A_Index . ".X")
				coordY := getMultiMapValue(trackMap, "Points", A_Index . ".Y")

				dX := Abs(coordX - x)
				dY := Abs(coordY - y)

				if ((dX <= threshold) && (dY <= threshold) && ((candidateX == kUndefined) || ((dx + dy) < (deltaX + deltaY)))) {
					candidateX := coordX
					candidateY := coordY
					deltaX := dX
					deltaY := dY

					index := A_Index
				}
			}

			return index
		}
		else
			return false
	}

	loadTrackMap(trackMap, trackImage) {
		local directory := kTempDirectory . "Track Images"
		local sections := []
		local image

		deleteDirectory(directory)

		createDirectory(directory)

		image := this.Window.Theme.RecolorizeImage(trackImage)

		this.iTrackMap := trackMap
		this.iTrackImage := image

		this.Control["trackNameDisplay"].Text := SessionDatabase.getTrackName(this.Simulator
																			, getMultiMapValue(trackMap, "General", "Track", ""))

		loop getMultiMapValue(trackMap, "Sections", "Count") {
			sections.Push({Type: getMultiMapValue(trackMap, "Sections", A_Index . ".Type")
						 , Active: getMultiMapValue(trackMap, "Sections", A_Index . ".Active", true)
						 , X: getMultiMapValue(trackMap, "Sections", A_Index . ".X")
						 , Y: getMultiMapValue(trackMap, "Sections", A_Index . ".Y")})

			if hasMultiMapValue(trackMap, "Sections", A_Index . ".Name")
				sections[A_Index].Name := getMultiMapValue(trackMap, "Sections", A_Index . ".Name")
		}

		this.iTrackSections := sections

		this.updateTrackSections(false)

		this.createTrackMap()

		if this.TelemetryViewer {
			this.Control["editButton"].Enabled := true
			this.Control["scanButton"].Visible := ((this.TrackMapMode = "Sections") && !!this.TelemetryViewer.SelectedLap)
			this.Control["editButton"].Text := translate("Edit")
		}
	}

	unloadTrackMap() {
		this.iTrackDisplay.Value := (kIconsDirectory . "Empty.png")

		this.iTrackMap := false
		this.iTrackImage := false

		this.iTrackMapMode := "Position"

		this.Control["editButton"].Enabled := false
		this.Control["scanButton"].Visible := false
		this.Control["editButton"].Text := translate("Edit")
	}

	updateTrackMap(simulator := false, track := false) {
		local load := false
		local sessionDB

		if simulator {
			this.iSimulator := simulator

			load := true
		}

		if track {
			this.iTrack := track

			load := true
		}

		if load {
			sessionDB := SessionDatabase()

			this.unloadTrackMap()

			this.loadTrackMap(sessionDB.getTrackMap(this.Simulator, this.Track)
							, sessionDB.getTrackImage(this.Simulator, this.Track))
		}

		if (this.TrackMap && this.TrackImage)
			if this.iLastTrackPosition
				this.createTrackMap(this.iLastTrackPosition[1], this.iLastTrackPosition[2])
			else
				this.createTrackMap()

		if this.TelemetryViewer
			this.Control["scanButton"].Visible := ((this.TrackMapMode = "Sections") && !!this.TelemetryViewer.SelectedLap)
	}

	updateTrackSections(save := false, async := true) {
		local straights := 0
		local corners := 0
		local sections, index, section

		computeLength(index) {
			local next := ((index = this.TrackSections.Length) ? 1 : (index + 1))
			local distance := 0
			local count := getMultiMapValue(this.TrackMap, "Map", "Points", 0)
			local lastX, lastY, nextX, nextY

			index := this.getTrackCoordinateIndex(this.TrackSections[index].X, this.TrackSections[index].Y)
			next := this.getTrackCoordinateIndex(this.TrackSections[next].X, this.TrackSections[next].Y)

			if (index && next) {
				lastX := getMultiMapValue(this.TrackMap, "Points", index . ".X", 0)
				lastY := getMultiMapValue(this.TrackMap, "Points", index . ".Y", 0)

				index += 1

				loop
					if (index = next)
						break
					else if (index > count)
						index := 1
					else {
						nextX := getMultiMapValue(this.TrackMap, "Points", index . ".X", 0)
						nextY := getMultiMapValue(this.TrackMap, "Points", index . ".Y", 0)

						distance += Sqrt(((nextX - lastX) ** 2) + ((nextY - lastY) ** 2))

						lastX := nextX
						lastY := nextY

						index += 1
					}
				}

			return Round(convertUnit("Length", distance))
		}

		saveTrackMap() {
			local index, section

			removeMultiMapValues(this.TrackMap, "Sections")

			setMultiMapValue(this.TrackMap, "Sections", "Count", this.TrackSections.Length)

			for index, section in sections {
				setMultiMapValue(this.TrackMap, "Sections", index . ".Nr", section.Nr)
				setMultiMapValue(this.TrackMap, "Sections", index . ".Type", section.Type)
				setMultiMapValue(this.TrackMap, "Sections", index . ".Active", section.Active)
				setMultiMapValue(this.TrackMap, "Sections", index . ".Index", section.Index)
				setMultiMapValue(this.TrackMap, "Sections", index . ".X", section.X)
				setMultiMapValue(this.TrackMap, "Sections", index . ".Y", section.Y)

				if (section.HasProp("Name") && (Trim(section.Name) != ""))
					setMultiMapValue(this.TrackMap, "Sections", index . ".Name", section.Name)
			}

			SessionDatabase().updateTrackMap(this.Simulator, this.Track, this.TrackMap)

			if this.TelemetryViewer
				this.TelemetryViewer.trackMapChanged(this.TrackMap)
		}

		sections := this.TrackSections

		for index, section in sections
			section.Index := this.getTrackCoordinateIndex(section.X, section.Y)

		bubbleSort(&sections,  (a, b) => (a.Index > b.Index))

		for index, section in this.TrackSections
			section.Nr := ((section.Type = "Corner") ? ++corners : ++straights)

		if (save && this.TrackMap) {
			sections := this.TrackSections.Clone()

			if async
				Task.startTask(saveTrackMap, 0, kLowPriority)
			else
				saveTrackMap()
		}
	}

	updateTrackPosition(posX?, posY?) {
		if (isSet(posX) && isNumber(posX)) {
			this.iLastTrackPosition := [posX, posY]

			if this.TrackMap
				this.createTrackMap(posX, posY)
		}
		else {
			this.iLastTrackPosition := false

			if this.TrackMap
				this.createTrackMap()
		}

		if this.TelemetryViewer
			this.Control["scanButton"].Visible := ((this.TrackMapMode = "Sections") && !!this.TelemetryViewer.SelectedLap)
	}

	findTrackCoordinate(x, y, &coordinateX, &coordinateY, threshold := 40) {
		local trackMap := this.TrackMap
		local trackImage := this.TrackImage
		local zoom := (this.Window["zoomEdit"].Value / 100)
		local scrollbar := this.Window.Scrollbar
		local scrollX := scrollbar.GetScrollInfo(scrollbar.SB_HORZ).Pos
		local scrollY := scrollbar.GetScrollInfo(scrollbar.SB_VERT).Pos
		local scale, offsetX, offsetY, marginX, marginY, width, height, imgWidth, imgHeight, imgScale
		local candidateX, candidateY, deltaX, deltaY, coordX, coordY, dX, dY

		x += scrollX
		y += scrollY

		threshold /= (this.Window["zoomEdit"].Value / 100)

		if (trackMap && trackImage) {
			scale := getMultiMapValue(trackMap, "Map", "Scale")

			offsetX := getMultiMapValue(trackMap, "Map", "Offset.X")
			offsetY := getMultiMapValue(trackMap, "Map", "Offset.Y")

			marginX := getMultiMapValue(trackMap, "Map", "Margin.X")
			marginY := getMultiMapValue(trackMap, "Map", "Margin.Y")

			width := this.iTrackDisplayArea[3]
			height := this.iTrackDisplayArea[4]

			imgWidth := ((getMultiMapValue(trackMap, "Map", "Width") + (2 * marginX)) * scale)
			imgHeight := ((getMultiMapValue(trackMap, "Map", "Height") + (2 * marginY)) * scale)

			imgScale := Min(width / imgWidth, height / imgHeight)

			x := (x / imgScale)
			y := (y / imgScale)

			x := ((x / scale) - offsetX - marginX)
			y := ((y / scale) - offsetY - marginY)

			candidateX := kUndefined
			candidateY := false
			deltaX := false
			deltaY := false

			threshold := (threshold / scale)

			loop getMultiMapValue(trackMap, "Map", "Points") {
				coordX := getMultiMapValue(trackMap, "Points", A_Index . ".X")
				coordY := getMultiMapValue(trackMap, "Points", A_Index . ".Y")

				dX := Abs(coordX - x)
				dY := Abs(coordY - y)

				if ((dX <= threshold) && (dY <= threshold) && ((candidateX == kUndefined) || ((dx + dy) < (deltaX + deltaY)))) {
					candidateX := coordX
					candidateY := coordY
					deltaX := dX
					deltaY := dY
				}
			}

			if (candidateX != kUndefined) {
				coordinateX := candidateX
				coordinateY := candidateY

				return true
			}
			else
				return false
		}
		else
			return false
	}

	trackClicked(coordinateX, coordinateY) {
		local action, section

		if (this.TrackMapMode = "Position") {
			this.TelemetryViewer.TelemetryChart.selectPosition(coordinateX, coordinateY)

			this.updateTrackPosition(coordinateX, coordinateY)
		}
		else {
			section := this.chooseTrackSectionType()

			if section {
				section.X := coordinateX
				section.Y := coordinateY

				this.addTrackSection(section)
			}
		}
	}

	sectionClicked(coordinateX, coordinateY, section) {
		local newSection

		newSection := this.chooseTrackSectionType(section)

		if (newSection = "Delete")
			this.deleteTrackSection(section)
		else if newSection
			this.updateTrackSection(newSection)
	}

	addTrackSection(section) {
		this.TrackSections.Push(section)

		this.updateTrackSections()
		this.updateTrackMap()
	}

	updateTrackSection(section) {
		local index, candidate

		for index, candidate in this.TrackSections
			if ((section.X = candidate.X) && (section.Y = candidate.Y)) {
				this.TrackSections[index] := section

				this.updateTrackSections()
				this.updateTrackMap()

				break
			}
	}

	deleteTrackSection(section) {
		local index, candidate

		for index, candidate in this.TrackSections
			if ((section.X = candidate.X) && (section.Y = candidate.Y)) {
				this.TrackSections.RemoveAt(index)

				this.updateTrackSections()
				this.updateTrackMap()

				break
			}
	}

	chooseTrackSectionType(section := false) {
		local result := false
		local sectionsMenu := Menu()
		local cornerLabel := translate("Corner")
		local straightLabel := translate("Straight")

		if (section && (section.Type = "Corner"))
			cornerLabel .= translate("...")

		sectionsMenu.Add(cornerLabel, (*) => (result := "Corner"))

		if (section && (section.Type = "Straight"))
			straightLabel .= translate("...")

		sectionsMenu.Add(straightLabel, (*) => (result := "Straight"))

		if section {
			if (section.Type = "Corner")
				sectionsMenu.Check(cornerLabel)
			else
				sectionsMenu.Check(straightLabel)

			sectionsMenu.Add()

			sectionsMenu.Add(translate("Active"), (*) {
				if section.Active
					result := "Deactivate"
				else
					result := "Activate"
			})
			sectionsMenu.Check(translate("Active"))

			sectionsMenu.Add(translate("Delete"), (*) => (result := "Delete"))
		}

		sectionsMenu.Add()

		sectionsMenu.Add(translate("Cancel"), (*) => (result := "Cancel"))

		this.Window.Block()

		try {
			sectionsMenu.Show()

			while (!result && !GetKeyState("Esc"))
				Sleep(100)

			if (result = "Delete")
				return result
			else if (result && (result != "Cancel")) {
				if section {
					section := section.Clone()

					if ((result = "Corner") && (section.Type = "Corner")) {
						result := withBlockedWindows(InputDlg, translate("Please enter the name of the corner:"), translate("Corner"), "w300 h100", section.HasProp("Name") ? section.Name : "")

						if (result.Result = "Ok")
							section.Name := result.Value

						result := "Corner"
					}
					else if ((result = "Straight") && (section.Type = "Straight")) {
						result := withBlockedWindows(InputDlg, translate("Please enter the name of the straight:"), translate("Straight"), "w300 h100", section.HasProp("Name") ? section.Name : "")

						if (result.Result = "Ok")
							section.Name := result.Value

						result := "Straight"
					}
					else if (result = "Corner")
						section.Type := "Corner"
					else if (result = "Straight")
						section.Type := "Straight"
					else if (result = "Activate")
						section.Active := true
					else if (result = "Deactivate")
						section.Active := false

					result := section.Type
				}
				else {
					section := Object()

					section.Active := true
				}

				section.Type := result

				return section
			}
			else
				return false
		}
		finally {
			this.Window.Unblock()
		}
	}

	createTrackMap(posX?, posY?) {
		local trackMap := this.TrackMap
		local trackImage := this.TrackImage
		local zoom := (this.Window["zoomEdit"].Value / 100)
		local scale := getMultiMapValue(trackMap, "Map", "Scale")
		local offsetX := getMultiMapValue(trackMap, "Map", "Offset.X")
		local offsetY := getMultiMapValue(trackMap, "Map", "Offset.Y")
		local marginX := getMultiMapValue(trackMap, "Map", "Margin.X")
		local marginY := getMultiMapValue(trackMap, "Map", "Margin.Y")
		local imgWidth := ((getMultiMapValue(trackMap, "Map", "Width") + (2 * marginX)) * scale * zoom)
		local imgHeight := ((getMultiMapValue(trackMap, "Map", "Height") + (2 * marginY)) * scale * zoom)
		local scrollbar := this.Window.Scrollbar
		local scrollX := scrollbar.GetScrollInfo(scrollbar.SB_HORZ).Pos
		local scrollY := scrollbar.GetScrollInfo(scrollbar.SB_VERT).Pos
		local x, y, w, h, imgScale, deltaX, deltaY
		local token, bitmap, graphics, brush, r, imgX, imgY, trackImage
		local brushCorner, brushStraight, brushCornerDeactivated, brushStraightDeactivated

		ControlGetPos(&x, &y, &w, &h, this.Control["trackDisplayArea"])

		x += 2
		y += 2
		w -= 4
		h -= 4

		imgScale := Min(w / imgWidth, h / imgHeight)

		if (this.TrackMapMode = "Position") {
			if (isSet(posX) && isSet(posY)) {
				token := Gdip_Startup()

				bitmap := Gdip_CreateBitmapFromFile(trackImage)

				graphics := Gdip_GraphicsFromImage(bitmap)

				Gdip_SetSmoothingMode(graphics, 4)

				brush := Gdip_BrushCreateSolid(0xff00ff00)

				r := Round((15 / (imgScale * 3)) / zoom)

				imgX := Round((marginX + offsetX + posX) * scale)
				imgY := Round((marginX + offsetY + posY) * scale)

				Gdip_FillEllipse(graphics, brush, imgX - r, imgY - r, r * 2, r * 2)

				Gdip_DeleteBrush(brush)

				trackImage := temporaryFileName("Track Images\TrackMap", "png")

				Gdip_SaveBitmapToFile(bitmap, trackImage)

				Gdip_DisposeImage(bitmap)

				Gdip_DeleteGraphics(graphics)

				Gdip_Shutdown(token)
			}
		}
		else {
			token := Gdip_Startup()

			bitmap := Gdip_CreateBitmapFromFile(trackImage)

			graphics := Gdip_GraphicsFromImage(bitmap)

			Gdip_SetSmoothingMode(graphics, 4)

			r := Round((15 / (imgScale * 3)) / zoom)

			if (isSet(posX) && isSet(posY)) {
				brush := Gdip_BrushCreateSolid(0xffB0B0B0)

				r := Round(15 / (imgScale * 3))

				imgX := Round((marginX + offsetX + posX) * scale)
				imgY := Round((marginX + offsetY + posY) * scale)

				Gdip_FillEllipse(graphics, brush, imgX - r, imgY - r, r * 2, r * 2)

				Gdip_DeleteBrush(brush)
			}

			brushStart := Gdip_BrushCreateSolid(0xff808080)
			brushCorner := Gdip_BrushCreateSolid(0xffFF0000)
			brushStraight := Gdip_BrushCreateSolid(0xff00FF00)
			brushCornerDeactivated := Gdip_BrushCreateSolid(0xffAA5050)
			brushStraightDeactivated := Gdip_BrushCreateSolid(0xff50AA50)

			imgX := Round((marginX + offsetX + getMultiMapValue(trackMap, "Points", "1.X")) * scale)
			imgY := Round((marginX + offsetY + getMultiMapValue(trackMap, "Points", "1.Y")) * scale)

			Gdip_FillEllipse(graphics, brushStart, imgX - r, imgY - r, r * 2, r * 2)

			for ignore, section in this.TrackSections {
				imgX := Round((marginX + offsetX + section.X) * scale)
				imgY := Round((marginX + offsetY + section.Y) * scale)

				if section.Active
					Gdip_FillEllipse(graphics, (section.Type = "Corner") ? brushCorner : brushStraight
											 , imgX - r, imgY - r, r * 2, r * 2)
				else
					Gdip_FillEllipse(graphics, (section.Type = "Corner") ? brushCornerDeactivated
																		 : brushStraightDeactivated
											 , imgX - r, imgY - r, r * 2, r * 2)
			}

			Gdip_DeleteBrush(brushStart)
			Gdip_DeleteBrush(brushCorner)
			Gdip_DeleteBrush(brushStraight)

			trackImage := temporaryFileName("Track Images\TrackMap", "png")

			Gdip_SaveBitmapToFile(bitmap, trackImage)

			Gdip_DisposeImage(bitmap)

			Gdip_DeleteGraphics(graphics)

			Gdip_Shutdown(token)
		}

		imgWidth *= imgScale
		imgHeight *= imgScale

		deltaX := ((w - imgWidth) / 2)
		deltaY := ((h - imgHeight) / 2)

		x := Round(x + deltaX)
		y := Round(y + deltaY)

		w := w * zoom
		h := h * zoom

		this.iTrackDisplayArea := [x + scrollX, y + scrollY, w, h]

		this.iTrackDisplay.Opt("-Redraw")

		ControlMove(x, y, w, h, this.iTrackDisplay)

		this.iTrackDisplay.Value := ("*w" . (imgWidth * zoom) . " *h" . (imgHeight * zoom) . A_Space . trackImage)

		this.iTrackDisplay.Opt("+Redraw")

		this.Window.Scrollbar.UpdateScrollBars(w, h + 40)

		WinRedraw(this.Window)
	}
}


;;;-------------------------------------------------------------------------;;;
;;;                    Private Function Declaration Section                 ;;;
;;;-------------------------------------------------------------------------;;;

editLayoutSettings(telemetryViewerOrCommand, arguments*) {
	local name, names, x, y, ignore, channel, selected, tempLayout, checked1, checked2, inputResult, select

	static layoutsGui

	static telemetryViewer := false
	static result := false

	static channelsListView := false

	static layouts := []
	static layout := false

	validateCluster(field, operation, value?) {
		if (operation = "Validate")
			return (isInteger(value) && (value >= 1) && (value <= 4))
	}

	checked(row) {
		local index := 0

		while (index := channelsListView.GetNext(index, "C"))
			if (index = row)
				return true

		return false
	}

	if (telemetryViewerOrCommand = kCancel)
		result := kCancel
	else if (telemetryViewerOrCommand = kOk) {
		if layout
			editLayoutSettings("LayoutSave")

		result := kOk
	}
	else if (telemetryViewerOrCommand = "ChannelUp") {
		selected := channelsListView.GetNext()

		if selected {
			channel := channelsListView.GetText(selected)

			checked1 := checked(selected)
			checked2 := checked(selected - 1)

			channelsListView.Modify(selected, checked2 ? "Check" : "-Check", channelsListView.GetText(selected - 1))
			channelsListView.Modify(selected - 1, (checked1 ? "Check " : "-Check ") . "Select Vis", channel)

			editLayoutSettings("UpdateState")
		}
	}
	else if (telemetryViewerOrCommand = "ChannelDown") {
		selected := channelsListView.GetNext()

		if selected {
			channel := channelsListView.GetText(selected)

			checked1 := checked(selected)
			checked2 := checked(selected + 1)

			channelsListView.Modify(selected, checked2 ? "Check" : "-Check", channelsListView.GetText(selected + 1))
			channelsListView.Modify(selected + 1, (checked1 ? "Check " : "-Check ") . "Select Vis", channel)

			editLayoutSettings("UpdateState")
		}
	}
	else if (telemetryViewerOrCommand = "ChannelSelect")
		editLayoutSettings("UpdateState")
	else if (telemetryViewerOrCommand = "ChannelCheck") {
		if (!arguments[3] && !channelsListView.GetNext(0, "C"))
			channelsListView.Modify(arguments[2], "Check")
	}
	else if (telemetryViewerOrCommand = "LayoutNew") {
		inputResult := withBlockedWindows(InputDlg, translate("Please enter the name of the new layout:"), translate("Telemetry Layouts"), "w300 h120")

		if (inputResult.Result = "Ok") {
			if layout
				editLayoutSettings("LayoutSave")

			name := inputResult.Value
			newName := name

			while layouts.Has(newName)
				newName := (name . translate(" (") . A_Index . translate(")"))

			layouts[newName] := {Name: newName, WidthZoom: 100, HeightZoom: 100
							   , Cluster: 1, Channels: [choose(kTelemetryChannels, (c) => c.HasProp("Size"))[1]]}

			editLayoutSettings("LayoutsLoad", layouts)
			editLayoutSettings("LayoutLoad", layouts[newName])
		}
	}
	else if (telemetryViewerOrCommand = "LayoutDelete") {
		if layout {
			layouts.Delete(layout.Name)

			layout := false

			editLayoutSettings("LayoutsLoad", layouts)
		}
	}
	else if (telemetryViewerOrCommand = "LayoutSave") {
		if layout {
			channels := []
			selected := 0

			while (selected := channelsListView.GetNext(selected, "C")) {
				name := channelsListView.GetText(selected)

				if (name = translate("---------------------------------------------"))
					channels.Push("|")
				else
					channels.Push(choose(kTelemetryChannels, (c) => translate(c.Name) = name)[1])
			}

			layouts[layout.Name] := {Name: layout.Name
								   , WidthZoom: layoutsGui["zoomWSlider"].Value
								   , HeightZoom: layoutsGui["zoomHSlider"].Value
								   , Cluster: layoutsGui["clusterEdit"].Text
								   , Channels: channels}
		}
	}
	else if (telemetryViewerOrCommand = "LayoutSelect")
		editLayoutSettings("LayoutLoad", layouts[layoutsGui["layoutDropDown"].Text])
	else if (telemetryViewerOrCommand = "LayoutLoad") {
		if layout
			editLayoutSettings("LayoutSave")

		layout := arguments[1]

		layoutsGui["layoutDropDown"].Choose(inList(getKeys(layouts), layout.Name))
		layoutsGui["clusterEdit"].Text := (layout.HasProp("Cluster") ? layout.Cluster : 1)

		channelsListView.Delete()

		if layout {
			names := []

			for ignore, channel in layout.Channels {
				if (channel = "|")
					channelsListView.Add("Check", translate("---------------------------------------------"))
				else {
					names.Push(channel.Name)

					channelsListView.Add("Check", translate(channel.Name))
				}
			}

			for ignore, channel in choose(kTelemetryChannels, (c) => c.HasProp("Size"))
				if (!inList(names, channel.Name) && (channel.Channels.Length > 0))
					channelsListView.Add("", translate(channel.Name))

			layoutsGui["zoomWSlider"].Value := layout.WidthZoom
			layoutsGui["zoomHSlider"].Value := layout.HeightZoom
		}

		channelsListView.ModifyCol()
		channelsListView.ModifyCol(1, "AutoHdr")

		editLayoutSettings("AdjustCluster")
		editLayoutSettings("UpdateState")
	}
	else if (telemetryViewerOrCommand = "LayoutsLoad") {
		layouts := arguments[1]

		names := []

		for name, ignore in layouts
			names.Push(name)

		layoutsGui["layoutDropDown"].Delete()
		layoutsGui["layoutDropDown"].Add(names)

		if (names.Length > 0)
			editLayoutSettings("LayoutLoad", layouts[names[1]])
		else
			editLayoutSettings("UpdateState")
	}
	else if (telemetryViewerOrCommand = "AdjustCluster") {
		select := ((arguments.Length > 0) && arguments[1])

		if (Trim(layoutsGui["clusterEdit"].Text) = "")
			layoutsGui["clusterEdit"].Text := 1

		currentGroups := 1

		loop channelsListView.GetCount()
			if (channelsListView.GetText(A_Index) = translate("---------------------------------------------"))
				currentGroups += 1

		if (layoutsGui["clusterEdit"].Text > currentGroups)
			loop Max(0, layoutsGui["clusterEdit"].Text - currentGroups) {
				channelsListView.Add("Check", translate("---------------------------------------------"))

				if select
					channelsListView.Modify(channelsListView.GetCount(), "+Select Vis")
			}

		if (layoutsGui["clusterEdit"].Text < currentGroups)
			loop Max(0, currentGroups - layoutsGui["clusterEdit"].Text)
				loop channelsListView.GetCount()
					if (channelsListView.GetText(channelsListView.GetCount() - A_Index + 1) = translate("---------------------------------------------")) {
						channelsListView.Delete(channelsListView.GetCount() - A_Index + 1)

						break
					}

		if select
			editLayoutSettings("UpdateState")
	}
	else if (telemetryViewerOrCommand = "UpdateState") {
		if ((layouts.Count <= 1) || !layout)
			layoutsGui["deleteButton"].Enabled := false
		else
			layoutsGui["deleteButton"].Enabled := true

		if layout {
			layoutsGui["clusterEdit"].Enabled := true

			if (Trim(layoutsGui["clusterEdit"].Text) = "") {
				layoutsGui["clusterEdit"].Text := 1

				editLayoutSettings("AdjustCluster")
			}
		}
		else {
			layoutsGui["clusterEdit"].Enabled := false

			layoutsGui["clusterEdit"].Text := ""
		}

		loop channelsListView.GetCount()
			if (channelsListView.GetText(A_Index) = translate("---------------------------------------------"))
				channelsListView.Modify(A_Index, "Check")

		selected := channelsListView.GetNext()

		if selected {
			if (selected = 1) {
				layoutsGui["upButton"].Enabled := false
				layoutsGui["downButton"].Enabled := true
			}
			else if (selected = channelsListView.GetCount()) {
				layoutsGui["upButton"].Enabled := true
				layoutsGui["downButton"].Enabled := false
			}
			else {
				layoutsGui["upButton"].Enabled := true
				layoutsGui["downButton"].Enabled := true
			}
		}
		else {
			layoutsGui["upButton"].Enabled := false
			layoutsGui["downButton"].Enabled := false
		}
	}
	else {
		telemetryViewer := telemetryViewerOrCommand
		result := false

		layouts := []
		layout := false

		layoutsGui := Window({Options: "0x400000"})

		layoutsGui.Opt("+Owner" . telemetryViewer.Window.Hwnd)

		layoutsGui.SetFont("s10 Bold", "Arial")

		layoutsGui.Add("Text", "w291 Center", translate("Modular Simulator Controller System")).OnEvent("Click", moveByMouse.Bind(layoutsGui, "Telemetry Browser.Layouts"))

		layoutsGui.SetFont("s9 Norm", "Arial")

		layoutsGui.Add("Documentation", "x76 YP+20 w164 Center", translate("Telemetry Layouts")
					 , "https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Database#telemetry-viewer")

		layoutsGui.SetFont("s8 Norm", "Arial")

		layoutsGui.Add("Text", "x8 yp+30 w300 0x10")

		layoutsGui.Add("Text", "x16 yp+10 w80", translate("Layout"))
		layoutsGui.Add("DropDownList", "x98 yp-4 w152 vlayoutDropDown").OnEvent("Change", editLayoutSettings.Bind("LayoutSelect"))

		layoutsGui.Add("Button", "x252 yp w23 h23 Center +0x200 vnewButton").OnEvent("Click", editLayoutSettings.Bind("LayoutNew"))
		setButtonIcon(layoutsGui["newButton"], kIconsDirectory . "Plus.ico", 1, "L4 T4 R4 B4")
		layoutsGui.Add("Button", "x277 yp w23 h23 Center +0x200 Disabled vdeleteButton").OnEvent("Click", editLayoutSettings.Bind("LayoutDelete"))
		setButtonIcon(layoutsGui["deleteButton"], kIconsDirectory . "Minus.ico", 1, "L4 T4 R4 B4")

		layoutsGui.Add("Text", "x16 yp+26 w80", translate("Groups"))
		layoutsGui.Add("Edit", "x98 yp-2 w40 Number Limit1 vclusterEdit", 1).OnValidate("LoseFocus", validateCluster)
		layoutsGui.Add("UpDown", "xp+32 yp-2 w18 h20 Range1-4", 1)

		layoutsGui["clusterEdit"].OnEvent("Change", (*) => editLayoutSettings("AdjustCluster", true))

		channelsListView := layoutsGui.Add("ListView", "x16 yp+30 w284 h300 AltSubmit -Multi -LV0x10 Checked NoSort NoSortHdr", collect(["Channel"], translate))
		channelsListView.OnEvent("Click", editLayoutSettings.Bind("ChannelSelect"))
		channelsListView.OnEvent("DoubleClick", editLayoutSettings.Bind("ChannelSelect"))
		channelsListView.OnEvent("ItemSelect", editLayoutSettings.Bind("ChannelSelect"))
		channelsListView.OnEvent("ItemCheck", editLayoutSettings.Bind("ChannelCheck"))

		layoutsGui.Add("Button", "x252 yp+302 w23 h23 Center +0x200 vupButton").OnEvent("Click", editLayoutSettings.Bind("ChannelUp"))
		setButtonIcon(layoutsGui["upButton"], kIconsDirectory . "Up Arrow.ico", 1, "L4 T4 R4 B4")
		layoutsGui.Add("Button", "x277 yp w23 h23 Center +0x200 Disabled vdownButton").OnEvent("Click", editLayoutSettings.Bind("ChannelDown"))
		setButtonIcon(layoutsGui["downButton"], kIconsDirectory . "Down Arrow.ico", 1, "L4 T4 R4 B4")

		layoutsGui.Add("Text", "x16 yp+5 w80 X:Move", translate("Zoom"))
		layoutsGui.Add("Slider", "Center Thick15 x104 yp-2 X:Move w59 0x10 Range100-400 ToolTip vzoomWSlider", 100)
		layoutsGui.Add("Slider", "Center Thick15 x" . (617 - 452) . " yp X:Move w59 0x10 Range100-400 ToolTip vzoomHSlider", 100)

		layoutsGui.Add("Text", "x8 yp+30 w300 0x10")

		layoutsGui.Add("Button", "x78 yp+10 w80 h23 Default", translate("Ok")).OnEvent("Click", editLayoutSettings.Bind(kOk))
		layoutsGui.Add("Button", "x166 yp w80 h23", translate("&Cancel")).OnEvent("Click", editLayoutSettings.Bind(kCancel))

		editLayoutSettings("LayoutsLoad", arguments[1].Clone())
		editLayoutSettings("LayoutLoad", arguments[1][%arguments[2]%])

		telemetryViewer.Window.Block()

		try {
			if getWindowPosition("Telemetry Browser.Layouts", &x, &y)
				layoutsGui.Show("x" . x . " y" . y)
			else
				layoutsGui.Show()

			loop
				Sleep(100)
			until result

			if (result = kOk) {
				result := layouts

				%arguments[2]% := layout.Name
			}
			else
				result := false

			layoutsGui.Destroy()
		}
		finally {
			telemetryViewer.Window.Unblock()
		}

		return result
	}
}

editTelemetrySettings(telemetryViewerOrCommand, arguments*) {
	local settingsGui, provider

	static result := false

	static displayDropDown
	static providerDropDown
	static endpointLabel
	static endpointEdit

	chooseProvider(*) {
		editTelemetrySettings("UpdateState")
	}

	if (telemetryViewerOrCommand == kOk)
		result := kOk
	else if (telemetryViewerOrCommand == kCancel)
		result := kCancel
	else if (telemetryViewerOrCommand == "UpdateState") {
		if (providerDropDown.Value = 1) {
			; endpointLabel.Visible := false
			; endpointEdit.Visible := false

			endpointEdit.Enabled := false
			endpointEdit.Text := translate("n/a")
		}
		else {
			; endpointLabel.Visible := true
			; endpointEdit.Visible := true

			endpointEdit.Enabled := true

			if ((Trim(endpointEdit.Text) = "") || (endpointEdit.Text = translate("n/a")))
				endpointEdit.Text := "http://localhost:5007/api"
		}
	}
	else {
		result := false

		settingsGui := Window({Options: "0x400000"}, translate("Telemetry"))

		settingsGui.SetFont("Norm", "Arial")

		settingsGui.SetFont("Italic", "Arial")

		settingsGui.Add("GroupBox", "x8 y16 w262 h9", translate("Plot"))
		settingsGui.Add("Text", "x100 yp+7 w170 0x10")

		settingsGui.SetFont("Norm", "Arial")

		settingsGui.Add("Text", "x16 yp+14 w100 h23 +0x200", translate("Display"))
		displayDropDown := settingsGui.Add("DropDownList", "x120 yp+1 w150 Choose1", collect(["Selection", "Fastest", "Last"], translate))

		displayDropDown.Choose(inList(["Selection", "Fastest", "Last"]
									, getSetting("Telemetry Viewer", "Mode", "Last")))

		settingsGui.SetFont("Italic", "Arial")

		settingsGui.Add("GroupBox", "x8 yp+26 w262 h9", translate("Provider"))
		settingsGui.Add("Text", "x100 yp+7 w170 0x10")

		settingsGui.SetFont("Norm", "Arial")

		providerDropDown := settingsGui.Add("DropDownList", "x16 yp+14 w100 Choose1", collect(["Internal", "Second Monitor"], translate))
		providerDropDown.OnEvent("Change", chooseProvider)

		endpointEdit := settingsGui.Add("Edit", "x120 yp+1 w150 h21")

		settingsGui.Add("Button", "x60 yp+35 w80 h23 Default", translate("Ok")).OnEvent("Click", editTelemetrySettings.Bind(kOk))
		settingsGui.Add("Button", "x146 yp w80 h23", translate("&Cancel")).OnEvent("Click", editTelemetrySettings.Bind(kCancel))

		provider := getSetting("Telemetry Viewer", "Provider", "Internal")

		if (provider != "Internal") {
			providerDropDown.Choose(2)

			endpointEdit.Text := string2Values("|", provider)[2]

			editTelemetrySettings("UpdateState")
		}

		if !arguments[1] {
			displayDropDown.Enabled := false
			providerDropDown.Enabled := false
			endPointEdit.Enabled := false
		}

		settingsGui.Opt("+Owner" . telemetryViewerOrCommand.Window.Hwnd)

		settingsGui.Show("AutoSize Center")

		editTelemetrySettings("UpdateState")

		while !result
			Sleep(100)

		try {
			if (result == kCancel)
				return false
			else if (result == kOk) {
				setSetting("Telemetry Viewer", "Mode", ["Selection", "Fastest", "Last"][displayDropDown.Value])

				if (providerDropDown.Value = 1)
					setSetting("Telemetry Viewer", "Provider", "Internal")
				else
					setSetting("Telemetry Viewer", "Provider", "Second Monitor|" . endpointEdit.Text)

				return true
			}
		}
		finally {
			settingsGui.Destroy()
		}
	}
}