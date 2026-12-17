;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - Controller Configuration Plugin ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2026) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\Configuration\Libraries\ControllerEditor.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                          Public Classes Section                         ;;;
;;;-------------------------------------------------------------------------;;;

;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;
;;; ControllerConfigurator                                                  ;;;
;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;

class ControllerConfigurator extends ConfiguratorPanel {
	iControllerList := false
	iFunctionsList := false

	ControllerList {
		Get {
			return this.iControllerList
		}
	}

	FunctionsList {
		Get {
			return this.iFunctionsList
		}
	}

	__New(editor, configuration) {
		this.iEditor := editor

		this.iControllerList := ControllerList(this.Editor, configuration)
		this.iFunctionsList := FunctionsList(this.Editor, configuration)

		super.__New(configuration)

		ControllerConfigurator.Instance := this
	}

	createGui(editor, x, y, width, height) {
		local window := editor.Window

		toggleTriggerDetector(*) {
			protectionOn()

			try {
				ConfigurationEditor.Instance.toggleTriggerDetector(false, ["Button", "Key", "Multi"])
			}
			finally {
				protectionOff()
			}
		}

		this.ControllerList.createGui(editor, x, y, width, height)
		this.FunctionsList.createGui(editor, x, y, width, height)

		window.Add("Button", "x16 y530 w100 h23 Y:Move", translate("Trigger...")).OnEvent("Click", toggleTriggerDetector)
	}

	saveToConfiguration(configuration) {
		super.saveToConfiguration(configuration)

		this.ControllerList.saveToConfiguration(configuration)
		this.FunctionsList.saveToConfiguration(configuration)
	}
}

;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;
;;; ControllerList                                                          ;;;
;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;

class ControllerList extends ConfigurationItemList {
	__New(editor, configuration) {
		this.Editor := editor

		super.__New(configuration)

		ControllerList.Instance := this
	}

	createGui(editor, x, y, width, height) {
		local window := editor.Window
		local choices, chosen

		openControllerEditor(*) {
			this.openControllerEditor()
		}

		window.SetFont("Norm", "Arial")
		window.SetFont("Italic", "Arial")

		window.Add("GroupBox", "x16 y80 w457 h115 W:Grow", translate("Controller"))

		window.SetFont("Norm", "Arial")
		window.Add("ListBox", "x24 y99 w194 h96 W:Grow(0.4) VcontrollerListBox")

		window.Add("Edit", "x224 y99 w104 h21 X:Move(0.4) W:Grow(0.3) VcontrollerEdit")

		choices := this.computeLayoutChoices()
		chosen := (choices.Length > 0)

		window.Add("DropDownList", "x330 y99 w108 X:Move(0.7) W:Grow(0.3) Choose" . chosen . " VcontrollerLayoutDropDown", choices)
		window.Add("Button", "x440 y98 w23 h23 X:Move VopenControllerEditorButton", translate("...")).OnEvent("Click", openControllerEditor)

		/*
		window.Add("Button", "x385 y124 w38 h23 X:Move Disabled VcontrollerUpButton", translate("Up"))
		window.Add("Button", "x425 y124 w38 h23 X:Move Disabled VcontrollerDownButton", translate("Down"))

		window.Add("Button", "x265 y164 w46 h23 X:Move VcontrollerAddButton", translate("Add"))
		window.Add("Button", "x313 y164 w50 h23 X:Move Disabled VcontrollerDeleteButton", translate("Delete"))
		window.Add("Button", "x409 y164 w55 h23 X:Move Disabled VcontrollerUpdateButton", translate("Save"))
		*/

		window.Add("Button", "x416 y124 w23 h23 X:Move Disabled VcontrollerUpButton")
		setButtonIcon(window["controllerUpButton"], kIconsDirectory . "Up Arrow.ico", 1, "L4 T4 R4 B4")
		window.Add("Button", "x440 y124 w23 h23 X:Move Disabled VcontrollerDownButton")
		setButtonIcon(window["controllerDownButton"], kIconsDirectory . "Down Arrow.ico", 1, "L4 T4 R4 B4")

		window.Add("Button", "x386 y164 w23 h23 X:Move VcontrollerAddButton")
		setButtonIcon(window["controllerAddButton"], kIconsDirectory . "Plus.ico", 1, "L4 T4 R4 B4")
		window.Add("Button", "x410 y164 w23 h23 X:Move Disabled VcontrollerDeleteButton")
		setButtonIcon(window["controllerDeleteButton"], kIconsDirectory . "Minus.ico", 1, "L4 T4 R4 B4")
		window.Add("Button", "x440 y164 w23 h23 X:Move Disabled VcontrollerUpdateButton")
		setButtonIcon(window["controllerUpdateButton"], kIconsDirectory . "Save.ico", 1, "L4 T4 R4 B4")

		this.initializeList(editor, window["controllerListBox"], window["controllerAddButton"], window["controllerDeleteButton"], window["controllerUpdateButton"]
								  , window["controllerUpButton"], window["controllerDownButton"])
	}

	loadFromConfiguration(configuration) {
		local items := []
		local ignore, controller

		super.loadFromConfiguration(configuration)

		for ignore, controller in string2Values("|", getMultiMapValue(configuration, "Controller Layouts", "Button Boxes", ""))
			items.Push(string2Values(":", controller))

		for ignore, controller in string2Values("|", getMultiMapValue(configuration, "Controller Layouts", "Stream Decks", ""))
			items.Push(string2Values(":", controller))

		this.ItemList := items
	}

	saveToConfiguration(configuration) {
		local bbController := []
		local sdController := []
		local sdConfiguration := readMultiMap(getFileName("Stream Deck Configuration.ini", kUserConfigDirectory, kConfigDirectory))
		local ignore, item

		super.saveToConfiguration(configuration)

		for ignore, item in this.ItemList
			if getMultiMapValue(sdConfiguration, "Layouts", item[2] . ".Layout", false)
				sdController.Push(values2String(":", item*))
			else
				bbController.Push(values2String(":", item*))

		setMultiMapValue(configuration, "Controller Layouts", "Button Boxes", values2String("|", bbController*))
		setMultiMapValue(configuration, "Controller Layouts", "Stream Decks", values2String("|", sdController*))
	}

	loadList(items) {
		local controller := []
		local ignore, item

		for ignore, item in this.ItemList
			controller.Push(item[1])

		this.Control["controllerListBox"].Delete()
		this.Control["controllerListBox"].Add(controller)
	}

	loadEditor(item) {
		this.Control["controllerEdit"].Text := item[1]

		try {
			this.Control["controllerLayoutDropDown"].Choose(item[2])
		}
		catch Any as exception {
			this.Control["controllerLayoutDropDown"].Choose(0)
		}
	}

	clearEditor() {
		this.loadEditor(Array("", ""))
	}

	buildItemFromEditor(isNew := false) {
		if ((Trim(this.Control["controllerEdit"].Text) = "") || (this.Control["controllerLayoutDropDown"].Text = "") || !this.Control["controllerLayoutDropDown"].Value) {
			withBlockedWindows(MsgDlg, translate("Invalid values detected - please correct..."), translate("Error"), 262160)

			return false
		}
		else
			return Array(this.Control["controllerEdit"].Text, this.Control["controllerLayoutDropDown"].Text)
	}

	computeLayoutChoices(bbConfiguration := false, sdConfiguration := false) {
		local layouts := []
		local descriptor, definition

		if !bbConfiguration
			bbConfiguration := readMultiMap(getFileName("Button Box Configuration.ini", kUserConfigDirectory, kConfigDirectory))

		if !sdConfiguration
			sdConfiguration := readMultiMap(getFileName("Stream Deck Configuration.ini", kUserConfigDirectory, kConfigDirectory))


		for descriptor, definition in getMultiMapValues(bbConfiguration, "Layouts") {
			descriptor := ConfigurationItem.splitDescriptor(descriptor)

			if !inList(layouts, descriptor[1])
				layouts.Push(descriptor[1])
		}

		for descriptor, definition in getMultiMapValues(sdConfiguration, "Layouts") {
			descriptor := ConfigurationItem.splitDescriptor(descriptor)

			if !inList(layouts, descriptor[1])
				layouts.Push(descriptor[1])
		}

		return layouts
	}

	openControllerEditor() {
		local window := this.Window
		local choices, layout

		window.Block()

		try {
			layout := this.Control["controllerLayoutDropDown"].Text

			ControllerEditor(layout, this.Configuration).editController(window)

			choices := this.computeLayoutChoices()

			this.Control["controllerLayoutDropDown"].Delete()
			this.Control["controllerLayoutDropDown"].Add(choices)
			this.Control["controllerLayoutDropDown"].Choose(inList(choices, layout))
		}
		finally {
			window.Unblock()
		}
	}
}

;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;
;;; FunctionsList                                                           ;;;
;;;- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -;;;

class FunctionsList extends ConfigurationItemList {
	iFunctions := CaseInsenseMap()

	Functions[key?] {
		Get {
			return (isSet(key) ? this.iFunctions[key] : this.iFunctions)
		}

		Set {
			return (isSet(key) ? (this.iFunctions[key] := value) : (this.iFunctions := value))
		}
	}

	__New(editor, configuration) {
		this.Editor := editor

		super.__New(configuration)

		FunctionsList.Instance := this
	}

	createGui(editor, x, y, width, height) {
		local window := editor.Window

		updateFunctionEditorState(*) {
			protectionOn()

			try {
				this.updateState()
			}
			finally {
				protectionOff()
			}
		}

		openHotkeysDocumentation(*) {
			Run("https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#hotkeys")
		}

		openActionsDocumentation(*) {
			Run("https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions")
		}

		window.Add("ListView", "x16 y200 w457 h186 W:Grow H:Grow -Multi -LV0x10 AltSubmit NoSort NoSortHdr VfunctionsListView", collect(["Function", "Number", "Hotkey(s) & Action(s)"], translate))

		window.Add("Text", "x16 y396 w105 h23 Y:Move +0x200", translate("Function"))
		window.Add("DropDownList", "x124 y396 w91 Y:Move Choose1 VfunctionTypeDropDown", collect(["1-way Toggle", "2-way Toggle", "Button", "Rotary", "Custom"], translate)).OnEvent("Change", updateFunctionEditorState)
		window.Add("Edit", "x220 y396 w40 h21 Y:Move Number Limit3 VfunctionNumberEdit", 1)
		window["functionNumberEdit"].OnValidate("LoseFocus", (field, operation, value?) {
			if (operation = "Validate")
				return (isInteger(value) && (value >= 1) && (value <= 999))
		})
		window.Add("UpDown", "Range1-999 x260 y396 w17 h21 Y:Move", 1)

		window.SetFont("Norm", "Arial")
		window.SetFont("Italic", "Arial")

		window.Add("GroupBox", "x16 y428 w457 h95 Y:Move W:Grow", translate("Bindings"))

		window.SetFont("Norm", "Arial")

		window.Add("Text", "x124 y438 w160 h22 Y:Move X:Move(0.25) +0x200 +Center", translate("On or Increase"))
		window.Add("Text", "x303 y438 w160 h22 Y:Move X:Move(0.75) +0x200 +Center", translate("Off or Decrease"))

		window.SetFont("Underline", "Arial")

		window.Add("Text", "x24 y460 w97 h23 Y:Move +0x200 c" . window.Theme.LinkColor, translate("Hotkey(s)")).OnEvent("Click", openHotkeysDocumentation)

		window.SetFont("Norm", "Arial")

		window.Add("Edit", "x124 y460 w160 h21 Y:Move W:Grow(0.5) VfunctionOnHotkeysEdit")
		window.Add("Edit", "x303 y460 w160 h21 Y:Move X:Move(0.5) W:Grow(0.5) VfunctionOffHotkeysEdit")

		window.SetFont("Underline", "Arial")

		window.Add("Text", "x24 y488 w97 h27 Y:Move c" . window.Theme.LinkColor, translate("Action(s) (optional)")).OnEvent("Click", openActionsDocumentation)

		window.SetFont("Norm", "Arial")

		window.Add("Edit", "x124 y484 w136 h21 Y:Move W:Grow(0.5) VfunctionOnActionEdit")
		window.Add("Button", "x261 yp-1 w23 h23 X:Move(0.5) Y:Move Center +0x200 vonActionEditButton")
		window["onActionEditButton"].OnEvent("Click", (*) {
			local editMenu := Menu()

			editMenu.Add(translate("New..."), (*) {
				local newAction := newScript(editor)

				if (newAction != false)
					window["functionOnActionEdit"].Value := newAction
			})

			editMenu.Add()

			editMenu.Add(translate("Edit..."), (*) {
				local newAction := isScript(window["functionOnActionEdit"].Value) ? editScript(editor, window["functionOnActionEdit"].Value)
																				  : editAction(editor, window["functionOnActionEdit"].Value)

				if (newAction != false)
					window["functionOnActionEdit"].Value := newAction
			})

			editMenu.Add()

			editMenu.Add(translate("Cancel"), (*) => true)

			editMenu.Show( , , true)
		})
		setButtonIcon(window["onActionEditButton"], kIconsDirectory . "Pencil.ico", 1, "L4 T4 R4 B4")

		window.Add("Edit", "x303 y484 w136 h21 Y:Move X:Move(0.5) W:Grow(0.5) VfunctionOffActionEdit")
		window.Add("Button", "x440 yp-1 w23 h23 X:Move Y:Move Center +0x200 voffActionEditButton")
		window["offActionEditButton"].OnEvent("Click", (*) {
			local editMenu := Menu()

			editMenu.Add(translate("New..."), (*) {
				local newAction := newScript(editor)

				if (newAction != false)
					window["functionOffActionEdit"].Value := newAction
			})

			editMenu.Add()

			editMenu.Add(translate("Edit..."), (*) {
				local newAction := isScript(window["functionOffActionEdit"].Value) ? editScript(editor, window["functionOffActionEdit"].Value)
																				   : editAction(editor, window["functionOffActionEdit"].Value)

				if (newAction != false)
					window["functionOffActionEdit"].Value := newAction
			})

			editMenu.Add()

			editMenu.Add(translate("Cancel"), (*) => true)

			editMenu.Show( , , true)
		})
		setButtonIcon(window["offActionEditButton"], kIconsDirectory . "Pencil.ico", 1, "L4 T4 R4 B4")

		/*
		window.Add("Button", "x264 y530 w46 h23 Y:Move X:Move VfunctionAddButton", translate("Add"))
		window.Add("Button", "x312 y530 w50 h23 Y:Move X:Move Disabled VfunctionDeleteButton", translate("Delete"))
		window.Add("Button", "x418 y530 w55 h23 Y:Move X:Move Disabled VfunctionUpdateButton", translate("&Save"))
		*/

		window.Add("Button", "x396 y530 w23 h23 X:Move Y:Move VfunctionAddButton")
		setButtonIcon(window["functionAddButton"], kIconsDirectory . "Plus.ico", 1, "L4 T4 R4 B4")
		window.Add("Button", "x420 y530 w23 h23 X:Move Y:Move Disabled VfunctionDeleteButton")
		setButtonIcon(window["functionDeleteButton"], kIconsDirectory . "Minus.ico", 1, "L4 T4 R4 B4")
		window.Add("Button", "x450 y530 w23 h23 X:Move Y:Move Disabled VfunctionUpdateButton")
		setButtonIcon(window["functionUpdateButton"], kIconsDirectory . "Save.ico", 1, "L4 T4 R4 B4")

		this.initializeList(editor, window["functionsListView"], window["functionAddButton"], window["functionDeleteButton"], window["functionUpdateButton"])
	}

	loadFromConfiguration(configuration) {
		local descriptor, ignore, func

		super.loadFromConfiguration(configuration)

		for descriptor, ignore in getMultiMapValues(configuration, "Controller Functions") {
			descriptor := ConfigurationItem.splitDescriptor(descriptor)
			descriptor := ConfigurationItem.descriptor(descriptor[1], descriptor[2])

			if !this.Functions.Has(descriptor) {
				func := Function.createFunction(descriptor, configuration)

				this.Functions[descriptor] := func

				this.ItemList.Push(func)
			}
		}
	}

	saveToConfiguration(configuration) {
		local ignore, theFunction

		super.saveToConfiguration(configuration)

		for ignore, theFunction in this.ItemList
			theFunction.saveToConfiguration(configuration)
	}

	updateState() {
		local functionType

		super.updateState()

		functionType := this.Control["functionTypeDropDown"].Value

		if (functionType = 5) {
			this.Control["functionOnActionEdit"].Enabled := true
			this.Control["onActionEditButton"].Enabled := true
			this.Control["functionOffHotkeysEdit"].Enabled := false
			this.Control["functionOffHotkeysEdit"].Text := ""
			this.Control["functionOffActionEdit"].Enabled := false
			this.Control["functionOffActionEdit"].Text := ""
			this.Control["offActionEditButton"].Enabled := false
		}
		else if ((functionType == 2) || (functionType == 4)) {
			this.Control["functionOffHotkeysEdit"].Enabled := true
			this.Control["functionOffActionEdit"].Enabled := true
			this.Control["offActionEditButton"].Enabled := true
		}
		else {
			this.Control["functionOffHotkeysEdit"].Enabled := false
			this.Control["functionOffActionEdit"].Enabled := false
			this.Control["functionOffHotkeysEdit"].Text := ""
			this.Control["functionOffActionEdit"].Text := ""
			this.Control["offActionEditButton"].Enabled := false
		}
	}

	computeFunctionType(functionType) {
		return kControlTypes[functionType]
	}

	computeHotkeysAndActionText(hotkeys, action) {
		if (hotKeys && (hotkeys != ""))
			return (hotkeys . ((action == "") ? "" : (" -> " . action)))
		else if (action != "")
			return action
		else
			return ""
	}

	loadList(items) {
		local qualifier, theFunction, hotkeysAndActions, index, trigger, nextHKA, hotkeys, action, round

		static first := true

		this.ItemList := Array()

		this.Control["functionsListView"].Delete()

		round := 0

		loop {
			if (++round > 2)
				break

			for qualifier, theFunction in this.Functions
				if (((round == 1) && (theFunction.Type != kCustomType)) || ((round == 2) && (theFunction.Type == kCustomType))) {
					hotkeysAndActions := ""

					for index, trigger in theFunction.Trigger {
						hotkeys := theFunction.Hotkeys[trigger, true]
						action := theFunction.Actions[trigger, true]

						nextHKA := this.computeHotkeysAndActionText(hotkeys, action)

						if ((index > 1) && (hotkeysAndActions != "") && (nextHKA != ""))
							hotkeysAndActions := hotkeysAndActions . ", "

						hotkeysAndActions := hotkeysAndActions . nextHKA
					}

					this.Control["functionsListView"].Add("", translate(this.computeFunctionType(theFunction.Type)), theFunction.Number, hotkeysAndActions)

					this.ItemList.Push(theFunction)
				}
		}

		if first {
			this.Control["functionsListView"].ModifyCol()
			this.Control["functionsListView"].ModifyCol(2, "Center AutoHdr")

			first := false
		}
	}

	loadEditor(item) {
		local onKey := false
		local offKey := false
		local chosen

		switch item.Type, false {
			case k1WayToggleType:
				chosen := 1
				onKey := "On"
			case k2WayToggleType:
				chosen := 2
				onKey := "On"
				offKey := "Off"
			case kButtonType:
				chosen := 3
				onKey := "Push"
			case kDialType:
				chosen := 4
				onKey := "Increase"
				offKey := "Decrease"
			case kCustomType:
				chosen := 5
				onKey := "Call"
			default:
				throw "Unknown function type (" . item.Type . ") detected in FunctionsList.loadEditor..."
		}

		this.Control["functionTypeDropDown"].Choose(chosen)
		this.Control["functionNumberEdit"].Text := item.Number
		this.Control["functionOnHotkeysEdit"].Text := item.Hotkeys[onKey, true]
		this.Control["functionOnActionEdit"].Text := item.Actions[onKey, true]
		this.Control["functionOffHotkeysEdit"].Text := (offKey ? item.Hotkeys[offKey, true] : "")
		this.Control["functionOffActionEdit"].Text := (offKey ? item.Actions[offKey, true] : "")
	}

	clearEditor() {
		this.Control["functionTypeDropDown"].Choose(0)
		this.Control["functionNumberEdit"].Text := 0
		this.Control["functionOnHotkeysEdit"].Text := ""
		this.Control["functionOnActionEdit"].Text := ""
		this.Control["functionOffHotkeysEdit"].Text := ""
		this.Control["functionOffActionEdit"].Text := ""
	}

	buildItemFromEditor(isNew := false) {
		local functionType

		try {
			functionType := [false, k1WayToggleType, k2WayToggleType, kButtonType, kDialType, kCustomType][this.Control["functionTypeDropDown"].Value + 1]

			if (functionType && (this.Control["functionNumberEdit"].Text >= 0)) {
				if ((functionType != k2WayToggleType) && (functionType != kDialType)) {
					this.Control["functionOffHotkeysEdit"].Text := ""
					this.Control["functionOffActionEdit"].Text := ""
				}

				return Function.createFunction(ConfigurationItem.descriptor(functionType, this.Control["functionNumberEdit"].Text), false
											 , this.Control["functionOnHotkeysEdit"].Text, this.Control["functionOnActionEdit"].Text
											 , this.Control["functionOffHotkeysEdit"].Text, this.Control["functionOffActionEdit"].Text)
			}
			else
				throw "Invalid values detected..."
		}
		catch Any as exception {
			if (exception != "Invalid values detected...")
				logError(exception, true)

			withBlockedWindows(MsgDlg, translate("Invalid values detected - please correct..."), translate("Error"), 262160)

			return false
		}
	}

	addItem() {
		local function := this.buildItemFromEditor(true)

		if function
			if this.Functions.Has(function.Descriptor)
				withBlockedWindows(MsgDlg, translate("This function already exists - please use different values..."), translate("Error"), 262160)
			else {
				this.Functions[function.Descriptor] := function

				super.addItem()

				this.selectItem(inList(this.ItemList, function))
			}
	}

	deleteItem() {
		this.Functions.Delete(this.ItemList[this.CurrentItem].Descriptor)

		super.deleteItem()
	}

	updateItem() {
		local function := this.buildItemFromEditor()

		if function
			if (function.Descriptor != this.ItemList[this.CurrentItem].Descriptor) {
				withBlockedWindows(MsgDlg, translate("The type and number of an existing function may not be changed..."), translate("Error"), 262160)

				return false
			}
			else {
				this.Functions[function.Descriptor] := function

				return super.updateItem()
			}
	}
}


;;;-------------------------------------------------------------------------;;;
;;;                   Private Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

isScript(action) {
	return ((InStr(action, "execute(") == 1) && (InStr(action, ".lua") || InStr(action, ".script"))
											 && !InStr(action, ";") && !InStr(action, "|"))
}

newScript(editor) {
	local translateNewCancelButtons := translateMsgDlgButtons.Bind(["New", "Cancel"])
	local fileName, newFileName, script

	editor.Window.Opt("+OwnDialogs")

	OnMessage(0x44, translateNewCancelButtons)
	fileName := withBlockedWindows(FileSelect, "S8", kUserHomeDirectory . "Scripts\New.script", translate("New script..."), translate("Script") . " (*.script)")
	OnMessage(0x44, translateNewCancelButtons, 0)

	if (fileName && (fileName != "")) {
		fileName := StrReplace(fileName, ".script", "")

		newFileName := (fileName . ".script")

		while FileExist(newFileName)
			newFileName := (fileName . " (" . (A_Index + 1) . ")" . ".script")

		script := editActionScript(editor)

		if script {
			FileAppend(script, newFileName)

			return ("execute(`"" . newFileName . "`")")
		}
		else
			return false
	}
	else
		return false
}

editScript(editor, action) {
	local command, script

	parseCommand(command) {
		local parts := []
		local delimiter := false
		local next := 1
		local part := ""

		command := Trim(command)

		while (next <= StrLen(command)) {
			char := SubStr(command, next, 1)

			if (delimiter && (char = delimiter)) {
				parts.Push(part)
				part := ""

				command := LTrim(SubStr(command, ++next))

				delimiter := false
				next := 1
			}
			else if (!delimiter && (StrLen(part) = 0) && ((char = "`"") || (char = "'"))) {
				delimiter := char
				next += 1
			}
			else if (!delimiter && ((char = A_Space) || (char = "`t"))) {
				parts.Push(part)
				part := ""

				command := LTrim(SubStr(command, next))

				next := 1
			}
			else {
				part .= char
				next += 1
			}
		}

		if (StrLen(part) > 0)
			parts.Push(part)

		return parts
	}

	command := StrReplace(Trim(action), "execute(", "")
	command := SubStr(command, 1, StrLen(command) - 1)
	command := parseCommand(command)[1]

	script := editActionScript(editor, FileRead(command))

	if script {
		deleteFile(command)

		FileAppend(script, command)

		return action
	}
	else
		return false
}

editActionScript(editorOrCommand, originalScript := "", *) {
	local valid, errorMessage, messages, fileName, new

	static editor, scriptGui, scriptEditor, result

	if (editorOrCommand == kOk)
		result := kOk
	else if (editorOrCommand == kCancel)
		result := kCancel
	else {
		editor := editorOrCommand
		result := false

		if (Trim(originalScript) = "") {
			originalScript := "-- Insert your script here...`n--`n"
			originalScript .= ("-- For an overview of the available modules see here:`n--`n-- https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules`n`n")

			new := true
		}
		else
			new := false

		scriptGui := Window({Descriptor: "Simulator Configuration.Script", Resizeable: true, Options: "0x400000"}
						  , translate("Script"))

		scriptEditor := scriptGui.Add("CodeEditor", "x8 w462 h200 DefaultOpt SystemTheme Border Disabled W:Grow H:Grow")

		scriptEditor.CaseSense := true

		scriptEditor.SetKeywords("_VERSION assert collectgarbage dofile error gcinfo loadfile loadstring print rawget rawset require tonumber tostring type unpack"
							   , "_ALERT _ERRORMESSAGE _INPUT _PROMPT _OUTPUT _STDERR _STDIN _STDOUT call dostring foreach foreachi getn globals newtype sort tinsert tremove"
							   , "and break do else elseif end false for function if in local nil not or repeat return then true until while"
							   , "abs acos asin atan atan2 ceil cos deg exp floor format frexp gsub ldexp log log10 max min mod rad random randomseed sin sqrt strbyte strchar strfind strlen strlower strrep strsub strupper tan"
							   , "openfile closefile readfrom writeto appendto remove rename flush seek tmpfile tmpname read write clock date difftime execute exit getenv setlocale time"
							   , "_G getfenv getmetatable ipairs loadlib next pairs pcall rawequal setfenv setmetatable xpcall string table math coroutine io os debug load module select"
							   , "string.byte string.char string.dump string.find string.len string.lower string.rep string.sub string.upper string.format string.gfind string.gsub table.concat table.foreach table.foreachi table.getn table.sort table.insert table.remove table.setn math.abs math.acos math.asin math.atan math.atan2 math.ceil math.cos math.deg math.exp math.floor math.frexp math.ldexp math.log math.log10 math.max math.min math.mod math.pi math.pow math.rad math.random math.randomseed math.sin math.sqrt math.tan string.gmatch string.match string.reverse table.maxn math.cosh math.fmod math.modf math.sinh math.tanh math.huge")

		scriptEditor.Brace.Chars := "()[]{}"
		scriptEditor.SyntaxEscapeChar := ""
		scriptEditor.SyntaxCommentLine := "--"

		scriptEditor.Tab.Width := 4

		scriptEditor.Loading := true

		try {
			scriptEditor.Content[true] := originalScript
			scriptEditor.Editable := true
			scriptEditor.Enabled := true
		}
		finally {
			scriptEditor.Loading := false
		}

		scriptGui.Add("Button", "x160 yp+210 w80 h23 Default Y:Move X:Move(0.5)", translate("Ok")).OnEvent("Click", editActionScript.Bind(kOk))
		scriptGui.Add("Button", "x246 yp w80 h23 Y:Move X:Move(0.5)", translate("&Cancel")).OnEvent("Click", editActionScript.Bind(kCancel))

		scriptGui.Opt("+Owner" . editorOrCommand.Window.Hwnd)

		scriptGui.Show("AutoSize Center")

		if getWindowPosition("Simulator Configuration.Script", &x, &y)
			scriptGui.Show("x" . x . " y" . y)
		else
			scriptGui.Show("AutoSize Center")

		if getWindowSize("Simulator Configuration.Script", &w, &h)
			scriptGui.Resize("Initialize", w, h)

		SendInput(new ? "{Right}" : "{Left}")

		editorOrCommand.Window.Block()

		try {
			loop {
				while !result
					Sleep(100)

				try {
					if (result == kCancel)
						return false
					else if (result == kOk) {
						fileName := temporaryFilename("Script", "script")
						valid := true

						try {
							FileAppend(scriptEditor.Content[true], fileName)

							if !scriptCheck(fileName, &messages){
								errorMessage .= ("`n" . values2String("`n", collect(messages, (m) => (translate("Error: ") . m))*))

								valid := false
							}
						}
						catch Any as exception {
							errorMessage .= ("`n" . translate("Error: ") . (isObject(exception) ? exception.Message : exception))

							valid := false
						}
						finally {
							deleteFile(fileName)
						}

						if valid
							return scriptEditor.Content[true]
						else {
							if (StrLen(errorMessage) > 0)
								errorMessage := ("`n" . errorMessage)

							withBlockedWindows(MsgDlg, translate("Invalid values detected - please correct...") . errorMessage, translate("Error"), 262160)

							result := false

							continue
						}
					}
				}
			}
		}
		finally {
			scriptEditor.Destroy()

			scriptGui.Destroy()

			editorOrCommand.Window.Unblock()
			editorOrCommand.Window.Show("NoActivate")
		}
	}
}

editAction(editorOrCommand, arguments*) {
	global kOk, kCancel

	local x, y, w, h, actions

	static actionGui, result, actionEdit

	if (editorOrCommand == kOk)
		result := kOk
	else if (editorOrCommand == kCancel)
		result := kCancel
	else {
		result := false

		actionGui := Window({Descriptor: "Controller Editor.Action", Resizeable: true, Options: "0x400000"}, translate("Action"))

		actionGui.SetFont("Norm", "Arial")

		choices := []

		actions := (InStr(arguments[1], "|") ? string2Values("|", arguments[1])
											 : string2Values(";", arguments[1]))

		actionGui.Add("Edit", "x16 y16 w484 h200 Multi vactionEdit W:Grow H:Grow", values2String("`n", actions*))

		actionGui.Add("Button", "x175 yp+210 w80 h23 Default Y:Move X:Move(0.5)", translate("Ok")).OnEvent("Click", editAction.Bind(kOk))
		actionGui.Add("Button", "x261 yp w80 h23 Y:Move X:Move(0.5)", translate("&Cancel")).OnEvent("Click", editAction.Bind(kCancel))

		actionGui.Opt("+Owner" . editorOrCommand.Window.Hwnd)

		actionGui.Show("AutoSize Center")

		if getWindowPosition("Controller Editor.Action", &x, &y)
			actionGui.Show("x" . x . " y" . y)
		else
			actionGui.Show("AutoSize Center")

		if getWindowSize("Controller Editor.Action", &w, &h)
			actionGui.Resize("Initialize", w, h)

		editorOrCommand.Window.Block()

		try {
			loop
				Sleep(200)
			until result
		}
		finally {
			editorOrCommand.Window.Unblock()
			editorOrCommand.Window.Show("NoActivate")
		}

		try {
			if (result == kCancel)
				return false
			else if (result == kOk)
				if InStr(actionGui["actionEdit"].Value, "|")
					return StrReplace(actionGui["actionEdit"].Value, "`n", "; ")
				else
					return StrReplace(actionGui["actionEdit"].Value, "`n", " | ")
		}
		finally {
			actionGui.Destroy()
		}
	}
}

initializeControllerConfigurator() {
	local editor

	if kConfigurationEditor {
		editor := ConfigurationEditor.Instance

		editor.registerConfigurator(translate("Controller"), ControllerConfigurator(editor, editor.Configuration)
								  , "https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-controller")
	}
}


;;;-------------------------------------------------------------------------;;;
;;;                         Initialization Section                          ;;;
;;;-------------------------------------------------------------------------;;;

initializeControllerConfigurator()