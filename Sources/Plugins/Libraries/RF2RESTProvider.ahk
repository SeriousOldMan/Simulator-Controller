;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - RF2 REST Provider               ;;;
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
#Include "Sector397RESTProvider.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                          Public Classes Section                         ;;;
;;;-------------------------------------------------------------------------;;;

class RF2RESTProvider extends Sector397RESTProvider {
	static kHTTPTimeout := getMultiMapValue(readMultiMap(getFileName("Core Settings.ini"
																   , kUserConfigDirectory, kConfigDirectory))
										  , "Simulator.rFactor 2", "Timeout", 1000)

	class RF2RESTData extends Sector397RESTProvider.RestData {
		Simulator {
			Get {
				local simulator := super.Simulator

				if !simulator
					simulator := "rFactor 2"

				return simulator
			}
		}

		Timeout {
			Get {
				return RF2RESTProvider.kHTTPTimeout
			}
		}
	}

	class SessionData extends RF2RESTProvider.RF2RESTData {
		iStateData := false

		GETURL {
			Get {
				return "http://localhost:5397/rest/sessions/GetSessionsInfoForEvent"
			}
		}

		State[info := false] {
			Get {
				return this.getState(info)
			}
		}

		Duration[session] {
			Get {
				return this.getDuration(session)
			}
		}

		RainChance[session] {
			Get {
				return this.getRainChance(session)
			}
		}

		getState(info := false) {
			local data := this.iStateData

			if !data {
				data := this.read("http://localhost:6397/rest/sessions/GetGameState", false)

				this.iStateData := data
			}

			if data {
				if info
					return ((data.Has("status") ? (data["status"] . ", ") : "-, ")
						  . (data.Has("teamVehicleState") ? (data["teamVehicleState"] . ", ") : "-, ")
						  . (data.Has("MultiStintState") ? data["MultiStintState"] : "-"))
				else {
					if (data.Has("teamVehicleState") && (data["teamVehicleState"] = "OTHER TEAMMATE DRIVING"))
						return "Not Driving"
					else if data.Has("MultiStintState") {
						switch data["MultiStintState"], false {
							case "Disabled":
								return "Disabled"
							case "Driving", "END_OF_RACE_GRACE":
								return "Driving"
							default:
								return "Paused"
						}
					}
					else
						return "Inactive"
				}
			}
			else
				return "No Data"
		}

		getDuration(session) {
			local ignore, candidate

			if InStr(session, "Qualif")
				session := "QUALIFY"
			else
				session := StrUpper(session)

			if (this.Data && this.Data.Has("scheduledSessions"))
				try {
					for ignore, candidate in this.Data["scheduledSessions"]
						if InStr(candidate["name"], session)
							return (candidate["lengthTime"] * 60)
				}
				catch Any as exception {
					logError(exception)

					this.reload()
				}

			return false
		}

		getRainChance(session) {
			local ignore, candidate

			if InStr(session, "Qualif")
				session := "QUALIFY"
			else
				session := StrUpper(session)

			if (this.Data && this.Data.Has("scheduledSessions"))
				try {
					for ignore, candidate in this.Data["scheduledSessions"]
						if InStr(candidate["name"], session)
							return candidate["rainChance"]
				}
				catch Any as exception {
					logError(exception)

					this.reload()
				}

			return false
		}
	}

	class WeatherData extends RF2RESTProvider.RF2RESTData {
		GETURL {
			Get {
				return "http://localhost:5397/rest/sessions/weather"
			}
		}

		Humidity[session := "Now", time := false] {
			Get {
				return this.getHumidity(session, time)
			}
		}

		RainChance[session := "Now", time := false] {
			Get {
				return this.getRainChance(session, time)
			}
		}

		RainLevel[session := "Now", time := false] {
			Get {
				return this.getRainLevel(session, time)
			}
		}

		Weather[session := "Now", time := false] {
			Get {
				return this.getRainLevel(session, time)
			}
		}

		getWeather(index) {
			if (index >= 10)
				return "Thunderstorm"
			else if (index >= 9)
				return "HeavyRain"
			else if (index >= 8)
				return "MediumRain"
			else if (index >= 6)
				return "LightRain"
			else if (index >= 5)
				return "Drizzle"
			else
				return "Dry"
		}

		getHumidity(session, time) {
			local data, name

			if (session = "Now") {
				data := this.read("http://localhost:5397/rest/sessions/GetGameState", false)

				if (data && data.Has("closeestWeatherNode")) {
					try {
						return Round(data["closeestWeatherNode"]["Humidity"])
					}
					catch Any as exception {
						logError(exception)

						return false
					}
				}
				else
					return false
			}
			else if isNumber(time) {
				if InStr(session, "Qualif")
					session := "QUALIFY"
				else
					session := StrUpper(session)

				data := this.Data

				if (data && data.Has(session)) {
					data := data[session]
					time := Max(0, Min(100, (Round(time / 25) * 25)))

					switch time {
						case 0:
							name := "START"
						case 100:
							name := "FINISH"
						default:
							name := ("Node_" . time)
					}

					if data.Has(name) {
						try {
							return data[name]["WNV_HUMIDITY"]["currentValue"]
						}
						catch Any as exception {
							logError(exception)

							return false
						}
					}
					else
						return false
				}
				else
					return false
			}
			else
				throw ("Unsupported time " . time . " detected in WeatherData.getHumidity...")
		}

		getRainChance(session, time) {
			local data, name

			if (session = "Now") {
				data := this.read("http://localhost:5397/rest/sessions/GetGameState", false)

				if (data && data.Has("closeestWeatherNode")) {
					try {
						return this.getWeather(data["closeestWeatherNode"]["RainChance"])
					}
					catch Any as exception {
						logError(exception)

						return false
					}
				}
				else
					return false
			}
			else if isNumber(time) {
				if InStr(session, "Qualif")
					session := "QUALIFY"
				else
					session := StrUpper(session)

				data := this.Data

				if (data && data.Has(session)) {
					data := data[session]
					time := Max(0, Min(100, (Round(time / 25) * 25)))

					switch time {
						case 0:
							name := "START"
						case 100:
							name := "FINISH"
						default:
							name := ("Node_" . time)
					}

					if data.Has(name) {
						try {
							return this.getWeather(data[name]["WNV_RAIN_CHANCE"]["currentValue"])
						}
						catch Any as exception {
							logError(exception)

							return false
						}
					}
					else
						return false
				}
				else
					return false
			}
			else
				throw ("Unsupported time " . time . " detected in WeatherData.getRainLevel...")
		}

		getRainLevel(session, time) {
			local data, name

			if (session = "Now") {
				data := this.read("http://localhost:5397/rest/sessions/GetGameState", false)

				if (data && data.Has("closeestWeatherNode")) {
					try {
						return this.getWeather(data["closeestWeatherNode"]["Sky"])
					}
					catch Any as exception {
						logError(exception)

						return false
					}
				}
				else
					return false
			}
			else if isNumber(time) {
				if InStr(session, "Qualif")
					session := "QUALIFY"
				else
					session := StrUpper(session)

				data := this.Data

				if (data && data.Has(session)) {
					data := data[session]
					time := Max(0, Min(100, (Round(time / 25) * 25)))

					switch time {
						case 0:
							name := "START"
						case 100:
							name := "FINISH"
						default:
							name := ("Node_" . time)
					}

					if data.Has(name) {
						try {
							return this.getWeather(data[name]["WNV_SKY"]["currentValue"])
						}
						catch Any as exception {
							logError(exception)

							return false
						}
					}
					else
						return false
				}
				else
					return false
			}
			else
				throw ("Unsupported time " . time . " detected in WeatherData.getRainChance...")
		}
	}
}