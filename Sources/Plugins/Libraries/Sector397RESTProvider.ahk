;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - REST Provider for Sector397     ;;;
;;;                                         simulators                      ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2026) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\..\Framework\Extensions\Task.ahk"
#Include "..\..\Framework\Extensions\HTTP.ahk"
#Include "..\..\Framework\Extensions\JSON.ahk"
#Include "..\..\Database\Libraries\SessionDatabase.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                          Public Classes Section                         ;;;
;;;-------------------------------------------------------------------------;;;

class Sector397RESTProvider {
	static kLogRequests := getMultiMapValue(readMultiMap(getFileName("Core Settings.ini"
																   , kUserConfigDirectory, kConfigDirectory))
										  , "Debug", "LogSimulator", false)

	class RESTData {
		iSimulator := false
		iCar := false
		iTrack := false

		iData := false

		Timeout {
			Get {
				throw "Virtual property Sector397RESTProvider.RESTData.Timeout must be implemented in a subclass..."
			}
		}

		GETURL {
			Get {
				return "Virtual property Sector397RESTProvider.RESTData.GETURL must be implemented in a subclass..."
			}
		}

		POSTURL {
			Get {
				return "Virtual property Sector397RESTProvider.RESTData.POSTURL must be implemented in a subclass..."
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

		Data {
			Get {
				if (!this.iData || this.iData.Has("error"))
					this.read()

				return ((!this.iData || this.iData.Has("error")) ? false : this.iData)
			}
		}

		__New(simulator := false, car := false, track := false) {
			this.iSimulator := simulator
			this.iCar := car
			this.iTrack := track
		}

		read(url := this.GETURL, update := true, timeout := this.Timeout) {
			local data, tickCount

			static theApplication := Application(this.Simulator, kSimulatorConfiguration)

			if theApplication.isRunning() {
				try {
					tickCount := A_TickCount

					data := WinHttpRequest({Timeouts: [0, timeout, timeout, timeout]}).GET(url, "", false, {Encoding: "UTF-8", Content: "application/json"}).JSON

					if Sector397RestProvider.kLogRequests
						logMessage(kLogInfo, SessionDatabase.getSimulatorCode(this.Simulator) . " REST GET: " . url . " took " . (A_TickCount - tickCount) . " ms...")

					if !isObject(data)
						data := false

					if update
						this.iData := data
				}
				catch Any as exception {
					if Sector397RestProvider.kLogRequests
						logMessage(kLogWarn, SessionDatabase.getSimulatorCode(this.Simulator) . " REST GET: " . url . " failed...")

					logError(exception)

					if update
						this.iData := false

					data := false
				}
			}
			else
				data := false

			return data
		}

		write(url := this.POSTURL, data := this.Data, timeout := this.Timeout) {
			local tickCount

			static theApplication := Application(this.Simulator, kSimulatorConfiguration)

			if (data && theApplication.isRunning()) {
				data := JSON.print(data)

				try {
					tickCount := A_TickCount

					WinHttpRequest({Timeouts: [0, timeout, timeout, timeout]}).POST(url, data, false, {Object: true, Encoding: "UTF-8"})

					if Sector397RestProvider.kLogRequests
						logMessage(kLogInfo, SessionDatabase.getSimulatorCode(this.Simulator) . " REST POST: " . url . " took " . (A_TickCount - tickCount) . " ms...")
				}
				catch Any as exception {
					logError(exception, true)
				}
			}
		}

		reload() {
			this.iData := false
		}
	}
}