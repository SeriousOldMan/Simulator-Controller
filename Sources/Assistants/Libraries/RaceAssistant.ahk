;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - AI Race Assistant               ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2027) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                        Global Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\..\Framework\Framework.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\..\Framework\Extensions\JSON.ahk"
#Include "..\..\Framework\Extensions\Task.ahk"
#Include "..\..\Framework\Extensions\RuleEngine.ahk"
#Include "..\..\Framework\Extensions\ScriptEngine.ahk"
#Include "..\..\Framework\Extensions\LLMConnector.ahk"
#Include "..\..\Framework\Extensions\LLMBooster.ahk"
#Include "..\..\Framework\Extensions\LLMAgent.ahk"
#Include "..\..\Plugins\Libraries\SimulatorProvider.ahk"
#Include "..\..\Database\Libraries\SessionDatabase.ahk"
#Include "..\..\Database\Libraries\SettingsDatabase.ahk"
#Include "..\..\Database\Libraries\TyresDatabase.ahk"
#Include "VoiceManager.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                         Public Constant Section                         ;;;
;;;-------------------------------------------------------------------------;;;

global kSessionFinished := 0
global kSessionPaused := -1
global kSessionOther := 1
global kSessionPractice := 2
global kSessionQualification := 3
global kSessionRace := 4
global kSessionTimeTrial := 5

global kDebugKnowledgeBase := 1
global kDebugRules := 2

global kAsk := "Ask"
global kAlways := "Always"
global kNever := "Never"

global kUnknown := false


;;;-------------------------------------------------------------------------;;;
;;;                          Public Classes Section                         ;;;
;;;-------------------------------------------------------------------------;;;

class AssistantEvent extends AgentEvent {
	iAssistant := false

	iBuiltin := false

	iName := false
	iEvent := false

	iEnabled := true

	iGoal := false
	iParameters := []

	iOptions := []

	class Parameter extends LLMTool.Function.Parameter {
	}

	Assistant {
		Get {
			return this.iAssistant
		}
	}

	Builtin {
		Get {
			return this.iBuiltin
		}
	}

	Name {
		Get {
			return this.iName
		}
	}

	Event {
		Get {
			return this.iEvent
		}
	}

	Enabled {
		Get {
			return this.iEnabled
		}
	}

	Goal {
		Get {
			return this.iGoal
		}
	}

	Phrase {
		Get {
			return "Take a look at the current data and decide what to do."
		}
	}

	Parameters {
		Get {
			return this.iParameters
		}
	}

	Options {
		Get {
			return this.iOptions
		}
	}

	Asynchronous {
		Get {
			return false
		}
	}

	__New(assistant, builtin, name, enabled, event, parameters, goal := false, options := false) {
		this.iAssistant := assistant

		this.iBuiltin := builtin
		this.iName := name
		this.iEnabled := enabled
		this.iEvent := event
		this.iGoal := goal

		this.iParameters := parameters

		this.iOptions := options
	}

	createTools(categories := ["Custom", "Builtin"]) {
		return []
	}

	createArguments(event, arguments) {
		return arguments
	}

	createTrigger(event, phrase, arguments) {
		local variables := CaseInsensitiveMap("event", event)
		local index, parameter

		for index, parameter in this.Parameters
			variables[parameter.Name] := (arguments.Has(index) ? arguments[index] : "")

		return substituteVariables(phrase, variables)
	}

	createGoal(goal, arguments) {
		return goal
	}

	createVariables(event, arguments) {
		local assistant := this.Assistant
		local data := assistant.getKnowledge("Agent", this.Options)

		return {assistant: assistant.AssistantType, name: assistant.VoiceManager.Name
			  , knowledge: StrReplace((data.Count > 0) ? JSON.print(data, isDebug() ? "  " : "") : "{}", "%", "\%")}
	}

	handledEvent(event) {
		return ((this.Event = event) || (this = event))
	}

	handleEvent(event, arguments*) {
		local booster := this.Assistant.AgentBooster

		triggerEvent() {
			static reasoningStartSound := getFileName("Reasoning Begin.wav", kUserHomeDirectory . "Sounds\", kResourcesDirectory . "Sounds\")

			playSound("RASoundPlayer", reasoningStartSound, getAudioSettings("Reasoning"))

			return booster.trigger(this, this.createTrigger(this.Event, this.Phrase, arguments)
								 , this.createGoal(this.Goal, arguments)
								 , Map("Variables", this.createVariables(event, arguments)))
		}

		printArguments(arguments) {
			arguments := arguments.Clone()

			loop arguments.Length
				if !arguments.Has(A_Index)
					arguments[A_Index] := ""

			return values2String(", ", arguments*)
		}

		if (booster && this.handledEvent(event)) {
			arguments := this.createArguments(event, arguments)

			if isDebug()
				showMessage("LLM -> " . this.Event . "[" .  printArguments(arguments) . "]")

			if this.Asynchronous {
				Task.startTask(triggerEvent, 0, (Task.CurrentTask ? Task.CurrentTask.Priority : kNormalPriority))

				return true
			}
			else
				return triggerEvent()
		}
		else
			return false
	}
}

class RuleEvent extends AssistantEvent {
	iPhrase := false

	Phrase {
		Get {
			return this.iPhrase
		}
	}

	__New(assistant, builtin, name, enabled, event, phrase, parameters, goal := false, options := false) {
		this.iPhrase := phrase

		super.__New(assistant, builtin, name, enabled, event, parameters, goal, options)
	}
}

class RaceAssistant extends ConfigurationItem {
	iDebug := kDebugOff
	iOptions := CaseInsensitiveMap()

	iAssistantType := ""
	iSettings := newMultiMap()
	iVoiceManager := false

	iConversationBooster := false
	iAgentBooster := false

	iAnnouncements := CaseInsensitiveMap()

	iAutonomy := "Custom"

	iRemoteHandler := false

	iSessionTime := false

	iSimulator := ""
	iCar := ""
	iTrack := ""

	iSession := kSessionFinished
	iTeamSession := false

	iDriverForname := "John"
	iDriverFullName := "John Doe (JD)"

	iLearningLaps := 1

	iPrepared := false
	iGreeted := false

	iKnowledgeBase := false

	iData := newMultiMap()

	iTrackType := 0
	iTrackLength := 0

	iSessionDuration := 0
	iOverallTime := 0
	iBestLapTime := 0

	iBaseLap := false
	iLastLap := false
	iLastFuelAmount := 0
	iInitialFuelAmount := 0
	iAvgFuelConsumption := 0

	iLastEnergyAmount := 0
	iInitialEnergyAmount := 0
	iAvgEnergyConsumption := 0

	iWeather := false

	iEnoughData := false

	iTyresDatabase := false

	iSettingsDatabase := false
	iSaveSettings := kNever

	iEvents := []

	iProvider := false

	iCollectSessionKnowledge := false

	iReplies := CaseInsensitiveMap()

	class RulesBooster extends AgentBooster {
		trigger(event, trigger, goal := false, options := false) {
			return false
		}
	}

	class VariablesMap extends CaseInsensitiveDefaultMap {
		has(*) {
			return true
		}
	}

	class RaceAssistantRemoteHandler {
		iEvent := false
		iRemotePID := false

		Event {
			Get {
				return this.iEvent
			}
		}

		RemotePID {
			Get {
				return this.iRemotePID
			}
		}

		__New(event, remotePID) {
			this.iEvent := event
			this.iRemotePID := remotePID
		}

		callRemote(function, arguments*) {
			messageSend(kProcMessage, this.Event, function . ":" . values2String(";", arguments*), this.RemotePID)
		}

		shutdown(arguments*) {
			this.callRemote("shutdown", arguments*)
		}

		savePitstopState(arguments*) {
			this.callRemote("savePitstopState", arguments*)
		}

		saveSessionState(arguments*) {
			this.callRemote("callSaveSessionState", arguments*)
		}

		saveLapState(arguments*) {
			this.callRemote("callSaveLapState", arguments*)
		}

		saveSessionInfo(arguments*) {
			this.callRemote("saveSessionInfo", arguments*)
		}

		customAction(arguments*) {
			arguments := arguments.Clone()

			loop arguments.Length
				if !arguments.Has(A_Index)
					arguments[A_Index] := kUndefined

			this.callRemote("customAction", arguments*)
		}
	}

	class RaceVoiceManager extends VoiceManager {
		iRaceAssistant := false

		class VoiceGrammars extends MultiMap {
			include(path, directory?) {
				local fileName, include

				if FileExist(path)
					super.include(path, directory?)
				else {
					SplitPath(path, &fileName)

					include := getFileName(fileName, kGrammarsDirectory)

					if (include && FileExist(include))
						super.include(include, directory?)

					include := getFileName(fileName, kUserGrammarsDirectory)

					if (include && FileExist(include))
						super.include(include, directory?)
				}
			}
		}

		Routing {
			Get {
				return this.RaceAssistant.AssistantType
			}
		}

		RaceAssistant {
			Get {
				return this.iRaceAssistant
			}
		}

		User {
			Get {
				local name

				parseDriverName(SessionDatabase.getName("Conversation", this.RaceAssistant.DriverForname), &name)

				return name
			}
		}

		__New(raceAssistant, name, options) {
			this.iRaceAssistant := raceAssistant

			super.__New(name, raceAssistant.Configuration, options)
		}

		getPhraseVariables(variables := false) {
			variables := super.getPhraseVariables(variables)

			if variables
				if isInstance(variables, Map)
					variables["Driver"] := variables["User"]
				else
					variables.Driver := variables.User

			return variables
		}

		getGrammars(language) {
			local prefix := this.RaceAssistant.AssistantType . ".grammars."
			local fileName := (prefix . language)
			local grammars, section, values, key, value

			if !FileExist(getFileName(fileName, kUserGrammarsDirectory, kGrammarsDirectory))
				fileName := (prefix . "en")

			grammars := readMultiMap(kGrammarsDirectory . fileName, RaceAssistant.RaceVoiceManager.VoiceGrammars)

			addMultiMapValues(grammars, readMultiMap(kUserGrammarsDirectory . fileName, RaceAssistant.RaceVoiceManager.VoiceGrammars))

			if isDebug()
				writeMultiMap(kTempDirectory . fileName, grammars)

			return grammars
		}

		handleVoiceCommand(phrase, words) {
			this.RaceAssistant.handleVoiceCommand(phrase, words)
		}

		handleVoiceText(phrase, text) {
			this.RaceAssistant.handleVoiceText(phrase, text)
		}
	}

	class RaceKnowledgeBase extends KnowledgeBase {
		iAssistant := false

		RaceAssistant {
			Get {
				return this.iRaceAssistant
			}
		}

		__New(raceAssistant, ruleEngine, facts, rules) {
			this.iRaceAssistant := raceAssistant

			super.__New(ruleEngine, facts, rules)
		}

		produce() {
			this.RuleEngine.setTraceLevel(this.RaceAssistant.Debug[kDebugRules] ? kTraceMedium : kTraceOff)

			return super.produce()
		}

		execute(executable, arguments) {
			local result := false
			local extension, context, script, scriptFileName, message

			setFact(arguments*) {
				local assistant

				if (arguments.Length = 2)
					this.setFact(arguments[1], arguments[2])
				else {
					assistant := arguments[1]

					processCall(assistant, StrReplace(assistant, A_Space, "") . ".Instance.KnowledgeBase.setFact"
										 , arguments[2], arguments[3])
				}
			}

			produce(arguments*) {
				local assistant

				if (arguments.Length = 0)
					this.produce()
				else {
					assistant := arguments[1]

					processCall(assistant, StrReplace(assistant, A_Space, "") . ".Instance.KnowledgeBase.produce")
				}
			}

			try {
				SplitPath(executable, , , &extension)

				if ((extension = "script") || (extension = "lua")) {
					context := scriptOpenContext()

					try {
						script := FileRead(getFileName("Assistant.script"
													 , kUserHomeDirectory . "Scripts\", kResourcesDirectory . "Scripts\"))

						script .= ("`n`n" . FileRead(executable))

						scriptFileName := temporaryFileName("Assistant", "script")

						try {
							FileAppend(script, scriptFileName)

							if !scriptLoad(context, scriptFileName, &message)
								throw message
						}
						finally {
							if !isDebug()
								deleteFile(scriptFileName)
						}

						scriptPushArray(context, collect(arguments, (a) => ((a = kNotInitialized) ? kUndefined : a)))
						scriptSetGlobal(context, "Arguments")
						scriptPushArray(context, collect(arguments, (a) => ((a = kNotInitialized) ? kUndefined : a)))
						scriptSetGlobal(context, "arguments")

						scriptPushValue(context, kUndefined)
						scriptSetGlobal(context, "__Undefined")
						scriptPushValue(context, kNotInitialized)
						scriptSetGlobal(context, "__NotInitialized")

						scriptPushValue(context, (c) {
							setFact(scriptGetArguments(c)*)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Rules_SetValue")
						scriptPushValue(context, (c) {
							local value := this.getValue(scriptGetString(c))

							if ((value = kUndefined) || (value = kNotInitialized))
								value := kNull

							scriptPushValue(c, value)

							return Integer(1)
						})
						scriptSetGlobal(context, "__Rules_GetValue")
						scriptPushValue(context, (c) {
							produce(scriptGetArguments(c)*)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Rules_Execute")

						scriptPushValue(context, (c) {
							if inList(kRaceAssistants, scriptGetString(c))
								ask(scriptGetArguments(c)*)
							else
								ask(this.RaceAssistant, scriptGetString(c)
								  , (scriptGetArgsCount(c) > 1) ? scriptGetBoolean(c, 2) : unset)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Assistant_Ask")
						scriptPushValue(context, (c) {
							if inList(kRaceAssistants, scriptGetString(c))
								command(scriptGetArguments(c)*)
							else
								command(this.RaceAssistant, scriptGetString(c)
									  , (scriptGetArgsCount(c) > 1) ? scriptGetString(c, 2) : unset)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Assistant_Command")
						scriptPushValue(context, (c) {
							if inList(kRaceAssistants, scriptGetString(c))
								return query(scriptGetArguments(c)*)
							else
								return query(this.RaceAssistant, scriptGetArguments(c)*)
						})
						scriptSetGlobal(context, "__Assistant_Query")
						scriptPushValue(context, (c) {
							if inList(kRaceAssistants, scriptGetString(c))
								speakAssistant(scriptGetArguments(c)*)
							else
								speakAssistant(this.RaceAssistant, scriptGetString(c)
											 , (scriptGetArgsCount(c) > 1) ? scriptGetBoolean(c, 2) : unset)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Assistant_Speak")
						scriptPushValue(context, (c) {
							return callAssistant(this.RaceAssistant, scriptGetArguments(c)*)
						})
						scriptSetGlobal(context, "__Assistant_Call")
						scriptPushValue(context, (c) {
							return propertyAssistant(this.RaceAssistant, scriptGetArguments(c)*)
						})
						scriptSetGlobal(context, "__Assistant_Property")
						scriptPushValue(context, (c) {
							return raiseEvent(this.RaceAssistant, scriptGetArguments(c)*)
						})
						scriptSetGlobal(context, "__Assistant_Raise")
						scriptPushValue(context, (c) {
							return triggerAction(this.RaceAssistant, scriptGetArguments(c)*)
						})
						scriptSetGlobal(context, "__Assistant_Trigger")
						scriptPushValue(context, (c) {
							callController(this.RaceAssistant, scriptGetArguments(c)*)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Controller_Call")
						scriptPushValue(context, (c) {
							callProcess(this.RaceAssistant, scriptGetArguments(c)*)

							return Integer(0)
						})
						scriptSetGlobal(context, "__Process_Call")

						scriptPushValue(context, (c) {
							local name := scriptGetString(c, 1)

							if (name = "__Session_Data") {
								scriptPushValue(context, (c) {
									local result := this.getData("Rule", scriptGetArguments(c)*)

									if isInstance(result, Values) {
										for ignore, theValue in result.Values
											scriptPushValue(context, theValue)

										result := result.Values.Length
									}
									else {
										scriptPushValue(c, result)

										result := 1
									}

									return Integer(result)
								})
							}
							else
								return scriptExternHandler(c)
						})
						scriptSetGlobal(context, "extern")

						if scriptExecute(context, &message)
							result := scriptGetBoolean(context)
						else
							throw message
					}
					finally {
						scriptCloseContext(context)
					}

					if this.RaceAssistant.Debug[kDebugKnowledgeBase]
						this.RaceAssistant.dumpKnowledgeBase(this)
				}
				else
					result := super.execute(executable, arguments)
			}
			catch Any as exception {
				logError(exception)
			}

			return result
		}
	}

	Debug[option] {
		Get {
			return (this.iDebug & option)
		}
	}

	Options[key?] {
		Get {
			return (isSet(key) ? this.iOptions[key] : this.iOptions)
		}

		Set {
			return (isSet(key) ? (this.iOptions[key] := value) : (this.iOptions := value))
		}
	}

	AssistantType {
		Get {
			return this.iAssistantType
		}
	}

	Settings {
		Get {
			return this.iSettings
		}
	}

	RemoteHandler {
		Get {
			return this.iRemoteHandler
		}
	}

	VoiceManager {
		Get {
			return this.iVoiceManager
		}
	}

	Autonomy {
		Get {
			return this.iAutonomy
		}
	}

	Muted {
		Get {
			return this.VoiceManager.Muted
		}

		Set {
			local configuration := readMultiMap(kTempDirectory . this.AssistantType . ".state")

			setMultiMapValue(configuration, "Voice", "Muted", value)

			writeMultiMap(kTempDirectory . this.AssistantType . ".state", configuration)

			return (this.VoiceManager.Muted := value)
		}
	}

	Speaker[force := true] {
		Get {
			return this.VoiceManager.Speaker[force]
		}
	}

	Listener {
		Get {
			return this.VoiceManager.Listener
		}
	}

	ConversationBooster {
		Get {
			return this.iConversationBooster
		}
	}

	AgentBooster {
		Get {
			return this.iAgentBooster
		}
	}

	Announcements[key?] {
		Get {
			return (isSet(key) ? this.iAnnouncements.Get(key, false) : this.iAnnouncements)
		}

		Set {
			return (isSet(key) ? (this.iAnnouncements[key] := value) : (this.iAnnouncements := value))
		}
	}

	ActiveContinuation {
		Get {
			return this.VoiceManager.ActiveContinuation
		}
	}

	DriverForname {
		Get {
			return this.iDriverForname
		}
	}

	DriverFullName {
		Get {
			return this.iDriverFullName
		}
	}

	SessionTime {
		Get {
			return this.iSessionTime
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

	Session {
		Get {
			return this.iSession
		}
	}

	TeamSession {
		Get {
			return this.iTeamSession
		}
	}

	Provider {
		Get {
			if this.iProvider
				return this.iProvider
			else {
				try
					this.iProvider := this.createSimulatorProvider()

				if this.iProvider
					return this.iProvider
				else
					return SimulatorProvider.GenericSimulatorProvider("Unknown", "Unknown", "Unknown")
			}
		}
	}

	Prepared {
		Get {
			return this.iPrepared
		}
	}

	Greeted {
		Get {
			return this.iGreeted
		}
	}

	KnowledgeBase {
		Get {
			return this.iKnowledgeBase
		}
	}

	Data {
		Get {
			return this.iData
		}
	}

	Knowledge {
		Get {
			static knowledge := ["Session", "Stint", "Fuel", "Laps", "Weather", "Track", "Tyres", "Engine"]

			return knowledge
		}
	}

	EnoughData {
		Get {
			return this.iEnoughData
		}
	}

	LearningLaps {
		Get {
			return this.iLearningLaps
		}
	}

	AdjustLapTime {
		Get {
			return true
		}
	}

	TrackType {
		Get {
			return this.iTrackType
		}
	}

	TrackLength {
		Get {
			return this.iTrackLength
		}
	}

	SessionDuration {
		Get {
			return this.iSessionDuration
		}
	}

	SessionLaps {
		Get {
			return this.iSessionLaps
		}
	}

	OverallTime {
		Get {
			return this.iOverallTime
		}
	}

	BestLapTime {
		Get {
			return this.iBestLapTime
		}
	}

	LastLap {
		Get {
			return this.iLastLap
		}
	}

	BaseLap {
		Get {
			return this.iBaseLap
		}
	}

	InitialFuelAmount {
		Get {
			return this.iInitialFuelAmount
		}
	}

	LastFuelAmount {
		Get {
			return this.iLastFuelAmount
		}
	}

	AvgFuelConsumption {
		Get {
			return this.iAvgFuelConsumption
		}
	}

	InitialEnergyAmount {
		Get {
			return this.iInitialEnergyAmount
		}
	}

	LastEnergyAmount {
		Get {
			return this.iLastEnergyAmount
		}
	}

	AvgEnergyConsumption {
		Get {
			return this.iAvgEnergyConsumption
		}
	}

	Weather {
		Get {
			return this.iWeather
		}
	}

	SaveSettings {
		Get {
			return this.iSaveSettings
		}
	}

	CollectSessionKnowledge {
		Get {
			return this.iCollectSessionKnowledge
		}
	}

	SettingsDatabase {
		Get {
			if !this.iSettingsDatabase
				this.iSettingsDatabase := SettingsDatabase()

			return this.iSettingsDatabase
		}
	}

	TyresDatabase {
		Get {
			if !this.iTyresDatabase
				this.iTyresDatabase := TyresDatabase()

			return this.iTyresDatabase
		}
	}

	__New(configuration, assistantType, remoteHandler, name := false, language := kUndefined, translator := kUndefined
		, synthesizer := false, speaker := false, vocalics := false, speakerBooster := false
		, recognizer := false, listener := false, listenerBooster := false, conversationBooster := false, agentBooster := false
		, muted := false, voiceServer := false) {
		global kUnknown

		local userName := SessionDatabase.getName("Driver")
		local options, forname, booster

		RaceAssistant.Instance := this

		if !kUnknown
			kUnknown := translate("Unknown")

		parseDriverName(userName, &forname)

		this.iDriverForname := forname
		this.iDriverFullName := userName

		this.iAssistantType := assistantType
		this.iRemoteHandler := remoteHandler

		this.iCollectSessionKnowledge := getMultiMapValue(readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))
														, "Diagnostics", "Session", false)

		super.__New(configuration)

		options := this.Options

		if (language != kUndefined) {
			listener := ((speaker != false) ? listener : false)

			options["Language"] := ((language == false) ? "EN" : ((language == true) ? options["Language"] : language))
			options["Translator"] := ((translator == true) ? options["Translator"] : translator)
			options["Synthesizer"] := ((synthesizer == true) ? options["Synthesizer"] : synthesizer)
			options["Speaker"] := (((speaker == true) && options["Speaker"]) ? options["Speaker"] : speaker)
			options["Recognizer"] := ((recognizer == true) ? options["Recognizer"] : recognizer)
			options["Listener"] := (((listener == true) && options["Listener"]) ? options["Listener"] : listener)
			options["VoiceServer"] := voiceServer

			if vocalics {
				vocalics := string2Values(",", vocalics)

				loop 3
					if (vocalics[A_Index] = "*")
						vocalics[A_Index] := options["Vocalics"][A_Index]

				options["Vocalics"] := vocalics
			}

			options["SpeakerBooster"] := ((speakerBooster == true) ? options["SpeakerBooster"] : speakerBooster)
			options["ListenerBooster"] := ((listenerBooster == true) ? options["ListenerBooster"] : listenerBooster)
			options["ConversationBooster"] := ((conversationBooster == true) ? options["ConversationBooster"] : conversationBooster)
			options["AgentBooster"] := ((agentBooster == true) ? options["AgentBooster"] : agentBooster)
		}

		this.iVoiceManager := this.createVoiceManager(name, options)

		configuration := newMultiMap()

		setMultiMapValue(configuration, "Voice", "Speaker", this.Speaker)
		setMultiMapValue(configuration, "Voice", "Listener", this.Listener)
		setMultiMapValue(configuration, "Voice", "Muted", this.Muted)

		writeMultiMap(kTempDirectory . assistantType . ".state", configuration)

		if (this.Listener && options["ConversationBooster"]) {
			booster := ChatBooster(this, options["ConversationBooster"], this.Configuration, this.VoiceManager.Language)

			if (booster.Model && booster.Active)
				this.iConversationBooster := booster
		}

		if options["AgentBooster"]
			if (InStr(getMultiMapValue(this.Configuration, "Agent Booster", this.AssistantType . ".Service", ""), "Rules") = 1) {
				booster := RaceAssistant.RulesBooster(this, options["AgentBooster"], this.Configuration)

				if booster.Active
					this.iAgentBooster := booster
			}
			else {
				booster := EventBooster(this, options["AgentBooster"], this.Configuration, this.VoiceManager.Language)

				if booster.Active
					this.iAgentBooster := booster
			}

		if muted
			this.Muted := true
	}

	loadFromConfiguration(configuration) {
		local options

		super.loadFromConfiguration(configuration)

		options := this.Options

		options["Language"] := getMultiMapValue(configuration, "Voice Control", "Language", getLanguage())

		if getMultiMapValue(configuration, "Voice Control", "Language.Translated", false)
			options["Translator"] := getMultiMapValue(configuration, "Voice Control", "Translator")
		else
			options["Translator"] := false

		options["Synthesizer"] := getMultiMapValue(configuration, "Voice Control", "Synthesizer", getMultiMapValue(configuration, "Voice Control", "Service", "dotNET"))
		options["Speaker"] := getMultiMapValue(configuration, "Voice Control", "Speaker", true)
		options["Vocalics"] := Array(getMultiMapValue(configuration, "Voice Control", "SpeakerVolume", 100)
								   , getMultiMapValue(configuration, "Voice Control", "SpeakerPitch", 0)
								   , getMultiMapValue(configuration, "Voice Control", "SpeakerSpeed", 0))
		options["Recognizer"] := getMultiMapValue(configuration, "Voice Control", "Recognizer", "Desktop")
		options["Listener"] := getMultiMapValue(configuration, "Voice Control", "Listener", false)
		options["PushToTalk"] := getMultiMapValue(configuration, "Voice Control", "PushToTalk", false)
		options["PushToTalkMode"] := getMultiMapValue(configuration, "Voice Control", "PushToTalkMode", "Hold")

		if getMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Speaker", true)
			options["SpeakerBooster"] := (hasMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Model") ? this.AssistantType : false)
		else
			options["SpeakerBooster"] := false

		if getMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Listener", true)
			options["ListenerBooster"] := (hasMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Model") ? this.AssistantType : false)
		else
			options["ListenerBooster"] := false

		if getMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Conversation", true)
			options["ConversationBooster"] := (hasMultiMapValue(configuration, "Conversation Booster", this.AssistantType . ".Model") ? this.AssistantType : false)
		else
			options["ConversationBooster"] := false

		if getMultiMapValue(configuration, "Agent Booster", this.AssistantType . ".Agent", true) {
			if (hasMultiMapValue(configuration, "Agent Booster", this.AssistantType . ".Model")
			 || (InStr(getMultiMapValue(configuration, "Agent Booster", this.AssistantType . ".Service", ""), "Rules") == 1))
				options["AgentBooster"] := this.AssistantType
			else
				options["AgentBooster"] := false
		}
		else
			options["AgentBooster"] := false
	}

	createSimulatorProvider() {
		if (this.Simulator && this.Car && this.Track)
			return SimulatorProvider.createSimulatorProvider(this.Simulator, this.Car, this.Track)
		else
			return false
	}

	createVoiceManager(name, options) {
		return RaceAssistant.RaceVoiceManager(this, name, options)
	}

	updateConfigurationValues(values) {
		if values.HasProp("Settings") {
			this.iSettings := values.Settings

			if !this.Settings
				this.iSettings := newMultiMap()
		}

		if values.HasProp("UseTalking")
			this.VoiceManager.UseTalking := values.UseTalking

		if values.HasProp("SaveSettings")
			this.iSaveSettings := values.SaveSettings

		if values.HasProp("LearningLaps")
			this.iLearningLaps := values.LearningLaps

		if values.HasProp("Announcements")
			this.iAnnouncements := toMap(values.Announcements, CaseInsensitiveMap)
	}

	updateSessionValues(values) {
		if values.HasProp("TrackLength")
			this.iTrackLength := values.TrackLength

		if values.HasProp("TrackType")
			this.iTrackType := values.TrackType

		if values.HasProp("SessionDuration")
			this.iSessionDuration := values.SessionDuration

		if values.HasProp("SessionLaps")
			this.iSessionLaps := values.SessionLaps

		if values.HasProp("SessionTime")
			this.iSessionTime := values.SessionTime

		if values.HasProp("Simulator") {
			this.iSimulator := values.Simulator

			this.iProvider := false
		}

		if values.HasProp("Car") {
			this.iCar := values.Car

			this.iProvider := false
		}

		if values.HasProp("Track") {
			this.iTrack := values.Track

			this.iProvider := false
		}

		if values.HasProp("Driver")
			this.iDriverForname := values.Driver

		if values.HasProp("DriverFullName")
			this.iDriverFullName := values.DriverFullName

		if values.HasProp("Autonomy")
			this.iAutonomy := values.Autonomy

		if values.HasProp("Session") {
			this.iSession := values.Session

			if (this.Session == kSessionFinished) {
				this.iTeamSession := false

				this.iTrackType := "Circuit"
				this.iTrackLength := 0
				this.iSessionDuration := 0
				this.iSessionLaps := 0

				this.iBaseLap := false
				this.iInitialFuelAmount := 0
				this.iInitialEnergyAmount := 0

				this.iWeather := false

				this.iAutonomy := "Custom"

				this.iProvider := false

				this.updateConfigurationValues({Settings: newMultiMap()})
			}
		}

		if values.HasProp("TeamSession")
			this.iTeamSession := values.TeamSession
	}

	updateDynamicValues(values) {
		if values.HasProp("Prepared")
			this.iPrepared := values.Prepared

		if values.HasProp("Greeted")
			this.iGreeted := values.Greeted

		if values.HasProp("KnowledgeBase")
			this.iKnowledgeBase := values.KnowledgeBase

		if values.HasProp("Data")
			this.iData := values.Data

		if values.HasProp("OverallTime")
			this.iOverallTime := values.OverallTime

		if values.HasProp("BestLapTime")
			this.iBestLapTime := values.BestLapTime

		if values.HasProp("BaseLap")
			this.iBaseLap := values.BaseLap

		if values.HasProp("LastFuelAmount")
			this.iLastFuelAmount := values.LastFuelAmount

		if values.HasProp("InitialFuelAmount")
			this.iInitialFuelAmount := values.InitialFuelAmount

		if values.HasProp("AvgFuelConsumption")
			this.iAvgFuelConsumption := values.AvgFuelConsumption

		if values.HasProp("LastEnergyAmount")
			this.iLastEnergyAmount := values.LastEnergyAmount

		if values.HasProp("InitialEnergyAmount")
			this.iInitialEnergyAmount := values.InitialEnergyAmount

		if values.HasProp("AvgEnergyConsumption")
			this.iAvgEnergyConsumption := values.AvgEnergyConsumption

		if values.HasProp("Weather")
			this.iWeather := values.Weather

		if values.HasProp("EnoughData")
			this.iEnoughData := values.EnoughData
	}

	confirmCommand(enoughData := true, confirm := true) {
		this.clearContinuation()

		if (enoughData && !this.hasEnoughData())
			return false

		if (confirm && this.Speaker)
			this.getSpeaker().speakPhrase("Confirm")

		Task.yield()

		loop 10
			Sleep(confirm ? 500 : 10)

		return true
	}

	handleVoiceCommand(grammar, words) {
		local continuation

		switch grammar, false {
			case "Time":
				this.timeRecognized(words)
			case "Yes":
				continuation := this.ActiveContinuation

				if isInstance(continuation, VoiceManager.QuestionContinuation) {
					this.clearContinuation()

					continuation.accept()
				}
				else if isInstance(continuation, Func) {
					this.clearContinuation()

					this.getSpeaker().speakPhrase("Confirm")

					continuation.Call()
				}
			case "No":
				continuation := this.ActiveContinuation

				if isInstance(continuation, VoiceManager.QuestionContinuation) {
					this.clearContinuation()

					continuation.reject()
				}
				else if isInstance(continuation, Func) {
					this.clearContinuation()

					this.getSpeaker().speakPhrase("Okay")
				}
			case "Call":
				this.nameRecognized(words)
			case "Activate":
				this.clearContinuation()

				this.activateRecognized(words)
			case "Deactivate":
				this.clearContinuation()

				this.deactivateRecognized(words)
			case "Joke":
				this.jokeRecognized(words)
			case "AnnouncementsOn":
				this.clearContinuation()

				this.activateAnnouncement(words, true)
			case "AnnouncementsOff":
				this.clearContinuation()

				this.activateAnnouncement(words, false)
			case "?":
				this.getSpeaker().speakPhrase("Repeat")
			default:
				throw "Unknown grammar `"" . grammar . "`" detected in RaceAssistant.handleVoiceCommand...."
		}
	}

	getTools(type := false) {
		static lastKnowledgeBase := false
		static conversationTools := false
		static agentTools := false

		if (this.KnowledgeBase != lastKnowledgeBase) {
			lastKnowledgeBase := this.KnowledgeBase

			conversationTools := false
			agentTools := false
		}

		if (type = "Conversation") {
			if !conversationTools
				conversationTools := this.createConversationTools()

			return conversationTools
		}
		else if (type = "Agent") {
			if !agentTools
				agentTools := this.createAgentTools()

			return agentTools
		}
		else
			return []
	}

	activeTopic(options, topic) {
		local active

		if options {
			active := true

			options := toMap(options)

			if options.Has("include")
				active := inList(options["include"], topic)
			else
				active := inList(this.Knowledge, topic)

			if (active && options.Has("exclude"))
				active := !inList(options["exclude"], topic)

			if (active && options.Has("filter"))
				active := options["filter"].Call(topic)

			return active
		}
		else
			return inList(this.Knowledge, topic)
	}

	getData(type, topic, item) {
		local knowledgeBase := this.KnowledgeBase
		local simulator := this.Simulator
		local car := this.Car
		local track := this.Track
		local telemetryData, standingsData, data

		static sessionTypes

		if !isSet(sessionTypes) {
			sessionTypes := Map(kSessionPractice, "Practice", kSessionQualification, "Qualifying"
							  , kSessionRace, "Race", kSessionTimeTrial, "Time Trial", kSessionOther, "Other")

			sessionTypes.Default := "Other"
		}

		if knowledgeBase {
			simulator := this.Simulator
			car := this.Car
			track := this.Track

			switch topic, false {
				case "Session":
					switch item, false {
						case "Active":
							return true
						case "Simulator":
							return SessionDatabase.getSimulatorName(simulator)
						case "Car":
							return SessionDatabase.getCarName(simulator, car)
						case "Track":
							return SessionDatabase.getCarName(simulator, track)
						case "Type":
							return sessionTypes[this.Session]
						case "Format":
							return knowledgeBase.getValue("Session.Format", "Time")
						case "Laps":
							return knowledgeBase.getValue("Lap", 0)
						case "RemainingLaps", "remaining_laps":
							return Ceil(knowledgeBase.getValue("Lap.Remaining.Session", 0))
						case "RemainingTime", "remaining_time":
							return Round(knowledgeBase.getValue("Session.Time.Remaining", 0) / 1000)
						case "Data":
							return printMultiMap(this.Data)
						case "Knowledge":
							data := this.getKnowledge(type)

							return StrReplace((data.Count > 0) ? JSON.print(data, isDebug() ? "  " : "") : "{}", "%", "\%")
					}
				case "Stint":
					switch item, false {
						case "Driver":
							return this.DriverFullName
						case "Lap":
							return (knowledgeBase.getValue("Lap", 0) + 1)
						case "Laps":
							return (knowledgeBase.getValue("Lap", 0) - this.BaseLap + 1)
						case "RemainingLaps", "remaining_laps":
							return Ceil(Min(knowledgeBase.getValue("Driver.Time.Remaining", 0), knowledgeBase.getValue("Driver.Time.Stint.Remaining", 0)) / (getMultiMapValue(this.Data, "Stint Data", "LapLastTime", 0) + 1))
						case "RemainingTime", "remaining_time":
							return Round(Min(knowledgeBase.getValue("Driver.Time.Remaining", 0), knowledgeBase.getValue("Driver.Time.Stint.Remaining", 0)) / 1000)
						case "Sector":
							return getMultiMapValue(this.Data, "Stint Data", "Sector", kUndefined)
						case "LastTime", "last_time":
							return Round(getMultiMapValue(this.Data, "Stint Data", "LapLastTime", 0) / 1000, 2)
						case "BestTime", "best_time":
							return Round(getMultiMapValue(this.Data, "Stint Data", "LapBestTime", 0) / 1000, 2)
						case "Conditions":
							return Values(knowledgeBase.getValue("Weather.Weather.Now")
										, knowledgeBase.getValue("Weather.Temperature")
										, knowledgeBase.getValue("Track.Temperature")
										, knowledgeBase.getValue("Track.Grip")
										, knowledgeBase.getValue("Weather.Weather.10Min")
										, knowledgeBase.getValue("Weather.Weather.30Min"))
					}
			}

			return kUndefined
		}
		else if ((topic = "Session") && (item = "Active"))
			return false
		else
			return kUndefined
	}

	getKnowledge(type, options := false) {
		local knowledgeBase := this.KnowledgeBase
		local knowledge := Map()
		local simulator := this.SettingsDatabase.getSimulatorName(this.Simulator)
		local car := this.SettingsDatabase.getCarName(this.Simulator, this.Car)
		local track := this.SettingsDatabase.getTrackName(this.Simulator, this.Track)
		local volumeUnit := ((type != "Agent") ? (A_Space . getUnit("Volume")) : " Liters")
		local temperatureUnit := ((type != "Agent") ? (A_Space . getUnit("Temperature")) : " Celsius")
		local lapNumber, tyreSet, lapNr, laps, tyreSets, tyreCompound, weather, bestLapTime, stint, engine, value
		local sessionFormat, additionalLaps, lap
		local mixedCompounds, tyreSets, index, tyre, axle, unit

		static sessionTypes

		convert(unit, value, arguments*) {
			if (type != "Agent")
				return convertUnit(unit, value, arguments*)
			else if isNumber(value)
				return Round(value, 2)
			else
				return value
		}

		getBestLapTime(weather) {
			local lookup := values2String(";", simulator, car, track, weather)

			static lastLookup := false
			static lapTime := false

			if (lookup != lastLookup) {
				lastLookup := lookup

				lapTime := SettingsDatabase().readSettingValue(simulator, car, track, "*", weather, "Session Settings", "Lap.AvgTime", false)
			}

			return lapTime
		}

		if !isSet(sessionTypes) {
			sessionTypes := Map(kSessionPractice, "Practice", kSessionQualification, "Qualifying"
							  , kSessionRace, "Race", kSessionTimeTrial, "Time Trial", kSessionOther, "Other")

			sessionTypes.Default := "Other"
		}

		if knowledgeBase {
			lapNumber := knowledgeBase.getValue("Lap", 0)
			weather := knowledgeBase.getValue("Weather.Weather.Now")

			this.Provider.supportsTyreManagement(&mixedCompounds, &tyreSets)

			if this.activeTopic(options, "Session")
				try {
					tyreSets := []

					for ignore, tyreCompound in SessionDatabase.getTyreCompounds(simulator, this.Car, this.Track)
						tyreSets.Push(Map("Compound", tyreCompound, "Sets", 99
										, "Weather", InStr(tyreCompound, "Dry") ? ["Dry", "Drizzle"]
																				: (InStr(tyreCompound, "Wet") ? ["LightRain", "MediumRain", "HeavyRain", "Thunderstorm"]
																											  : ["Drizzle", "LightRain"])))

					sessionFormat := knowledgeBase.getValue("Session.Format", "Time")
					additionalLaps := knowledgeBase.getValue("Session.AdditionalLaps", 0)

					if (additionalLaps > 0)
						sessionFormat .= (" + " . additionalLaps . " lap")

					knowledge["Session"] := Map("Simulator", simulator
											  , "Car", car
											  , "Track", track
											  , "TrackType", this.TrackType
											  , "TrackLength", (Round(this.TrackLength, 1) . " Meters")
											  , "Type", sessionTypes[this.Session]
											  , "Format", sessionFormat
											  , "RemainingLaps", Ceil(knowledgeBase.getValue("Lap.Remaining.Session", 0))
											  , "RemainingTime", (Round(knowledgeBase.getValue("Session.Time.Remaining", 0) / 1000) . " Seconds")
											  , "AvailableTyres", tyreSets)
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Stint")
				try {
					knowledge["Stint"] := Map("Driver", this.DriverFullName
											, "Lap", (lapNumber + 1)
											, "OverallPosition", knowledgeBase.getValue("Position", 0)
											, "LastLapTime", (Round(knowledgeBase.getValue("Lap." . lapNumber . ".Time", 0) / 1000, 1) . " Seconds")
											, "RemainingTime", (Round(Min(knowledgeBase.getValue("Driver.Time.Remaining", 0), knowledgeBase.getValue("Driver.Time.Stint.Remaining", 0)) / 1000) . " Seconds"))

					if (lapNumber > (this.BaseLap + 1)) {
						bestLapTime := getBestLapTime(weather)

						if bestLapTime
							knowledge["Stint"]["BestLapTime"] := (Round(bestLapTime, 1) . " Seconds")
					}
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Fuel")
				try {
					knowledge["Fuel"] := Map("Capacity", (convert("Volume", knowledgeBase.getValue("Session.Settings.Fuel.Max")) . volumeUnit)
										   , "Remaining", (convert("Volume", knowledgeBase.getValue("Lap." . lapNumber . ".Fuel.Remaining", 0)) . volumeUnit)
										   , "Consumption", (convert("Volume", knowledgeBase.getValue("Lap." . lapNumber . ".Fuel.AvgConsumption", 0))  . volumeUnit))

					if knowledgeBase.hasValue("Lap." . lapNumber . ".Energy.Remaining")
						knowledge["Energy"] := Map("Remaining", knowledgeBase.getValue("Lap." . lapNumber . ".Energy.Remaining") . " %")
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Laps")
				try {
					laps := []

					loop lapNumber {
						if (A_Index > 5)
							break

						lapNr := (lapNumber - A_Index)

						if knowledgeBase.hasFact("Lap." . lapNr . ".Time") {
							lap := Map("Nr", lapNr
									 , "LapTime", (Round(knowledgeBase.getValue("Lap." . lapNr . ".Time", 0) / 1000, 1) . " Seconds")
									 , "FuelConsumption", (convert("Volume", knowledgeBase.getValue("Lap." . lapNr . ".Fuel.Consumption", 0)) . volumeUnit)
									 , "FuelRemaining", (convert("Volume", knowledgeBase.getValue("Lap." . lapNr . ".Fuel.Remaining", 0)) . volumeUnit)
									 , "Weather", Map("Now", knowledgeBase.getValue("Lap." . lapNr . ".Weather", "Dry")
													, "Forecast", Map("10 Minutes", knowledgeBase.getValue("Lap." . lapNr . ".Weather.10Min")
																	, "30 Minutes", knowledgeBase.getValue("Lap." . lapNr . ".Weather.30Min"))
													, "Temperature", (convert("Temperature", knowledgeBase.getValue("Lap." . lapNr . ".Temperature.Air", 0)) . temperatureUnit))
									 , "Track", Map("Temperature", (convert("Temperature", knowledgeBase.getValue("Lap." . lapNr . ".Temperature.Track", 0)) . temperatureUnit)
												  , "Grip", knowledgeBase.getValue("Lap." . lapNr . ".Grip", "Fast"))
									 , "Valid", (knowledgeBase.getValue("Lap." . lapNr . ".Valid") ? kTrue : kFalse))

							if (mixedCompounds = "Wheel") {
								for index, tyre in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]
									lap["TyreCompound" . tyre]
										:= compound(knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound." . tyre, "Dry")
												  , knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound.Color." . tyre, "Black"))
							}
							else if (mixedCompounds = "Axle") {
								for index, axle in ["Front", "Rear"]
									if knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound." . axle, false)
										lap["TyreCompound" . axle]
											:= compound(knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound." . axle, "Dry")
													  , knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound.Color." . axle, "Black"))
							}
							else
								lap["TyreCompound"]
									:= compound(knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound", "Dry")
											  , knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Compound.Color", "Black"))

							if tyreSets {
								tyreSet := knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Set", kUndefined)

								if ((tyreSet != kUndefined) && (tyreSet != 0))
									lap["TyreSet"] := knowledgeBase.getValue("Lap." . lapNr . ".Tyre.Set")
							}

							if knowledgeBase.getValue("Lap." . lapNr . ".Energy.Remaining", kUndefined)
								lap["EnergyRemaining"] := (knowledgeBase.getValue("Lap." . lapNr . ".Energy.Remaining") . " %")

							laps.Push(lap)
						}
						else
							break
					}

					if (laps.Length > 0)
						knowledge["Laps"] := reverse(laps)
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Weather")
				try {
					knowledge["Weather"] := Map("Now", weather
											  , "Forecast", Map("10 Minutes", knowledgeBase.getValue("Weather.Weather.10Min", "Dry")
															  , "30 Minutes", knowledgeBase.getValue("Weather.Weather.30Min", "Dry"))
											  , "Temperature", (convert("Temperature", knowledgeBase.getValue("Weather.Temperature", 0)) . temperatureUnit))
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Track")
				try {
					knowledge["Track"] := Map("Temperature", (convert("Temperature", knowledgeBase.getValue("Track.Temperature", 0)) . temperatureUnit)
											, "Grip", knowledgeBase.getValue("Track.Grip", "Fast"))
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Tyres")
				try {
					knowledge["Tyres"] := Map()

					if (mixedCompounds = "Wheel") {
						for index, tyre in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]
							knowledge["Tyres"]["Compound" . tyre]
								:= compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . tyre, "Dry")
										  , knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color." . tyre, "Black"))
					}
					else if (mixedCompounds = "Axle") {
						for index, axle in ["Front", "Rear"]
							if knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . axle, false)
								knowledge["Tyres"]["Compound" . axle]
									:= compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . axle, "Dry")
											  , knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color." . axle, "Black"))
					}
					else
						knowledge["Tyres"]["Compound"] := compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound", "Dry")
																 , knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color", "Black"))

					if tyreSets {
						tyreSet := knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Set", kUndefined)

						if ((tyreSet != kUndefined) && (tyreSet != 0))
							knowledge["Tyres"]["TyreSet"] := knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Set")
					}
				}
				catch Any as exception {
					logError(exception, true)
				}

			if this.activeTopic(options, "Engine")
				try {
					engine := Map()

					value := knowledgeBase.getValue("Lap." . lapNumber . ".Engine.Temperature.Water", false)

					if value
						engine["WaterTemperature"] := (convert("Temperature", value) . temperatureUnit)

					value := knowledgeBase.getValue("Lap." . lapNumber . ".Engine.Temperature.Oil", false)

					if value
						engine["OilTemperature"] := (convert("Temperature", value) . temperatureUnit)

					if (engine.Count > 0)
						knowledge["Engine"] := engine
				}
				catch Any as exception {
					logError(exception, true)
				}
		}

		return knowledge
	}

	handleVoiceText(grammar, text) {
		local ignore, part, data

		static conversationStartSound := getFileName("Conversation Begin.wav", kUserHomeDirectory . "Sounds\", kResourcesDirectory . "Sounds\")
		static conversationStopSound := getFileName("Conversation End.wav", kUserHomeDirectory . "Sounds\", kResourcesDirectory . "Sounds\")

		if (grammar = "Text") {
			if this.ConversationBooster {
				data := this.getKnowledge("Conversation")

				playSound("RASoundPlayer", conversationStartSound, getAudioSettings("Conversation"))

				text := this.ConversationBooster.ask(text
												   , Map("Variables", {assistant: this.AssistantType, name: this.VoiceManager.Name
																	 , knowledge: (data.Count > 0) ? StrReplace(JSON.print(data, isDebug() ? "  " : ""), "%", "\%")
																								   : "{}"}))

				if text {
					if (text != true) {
						playSound("RASoundPlayer", conversationStopSound, getAudioSettings("Conversation"))

						if this.VoiceManager.UseTalking
							this.getSpeaker().speak(text, false, false, {Noise: false, Rephrase: false})
						else if InStr(text, "。") {
							for ignore, part in string2Values("。", text)
								if (Trim(part) != "")
									this.getSpeaker().speak(part . "。", false, false, {Rephrase: false, Click: (A_Index = 1)})
						}
						else if InStr(text, translate(". ")) {
							for ignore, part in string2Values(translate(". "), text)
								if (Trim(part) != "")
									this.getSpeaker().speak(part . translate("."), false, false, {Rephrase: false, Click: (A_Index = 1)})
						}
						else
							this.getSpeaker().speak(text, false, false, {Noise: false, Rephrase: false})
					}

					return
				}
			}
		}

		if this.VoiceManager.Grammars.Has("?") {
			this.getSpeaker().speakPhrase("Repeat")

			return
		}

		throw "Unknown grammar `"" . grammar . "`" detected in RaceAssistant.handleVoiceText...."
	}

	requestInformation(category, arguments*) {
		switch category, false {
			case "Time":
				this.timeRecognized([])
			default:
				throw "Unknown information category `"" . category . "`" detected in RaceAssistant.requestInformation...."
		}
	}

	speak(phrase, force := false) {
		speakAssistant(this, phrase, force)
	}

	ask(grammar, question?, command?) {
		local words, index, literal

		if (grammar = "TEXT") {
			if this.Listener
				if (isSet(command) && command)
					this.VoiceManager.recognize(question)
				else
					this.handleVoiceText("TEXT", question)
		}
		else if this.Listener {
			words := (isSet(question) ? string2Values(A_Space, question) : [])

			for index, literal in words
				words[index] := RegExReplace(literal, "[:!?¿\-;。，！？：；]", "")

			this.handleVoiceCommand(grammar, words)
		}
	}

	query(question, instructions := "") {
		local data, options

		if this.ConversationBooster {
			data := this.getKnowledge("Conversation")

			options := Map("Variables", {assistant: this.AssistantType, name: this.VoiceManager.Name
									   , knowledge: (data.Count > 0) ? StrReplace(JSON.print(data
																						   , isDebug() ? "  " : "")
																				, "%", "\%")
																	 : "{}"})

			if (Trim(instructions) != "")
				options["Instructions"] := instructions

			return this.ConversationBooster.ask(question, options)
		}
		else
			return false
	}

	returnReply(id, result) {
		this.iReplies[id] := result
	}

	registerReplyAction(id, action, timeout := false) {
		local result

		if timeout
			timeout := (A_TickCount + (timeout * 1000))

		Task.startTask(() {
			if this.waitForReply(id, &result, 50)
				this.triggerAction(action, result)
			else if (!timeout || (A_TickCount < timeout))
				return Task.CurrentTask
		}, 500, kNormalPriority)
	}

	waitForReply(id, &result, timeout := false) {
		if timeout
			timeout := (A_TickCount + (timeout * 1000))

		loop {
			if this.iReplies.Has(id) {
				result := this.iReplies[id]

				this.iReplies.Delete(id)

				return true
			}

			Sleep(100)

			if (timeout && (A_TickCount > timeout))
				break
		}

		return false
	}

	timeRecognized(words) {
		this.getSpeaker().speakPhrase("Time", {time: FormatTime(A_Now, "Time")})
	}

	weatherRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local weather10Min := (knowledgeBase ? knowledgeBase.getValue("Weather.Weather.10Min", false) : false)

		if !weather10Min
			this.getSpeaker().speakPhrase("Later")
		else if (weather10Min = "Dry")
			this.getSpeaker().speakPhrase("WeatherGood")
		else
			this.getSpeaker().speakPhrase("WeatherRain")
	}

	activateAnnouncement(words, active) {
		local speaker := this.getSpeaker()
		local fragments := speaker.Fragments
		local announcements := []
		local key, value, announcement, score, ignore, fragment, fragmentScore

		if isInstance(this.Announcements, Map) {
			for key, value in this.Announcements
				announcements.Push(key)
		}
		else
			for key, value in this.Announcements.OwnProps()
				announcements.Push(key)

		announcement := false
		score := 0

		for ignore, fragment in announcements
			if fragments.Has(fragment) {
				fragmentScore := matchFragment(words, fragments[fragment])

				if (fragmentScore > score) {
					announcement := fragment
					score := fragmentScore
				}
			}

		if (score > 0.5) {
			speaker.speakPhrase(active ? "ConfirmAnnouncementOn" : "ConfirmAnnouncementOff", {announcement: fragments[announcement]}, true)

			this.setContinuation(VoiceManager.QuestionContinuation(this, ObjBindMethod(this, "updateAnnouncement", announcement, active)
																	   , false
																	   , "Roger", "Okay"))
		}
		else
			speaker.speakPhrase("Repeat")
	}

	updateAnnouncement(announcement, value) {
		this.Announcements[announcement] := value
	}

	call() {
		local voiceManager := this.VoiceManager

		if voiceManager
			voiceManager.recognizeActivation("Call", ["Hey", this.VoiceManager.Name])
	}

	accept() {
		local continuation := this.ActiveContinuation

		if continuation {
			if isInstance(continuation, VoiceManager.QuestionContinuation)
				this.handleVoiceCommand("Yes", ["Yes"])
			else if this.VoiceManager
				this.VoiceManager.phraseRecognized("Yes", ["Yes"])
			else
				this.handleVoiceCommand("Yes", ["Yes"])
		}
		/*
		else if this.VoiceManager
			this.VoiceManager.recognizeCommand("Yes", ["Yes"])
		*/
	}

	reject() {
		local continuation := this.ActiveContinuation

		if continuation {
			if isInstance(continuation, VoiceManager.QuestionContinuation)
				this.handleVoiceCommand("No", ["No"])
			else if this.VoiceManager
				this.VoiceManager.phraseRecognized("No", ["No"])
			else
				this.handleVoiceCommand("No", ["No"])
		}
		/*
		else if this.VoiceManager
			this.VoiceManager.recognizeCommand("No", ["No"])
		*/
	}

	interrupt() {
		this.VoiceManager.interrupt()
	}

	mute() {
		this.deactivateRecognized([])
	}

	unmute() {
		this.activateRecognized([])
	}

	nameRecognized(words) {
		this.getSpeaker().speakPhrase("IHearYou")
	}

	activateRecognized(words) {
		this.Muted := false

		this.getSpeaker().speakPhrase("Roger")
	}

	deactivateRecognized(words) {
		this.Muted := true

		this.getSpeaker().speakPhrase("Okay")
	}

	jokeRecognized(words) {
		local joke, speaker, html, index, hasJoke

		hasJoke := (Random(0, 4) > 1)

		if hasJoke
			if (this.VoiceManager.Language = "EN") {
				try {
					Download("https://api.chucknorris.io/jokes/random", kTempDirectory . "joke.json")

					joke := FileRead(kTempDirectory . "joke.json")

					joke := JSON.parse(joke)

					speaker := this.getSpeaker()

					speaker.beginTalk()

					try {
						speaker.speakPhrase("Joke")

						speaker.speak(joke["value"])
					}
					finally {
						speaker.endTalk()
					}
				}
				catch Any as exception {
					logError(exception, true, true)

					hasJoke := false
				}
			}
			else if (this.VoiceManager.Language = "DE") {
				try {
					Download("http://www.hahaha.de/witze/zufallswitz.js.php", kTempDirectory . "joke.json")

					joke := FileRead(kTempDirectory . "joke.json")

					html := ComObject("HtmlFile")

					html.write(joke)

					joke := html.documentElement.innerText

					joke := StrReplace(StrReplace(StrReplace(StrReplace(StrReplace(joke, "document.writeln('", ""), "`n", " "), "\", ""), "`"", ""), "`r", " ")

					index := InStr(joke, "</div")

					if index
						joke := SubStr(joke, 1, index - 1)

					speaker := this.getSpeaker()

					speaker.beginTalk()

					try {
						speaker.speakPhrase("Joke")

						speaker.speak(joke)
					}
					finally {
						speaker.endTalk()
					}
				}
				catch Any as exception {
					logError(exception, true, true)

					hasJoke := false
				}
			}
			else
				hasJoke := false

		if !hasJoke
			this.getSpeaker().speakPhrase("NoJoke")
	}

	isNumber(word, &number) {
		local fragments, index, fragment

		static numberFragmentsLookup := false

		if isNumber(word) {
			number := word

			return true
		}
		else {
			if !numberFragmentsLookup {
				fragments := this.getSpeaker().Fragments

				numberFragmentsLookup := CaseInsensitiveMap()

				for index, fragment in ["Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
					numberFragmentsLookup[fragment] := index - 1
			}

			if numberFragmentsLookup.Has(word) {
				number := numberFragmentsLookup[word]

				return true
			}
			else
				return false
		}
	}

	isInteger(word, &number) {
		if this.isNumber(word, &number)
			return isInteger(number)
		else
			return false
	}

	setContinuation(acceptContinuation, rejectContinuation := false) {
		if !isInstance(acceptContinuation, VoiceManager.Continuation)
			acceptContinuation := VoiceManager.QuestionContinuation(this, acceptContinuation
																		, rejectContinuation
																		, "Confirm", "Okay")

		this.VoiceManager.setContinuation(acceptContinuation)
	}

	clearContinuation() {
		this.VoiceManager.clearContinuation()
	}

	registerEvent(event) {
		this.iEvents.Push(event)
	}

	handledEvent(event) {
		return (this.findEvent(event) != false)
	}

	handleEvent(event, arguments*) {
		local ignore, candidate

		if this.AgentBooster
			for ignore, candidate in this.iEvents
				if candidate.handledEvent(event)
					if !candidate.Enabled
						return true
					else if candidate.handleEvent(event, arguments*)
						return true

		return false
	}

	findEvent(event) {
		local ignore, candidate

		if this.AgentBooster
			for ignore, candidate in this.iEvents
				if (candidate = event)
					return candidate
				else if ((candidate.Event = event) && candidate.handledEvent(event))
					return candidate

		return false
	}

	findAction(action) {
		findTool(tools, name) {
			local ignore, candidate

			for ignore, candidate in tools
				if (candidate.Name = name)
					return candidate

			return false
		}

		return findTool(this.getTools("Agent"), action)
	}

	triggerAction(action, arguments*) {
		action := this.findAction(action)

		if action
			action.Callable.Call(arguments*)
	}

	createAgentEvents(&productions, &reductions, &includes) {
		local configuration := readMultiMap(kResourcesDirectory . "Actions\" . this.AssistantType . ".events")
		local events := []
		local disabled, ignore, event, definition, parameters, parameter, enumeration, required, handler, type, callbacksType

		addMultiMapValues(configuration, readMultiMap(kUserHomeDirectory . "Actions\" . this.AssistantType . ".events"))

		callbacksType := (isInstance(this.AgentBooster, RaceAssistant.RulesBooster) ? "Agent.Rules.Events" : "Agent.LLM.Events")
		disabled := string2Values(",", getMultiMapValue(configuration, callbacksType, "Disabled", ""))

		for ignore, type in (isInstance(this.AgentBooster, RaceAssistant.RulesBooster) ? ["Agent.Rules.Events.Custom"]
																					   : ["Agent.LLM.Events.Custom"
																						, "Agent.LLM.Events.Builtin"])
			for ignore, event in string2Values(",", getMultiMapValue(configuration, callbacksType, "Active", "")) {
				definition := getMultiMapValue(configuration, type, event, false)

				if definition
					try {
						if definition {
							definition := string2Values("|", definition)
							parameters := []

							loop definition[5] {
								parameter := string2Values("|", getMultiMapValue(configuration, callbacksType . ".Parameters"
																							  , event . "." . A_Index, ""))

								if (parameter.Length >= 5) {
									enumeration := string2Values(",", parameter[3])

									if (enumeration.Length = 0)
										enumeration := false

									required := ((parameter[4] = kTrue) ? kTrue : ((parameter[4] = kFalse) ? false : parameter[4]))

									parameters.Push(AssistantEvent.Parameter(parameter[1], parameter[5], parameter[2]
																		   , enumeration, required))
								}
							}

							switch definition[1], false {
								case "Assistant.Class":
									handler := %definition[2]%(this, (type = (callbacksType . ".Builtin")), event
															 , !inList(disabled, event), definition[3], parameters)
								case "Assistant.Rule":
									RuleCompiler().compileRules(FileRead(getFileName(definition[2], kUserHomeDirectory . "Actions\"
																								  , kResourcesDirectory . "Actions\"))
															  , &productions, &reductions, &includes)

									handler := RuleEvent(this, (type = (callbacksType . ".Builtin")), event
													   , !inList(disabled, event), definition[3], definition[4], parameters)
								default:
									throw "Unknown event type (" definition[1] . ") detected in RaceAssistant.createAgentEvents..."
							}

							this.registerEvent(handler)

							events.Push(handler)
						}
						else
							throw "Unknown event (" event . ") detected in RaceAssistant.createAgentEvents..."
					}
					catch Any as exception {
						logError(exception, true)
					}
			}

		return events
	}

	createAgentTools() {
		local booster := this.AgentBooster
		local tools, ignore, event, categories

		if booster {
			rules := isInstance(booster, RaceAssistant.RulesBooster)
			categories := (rules ? ["Custom"] : ["Custom", "Builtin"])

			tools := createTools(this, "Agent", rules ? "Rules" : "LLM", categories, !rules)

			for ignore, event in this.iEvents
				tools := concatenate(tools, event.createTools(categories))

			return tools
		}
		else
			return []
	}

	createConversationTools() {
		return createTools(this, "Conversation")
	}

	explainAgentReasoning(explanation) {
		this.AgentBooster.logExplanation(explanation)
	}

	explainConversationReasoning(explanation) {
		this.ConversationBooster.logExplanation(explanation)
	}

	createKnowledgeBase(facts := false) {
		local compiler := RuleCompiler()
		local includes := []
		local rules, productions, reductions, engine, knowledgeBase, ignore, compound, compoundColor

		rules := FileRead(getFileName(this.AssistantType . ".rules", kUserRulesDirectory, kRulesDirectory))

		productions := false
		reductions := false

		compiler.compileRules(rules, &productions, &reductions, &includes)

		if (this.ConversationBooster && this.ConversationBooster.Options["Actions"]) {
			rules := FileRead(getFileName("Conversation Actions.rules", kUserRulesDirectory, kRulesDirectory))

			compiler.compileRules(rules, &productions, &reductions, &includes)
		}

		if this.AgentBooster {
			rules := FileRead(getFileName("Agent Actions.rules", kUserRulesDirectory, kRulesDirectory))

			compiler.compileRules(rules, &productions, &reductions, &includes)

			this.createAgentEvents(&productions, &reductions, &includes)
		}

		loop Files, kUserRulesDirectory . "Extensions\" . this.AssistantType . "\*.rules" {
			rules := FileRead(A_LoopFilePath)

			compiler.compileRules(rules, &productions, &reductions, &includes)
		}

		engine := RuleEngine(productions, reductions, facts, includes)

		knowledgeBase := RaceAssistant.RaceKnowledgeBase(this, engine, engine.createFacts(), engine.createRules())

		for ignore, compound in SessionDatabase.getTyreCompounds(knowledgeBase.getValue("Session.Simulator")
															   , knowledgeBase.getValue("Session.Car")
															   , knowledgeBase.getValue("Session.Track")) {
			splitCompound(compound, &compound, &compoundColor := false)

			knowledgeBase.addRule(compiler.compileRule("availableTyreCompound(" . compound . "," . compoundColor . ")"))
		}

		if this.Debug[kDebugRules]
			this.dumpRules(knowledgeBase)

		return knowledgeBase
	}

	setDebug(option, enabled, *) {
		setDebugAsync() {
			local label := false

			if enabled
				this.iDebug := (this.iDebug | option)
			else if (this.Debug[option] == option)
				this.iDebug := (this.iDebug - option)

			switch option {
				case kDebugKnowledgeBase:
					label := translate("Debug KnowledgeBase")

					if (enabled && this.KnowledgeBase)
						this.dumpKnowledgeBase(this.KnowledgeBase)
				case kDebugRules:
					label := translate("Debug Rule System")

					if (enabled && this.KnowledgeBase)
						this.dumpRules(this.KnowledgeBase)
			}

			try {
				if label
					if enabled
						SupportMenu.Check(label)
					else
						SupportMenu.Uncheck(label)
			}
			catch Any as exception {
				logError(exception, false, false)
			}
		}

		Task.startTask(setDebugAsync)
	}

	toggleDebug(option, *) {
		this.setDebug(option, !this.Debug[option])
	}

	getSpeaker() {
		return this.VoiceManager.getSpeaker()
	}

	hasEnoughData(inform := true) {
		if (this.KnowledgeBase && this.EnoughData)
			return true
		else {
			if (inform && this.Speaker)
				this.getSpeaker().speakPhrase("Later")

			return false
		}
	}

	callPrepareSession(settings, data) {
		if (settings && !isObject(settings))
			settings := readMultiMap(settings)

		if (data && !isObject(data))
			data := readMultiMap(data)
		else if !data
			data := newMultiMap()

		this.prepareSession(&settings, &data)
	}

	prepareSession(&settings, &data, formationLap := true) {
		local simulator, simulatorName, session, driverForname, driverSurname, driverNickname, facts

		if (settings && !isObject(settings))
			settings := readMultiMap(settings)

		if (data && !isObject(data))
			data := readMultiMap(data)

		if (settings && (formationLap || !this.Settings || (this.Settings.Count = 0)))
			this.updateConfigurationValues({Settings: settings})

		settings := this.Settings

		simulator := getMultiMapValue(data, "Session Data", "Simulator", "Unknown")
		simulatorName := this.SettingsDatabase.getSimulatorName(simulator)

		switch getMultiMapValue(data, "Session Data", "Session", "Practice"), false {
			case "Practice":
				session := kSessionPractice
			case "Qualification":
				session := kSessionQualification
			case "Race":
				session := kSessionRace
			case "Time Trial":
				session := kSessionTimeTrial
			default:
				session := kSessionOther
		}

		driverForname := getMultiMapValue(data, "Stint Data", "DriverForname", this.DriverForname)
		driverSurname := getMultiMapValue(data, "Stint Data", "DriverSurname", "Doe")
		driverNickname := getMultiMapValue(data, "Stint Data", "DriverNickname", "JD")

		this.updateSessionValues({Simulator: simulatorName, Car: getMultiMapValue(data, "Session Data", "Car", "Unknown")
								, Track: getMultiMapValue(data, "Session Data", "Track", "Unknown")
								, Session: session, TeamSession: (getMultiMapValue(data, "Session Data", "Mode", "Solo") = "Team")
								, SessionTime: A_Now, Driver: driverForname, DriverFullName: driverName(driverForname, driverSurname, driverNickname)})
		this.updateDynamicValues({Prepared: true})

		lapTime := getMultiMapValue(data, "Stint Data", "LapLastTime", 0)

		if this.AdjustLapTime {
			settingsLapTime := (getDeprecatedValue(settings, "Session Settings", "Race Settings", "Lap.AvgTime", lapTime / 1000) * 1000)

			if (settingsLapTime && ((lapTime / settingsLapTime) > 1.2))
				lapTime := settingsLapTime
		}

		facts := this.createFacts(settings, data)

		this.updateSessionValues({Autonomy: getMultiMapValue(settings, "Assistant", "Assistant.Autonomy", "Custom")})

		this.initializeSessionFormat(facts, settings, data, lapTime)

		return facts
	}

	initializeSessionFormat(facts, settings, data, lapTime := 0, update := true) {
		local simulator := getMultiMapValue(data, "Session Data", "Simulator", "Unknown")
		local simulatorName := this.SettingsDatabase.getSimulatorName(simulator)
		local sessionFormat := getMultiMapValue(data, "Session Data", "SessionFormat", "Time")
		local additionalLaps := getMultiMapValue(data, "Session Data", "AdditionalLaps", 0)
		local sessionTimeRemaining := getDeprecatedValue(data, "Session Data", "Stint Data", "SessionTimeRemaining", 0)
		local sessionLapsRemaining := getDeprecatedValue(data, "Session Data", "Stint Data", "SessionLapsRemaining", 0)
		local dataDuration := Round((sessionTimeRemaining + lapTime) / 1000)
		local sessionMode := getMultiMapValue(data, "Session Data", "Mode", "Solo")
		local laps := sessionLapsRemaining
		local duration := dataDuration
		local settingsDuration

		if (sessionFormat = "Time") {
			if (lapTime > 0)
				laps := Round((dataDuration * 1000) / lapTime)
			else
				laps := 0
		}
		else if (dataDuration > 0)
			duration := dataDuration

		if facts {
			if isInstance(facts, KnowledgeBase) {
				if (facts.getValue("Session.Duration", 0) == 0)
					facts.setFact("Session.Duration", duration)

				if (facts.getValue("Session.Laps", 0) == 0)
					facts.setFact("Session.Laps", laps)

				facts.setFact("Session.Format", sessionFormat)
				facts.setFact("Session.AdditionalLaps", additionalLaps)

				facts.setFact("Session.Mode", sessionMode)
			}
			else {
				if (!facts.Has("Session.Duration") || (facts["Session.Duration"] == 0))
					facts["Session.Duration"] := duration

				if (!facts.Has("Session.Laps") || (facts["Session.Laps"] == 0))
					facts["Session.Laps"] := laps

				facts["Session.Format"] := sessionFormat
				facts["Session.AdditionalLaps"] := additionalLaps

				facts["Session.Mode"] := sessionMode
			}
		}

		if update
			this.updateSessionValues({TrackType: getMultiMapValue(settings, ("Simulator." . simulatorName), "Track.Type", "Circuit")
									, TrackLength: getMultiMapValue(data, "Track Data", "Length", 0)
									, SessionDuration: duration * 1000, SessionLaps: laps, TeamSession: (sessionMode = "Team")})
	}

	readSettings(simulator, car, track, &settings) {
		local mixedCompounds, tyreService

		if !isObject(settings)
			settings := readMultiMap(settings)

		this.Provider.supportsTyreManagement(&mixedCompounds)
		this.Provider.supportsPitstop( , &tyreService)

		return CaseInsensitiveMap("Session.Simulator", simulator
							, "Session.Car", car
							, "Session.Track", track
							, "Session.Settings.Assistant.Language", this.VoiceManager.Language
							, "Session.Settings.Tyre.Service", tyreService
							, "Session.Settings.Tyre.Management", mixedCompounds
							, "Session.Settings.Lap.Formation", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Lap.Formation", true)
						    , "Session.Settings.Lap.PostRace", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Lap.PostRace", true)
						    , "Session.Settings.Lap.AvgTime", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Lap.AvgTime", 0)
						    , "Session.Settings.Lap.PitstopWarning", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Lap.PitstopWarning", 5)
							, "Session.Settings.Fuel.AvgConsumption", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Fuel.AvgConsumption", 0)
							, "Session.Settings.Fuel.SafetyMargin", getDeprecatedValue(settings, "Session Settings", "Race Settings", "Fuel.SafetyMargin", 4))
	}

	callUpdateSettings(fileName) {
		this.updateSettings(readMultiMap(fileName), true)
	}

	updateSettings(settings, edit := false) {
		local knowledgeBase := this.KnowledgeBase
		local facts, key, value

		if knowledgeBase
			for key, value in this.readSettings(knowledgeBase.getValue("Session.Simulator"), knowledgeBase.getValue("Session.Car")
											  , knowledgeBase.getValue("Session.Track"), &settings)
				knowledgeBase.setFact(key, value)

		if edit
			this.updateSessionValues({Autonomy: getMultiMapValue(settings, "Assistant", "Assistant.Autonomy", "Custom")})

		this.updateSessionValues({Settings: settings})
	}

	confirmAction(action) {
		switch this.Autonomy, false {
			case "Yes", true:
				return false
			case "No", false:
				return true
			default:
				throw "Unhandled autonomy mode detected in RaceAssistant.confirmAction..."
		}
	}

	createFacts(settings, data) {
		local configuration := this.Configuration
		local simulator := getMultiMapValue(data, "Session Data", "Simulator", "Unknown")
		local car := getMultiMapValue(data, "Session Data", "Car", "Unknown")
		local track := getMultiMapValue(data, "Session Data", "Track", "Unknown")
		local simulatorName := this.SettingsDatabase.getSimulatorName(simulator)

		this.updateSessionValues({Simulator: this.SettingsDatabase.getSimulatorName(simulator), Car: car, Track: track})

		return combine(this.readSettings(simulator, car, track, &settings)
					 , CaseInsensitiveMap("Session.Type", this.Session
									, "Session.Mode", getMultiMapValue(data, "Session Data", "Mode", "Solo")
									, "Session.Track.Type", getMultiMapValue(settings, ("Simulator." . simulatorName), "Track.Type", "Circuit")
									, "Session.Track.Length", getMultiMapValue(data, "Track Data", "Length", 0)
									, "Session.Time.Remaining", getDeprecatedValue(data, "Session Data", "Stint Data", "SessionTimeRemaining", 0)
									, "Session.Lap.Remaining", getDeprecatedValue(data, "Session Data", "Stint Data", "SessionLapsRemaining", 0)
									, "Session.Settings.Lap.Time.Adjust", this.AdjustLapTime
									, "Session.Settings.Fuel.Max", getMultiMapValue(data, "Session Data", "FuelAmount", 0)
									, "Session.Settings.Lap.Learning.Laps", getMultiMapValue(configuration, this.AssistantType . " Analysis", simulatorName . ".LearningLaps", 2)
									, "Session.Settings.Lap.History.Considered", getMultiMapValue(configuration, this.AssistantType . " Analysis", simulatorName . ".ConsideredHistoryLaps", 5)
									, "Session.Settings.Lap.History.Damping", getMultiMapValue(configuration, this.AssistantType . " Analysis", simulatorName . ".HistoryLapsDamping", 0.2)))
	}

	callStartSession(settings, data) {
		if (settings && !isObject(settings))
			settings := readMultiMap(settings)

		if (data && !isObject(data))
			data := readMultiMap(data)

		this.startSession(settings, data)
	}

	startSession(settings, data) {
		throw "Virtual method RaceAssistant.startSession must be implemented in a subclass..."
	}

	finishSession(shutdown := true) {
		throw "Virtual method RaceAssistant.finishSession must be implemented in a subclass..."
	}

	pauseSession() {
	}

	resumeSession() {
	}

	restoreSessionState(settingsFile, stateFile) {
		local tries := 10

		static logTeamSession := getMultiMapValue(readMultiMap(getFileName("Core Settings.ini"
																		 , kUserConfigDirectory
																		 , kConfigDirectory))
												, "Debug", "LogTeamSession", false)

		restoreState() {
			local sessionState := false
			local sessionSettings := false

			if this.KnowledgeBase {
				if logTeamSession {
					logMessage(kLogWarn, "Restoring session state for " . this.AssistantType)

					if (!settingsFile || ((sessionSettings := readMultiMap(settingsFile)).Count = 0))
						logMessage(kLogCritical, "Session settings are empty for " . this.AssistantType)

					if (!stateFile || ((sessionState := readMultiMap(stateFile)).Count = 0))
						logMessage(kLogCritical, "Session state is empty for " . this.AssistantType)
				}

				if stateFile {
					if !sessionState
						sessionState := readMultiMap(stateFile)

					if !logTeamSession
						deleteFile(stateFile)

					this.loadSessionState(sessionState)
				}

				if settingsFile {
					if !sessionSettings
						sessionSettings := readMultiMap(settingsFile)

					if !logTeamSession
						deleteFile(settingsFile)

					this.loadSessionSettings(sessionSettings)
				}
			}
			else if (tries-- > 0)
				return Task.CurrentTask
		}

		if this.KnowledgeBase
			restoreState()
		else
			Task.startTask(restoreState, 20000)
	}

	createSessionState() {
		local savedKnowledgeBase := newMultiMap()

		setMultiMapValues(savedKnowledgeBase, "Session State", this.KnowledgeBase.Facts.Facts)

		return savedKnowledgeBase
	}

	createSessionSettings() {
		return this.Settings
	}

	loadSessionState(state) {
		local knowledgeBase := this.KnowledgeBase

		knowledgeBase.Facts.Facts := getMultiMapValues(state, "Session State")

		this.updateSessionValues({TrackType: knowledgeBase.getValue("Session.Track.Type")
								, TrackLength: knowledgeBase.getValue("Session.Track.Length")
								, SessionDuration: knowledgeBase.getValue("Session.Duration") * 1000
								, SessionLaps: knowledgeBase.getValue("Session.Laps")})
		this.updateDynamicValues({LastFuelAmount: 0, InitialFuelAmount: 0
								, LastEnergyAmount: 0, InitialEnergyAmount: 0, EnoughData: false})
	}

	loadSessionSettings(settings) {
		if !settings
			settings := newMultiMap()

		this.updateSettings(settings)
	}

	setFact(fact, value) {
		local knowledgeBase := this.KnowledgeBase

		if knowledgeBase
			knowledgeBase.setFact(fact, value)
	}

	prepareData(lapNumber, data) {
		if !this.KnowledgeBase
			this.startSession(this.Settings, data)

		return data
	}

	createSessionInfo(simulator, car, track, lapNumber, valid, data) {
		local knowledgeBase := this.KnowledgeBase
		local sessionInfo := newMultiMap()
		local tyreWear, brakeWear, duration, sessionTime, driverTime
		local mixedCompounds, tyreSet

		static sessionTypes

		if !isSet(sessionTypes) {
			sessionTypes := Map(kSessionPractice, "Practice", kSessionQualification, "Qualification"
							  , kSessionRace, "Race", kSessionTimeTrial, "Time Trial", kSessionOther, "Other")

			sessionTypes.Default := "Other"
		}

		if knowledgeBase {
			sessionTime := Round(getMultiMapValue(data, "Session Data", "SessionTimeRemaining", 0) / 1000)

			setMultiMapValue(sessionInfo, "Session", "Simulator", this.SettingsDatabase.getSimulatorName(simulator))
			setMultiMapValue(sessionInfo, "Session", "Car", this.SettingsDatabase.getCarName(simulator, car))
			setMultiMapValue(sessionInfo, "Session", "Track", this.SettingsDatabase.getTrackName(simulator, track))
			setMultiMapValue(sessionInfo, "Session", "Type", sessionTypes[this.Session])
			setMultiMapValue(sessionInfo, "Session", "Format", knowledgeBase.getValue("Session.Format", "Time"))
			setMultiMapValue(sessionInfo, "Session", "Laps", lapNumber)
			setMultiMapValue(sessionInfo, "Session", "Laps.Remaining", Ceil(knowledgeBase.getValue("Lap.Remaining.Session", 0)))
			setMultiMapValue(sessionInfo, "Session", "Time.Remaining", sessionTime)

			duration := getMultiMapValue(data, "Stint Data", "StartTime", false)

			if duration
				setMultiMapValue(sessionInfo, "Stint", "DriveTime", DateDiff(A_Now, duration, "Seconds"))

			setMultiMapValue(sessionInfo, "Stint", "Driver", driverName(getMultiMapValue(data, "Stint Data", "DriverForname", this.DriverForname)
																	  , getMultiMapValue(data, "Stint Data", "DriverSurname", "Doe")
																	  , getMultiMapValue(data, "Stint Data", "DriverNickname", "JD")))
			setMultiMapValue(sessionInfo, "Stint", "Position", knowledgeBase.getValue("Position", 0))
			setMultiMapValue(sessionInfo, "Stint", "Valid", valid)
			setMultiMapValue(sessionInfo, "Stint", "Fuel.AvgConsumption", Round(knowledgeBase.getValue("Lap." . lapNumber . ".Fuel.AvgConsumption", 0), 1))
			setMultiMapValue(sessionInfo, "Stint", "Fuel.Consumption", Round(knowledgeBase.getValue("Lap." . lapNumber . ".Fuel.Consumption", 0), 1))
			setMultiMapValue(sessionInfo, "Stint", "Fuel.Remaining", Round(getMultiMapValue(data, "Car Data", "FuelRemaining", 0), 1))
			setMultiMapValue(sessionInfo, "Stint", "Laps", (lapNumber > 0) ? (lapNumber - this.BaseLap + 1) : 0)
			setMultiMapValue(sessionInfo, "Stint", "Laps.Remaining.Fuel", Floor(knowledgeBase.getValue("Lap.Remaining.Fuel", 0)))
			setMultiMapValue(sessionInfo, "Stint", "Laps.Remaining.Stint", Floor(knowledgeBase.getValue("Lap.Remaining.Stint", 0)))

			if knowledgeBase.hasValue("Lap." . lapNumber . ".Energy.Consumption") {
				setMultiMapValue(sessionInfo, "Stint", "Energy.AvgConsumption", Round(knowledgeBase.getValue("Lap." . lapNumber . ".Energy.AvgConsumption", 0), 1))
				setMultiMapValue(sessionInfo, "Stint", "Energy.Consumption", Round(knowledgeBase.getValue("Lap." . lapNumber . ".Energy.Consumption"), 1))
				setMultiMapValue(sessionInfo, "Stint", "Energy.Remaining", Round(getMultiMapValue(data, "Car Data", "EnergyRemaining", 0), 1))
				setMultiMapValue(sessionInfo, "Stint", "Laps.Remaining.Energy", Floor(knowledgeBase.getValue("Lap.Remaining.Energy", 0)))
			}

			if (getMultiMapValue(data, "Session Data", "Mode", "Solo") = "Team")
				driverTime := Round(getMultiMapValue(data, "Stint Data", "DriverTimeRemaining") / 1000)
			else
				driverTime := sessionTime

			setMultiMapValue(sessionInfo, "Stint", "Time.Remaining.Stint", Min(driverTime, Round(getMultiMapValue(data, "Stint Data", "StintTimeRemaining") / 1000)))
			setMultiMapValue(sessionInfo, "Stint", "Time.Remaining.Driver", driverTime)

			setMultiMapValue(sessionInfo, "Stint", "Lap.Time.Last", Round(getMultiMapValue(data, "Stint Data", "LapLastTime", 0) / 1000, 1))
			setMultiMapValue(sessionInfo, "Stint", "Lap.Time.Best", Round(getMultiMapValue(data, "Stint Data", "LapBestTime", 0) / 1000, 1))

			setMultiMapValue(sessionInfo, "Weather", "Now", getMultiMapValue(data, "Weather Data", "Weather", "Dry"))
			setMultiMapValue(sessionInfo, "Weather", "10Min", getMultiMapValue(data, "Weather Data", "Weather10Min", "Dry"))
			setMultiMapValue(sessionInfo, "Weather", "30Min", getMultiMapValue(data, "Weather Data", "Weather30Min", "Dry"))
			setMultiMapValue(sessionInfo, "Weather", "Temperature", Round(getMultiMapValue(data, "Weather Data", "Temperature", 0), 1))

			setMultiMapValue(sessionInfo, "Track", "Temperature", Round(getMultiMapValue(data, "Track Data", "Temperature", 0), 1))
			setMultiMapValue(sessionInfo, "Track", "Grip", getMultiMapValue(data, "Track Data", "Grip", "Optimum"))

			if knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound", false)
				setMultiMapValue(sessionInfo, "Tyres", "Compound"
											, compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound")
													 , knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color")))
			else
				setMultiMapValue(sessionInfo, "Tyres", "Compound", "-")

			if this.Provider.supportsTyreManagement(&mixedCompounds, &tyreSet) {
				if (mixedCompounds = "Wheel") {
					for index, tyre in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]
						if knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . tyre, false)
							setMultiMapValue(sessionInfo, "Tyres", "Compound" . tyre
										   , compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . tyre)
													, knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color." . tyre)))
						else
							setMultiMapValue(sessionInfo, "Tyres", "Compound" . tyre, "-")
				}
				else if (mixedCompounds = "Axle")
					for index, axle in ["Front", "Rear"]
						if knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . axle, false)
							setMultiMapValue(sessionInfo, "Tyres", "Compound" . axle
										   , compound(knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound." . axle)
													, knowledgeBase.getValue("Lap." . lapNumber . ".Tyre.Compound.Color." . axle)))
						else
							setMultiMapValue(sessionInfo, "Tyres", "Compound" . axle, "-")

				if tyreSet {
					tyreSet := getMultiMapValue(data, "Car Data", "TyreSet", kUndefined)

					if (tyreSet != kUndefined)
						setMultiMapValue(sessionInfo, "Tyres", "Set", getMultiMapValue(data, "Car Data", "TyreSet"))
				}
			}

			setMultiMapValue(sessionInfo, "Tyres", "Pressures", getMultiMapValue(data, "Car Data", "TyrePressure", ""))
			setMultiMapValue(sessionInfo, "Tyres", "Pressures.Hot", getMultiMapValue(data, "Car Data", "TyrePressure", ""))
			setMultiMapValue(sessionInfo, "Tyres", "Temperatures", getMultiMapValue(data, "Car Data", "TyreTemperature", ""))

			tyreWear := getMultiMapValue(data, "Car Data", "TyreWear", "")

			if (tyreWear != "") {
				tyreWear := string2Values(",", tyreWear)

				setMultiMapValue(sessionInfo, "Tyres", "Wear", values2String(",", Round(tyreWear[1], 1), Round(tyreWear[2], 1)
																				, Round(tyreWear[3], 1), Round(tyreWear[4], 1)))
			}

			setMultiMapValue(sessionInfo, "Brakes", "Temperatures", getMultiMapValue(data, "Car Data", "BrakeTemperature", ""))

			brakeWear := getMultiMapValue(data, "Car Data", "BrakeWear", "")

			if (brakeWear != "") {
				brakeWear := string2Values(",", brakeWear)

				setMultiMapValue(sessionInfo, "Brakes", "Wear", values2String(",", Round(brakeWear[1], 2), Round(brakeWear[2], 2)
																				 , Round(brakeWear[3], 2), Round(brakeWear[4], 2)))
			}

			if hasMultiMapValue(data, "Car Data", "WaterTemperature")
				setMultiMapValue(sessionInfo, "Engine", "WaterTemperature", getMultiMapValue(data, "Car Data", "WaterTemperature"))

			if hasMultiMapValue(data, "Car Data", "OilTemperature")
				setMultiMapValue(sessionInfo, "Engine", "OilTemperature", getMultiMapValue(data, "Car Data", "OilTemperature"))
		}

		return sessionInfo
	}

	callStartLap(data) {
		local startTime := A_TickCount

		if !isObject(data)
			data := readMultiMap(data)

		this.startLap(&data)

		if isDebug()
			logMessage(kLogInfo, "Updating start lap for " . this.AssistantType . " took " . (A_TickCount - startTime) . " ms...")
	}

	startLap(&data) {
		if !this.KnowledgeBase
			this.addLap(0, &data)
		else
			this.updateLap(0, &data)
	}

	callAddLap(lapNumber, data) {
		local startTime := A_TickCount

		if this.KnowledgeBase {
			if !isObject(data)
				data := readMultiMap(data)

			this.addLap(lapNumber, &data)
		}

		if isDebug()
			logMessage(kLogInfo, "Adding lap for " . this.AssistantType . " took " . (A_TickCount - startTime) . " ms...")
	}

	addLap(lapNumber, &data, dump := true, lapValid := kUndefined, lapPenalty := kUndefined) {
		local knowledgeBase := this.KnowledgeBase
		local adjustedLapTime := false
		local started := (lapNumber > 0)
		local driverForname, driverSurname, driverNickname, tyreSet, airTemperature, trackTemperature, sessionTimeRemaining, driverTimeRemaining
		local weatherNow, weather10Min, weather30Min, lapTime, settingsLapTime, overallTime, values, result, baseLap, enoughData
		local fuelRemaining, avgFuelConsumption, tyrePressures, tyreTemperatures, tyreWear, brakeTemperatures, brakeWear, key, noBaseLap
		local sessionMode, mixedCompounds, tyreSet, index, tyre, axle, start

		if (knowledgeBase && (knowledgeBase.getValue("Lap", 0) == lapNumber))
			return false

		data := this.prepareData(lapNumber, data)

		knowledgeBase := this.KnowledgeBase

		sessionMode := getMultiMapValue(data, "Session Data", "Mode", "Solo")

		knowledgeBase.setFact("Session.Mode", sessionMode)

		knowledgeBase.setFact("Lap", lapNumber)
		knowledgeBase.setFact("Sector", getMultiMapValue(data, "Stint Data", "Sector", 0))

		if started {
			if !this.InitialFuelAmount
				baseLap := lapNumber
			else
				baseLap := this.BaseLap

			if (lapNumber > (this.LastLap + 1))
				enoughData := false
			else
				enoughData := (lapNumber > (baseLap + (this.LearningLaps - 1)))
		}
		else {
			baseLap := 0
			enoughData := false
		}

		this.iLastLap := lapNumber

		this.updateDynamicValues({EnoughData: enoughData, Data: data})

		if (!knowledgeBase.hasFact("Session.StartTime") && getMultiMapValue(data, "Session Data", "StartTime", false))
			knowledgeBase.addFact("Session.StartTime", getMultiMapValue(data, "Session Data", "StartTime"))

		sessionTimeRemaining := getDeprecatedValue(data, "Session Data", "Stint Data", "SessionTimeRemaining", 0)

		knowledgeBase.setFact("Session.Settings.Fuel.Max", getMultiMapValue(data, "Session Data", "FuelAmount", 0))

		knowledgeBase.setFact("Session.Time.Remaining", sessionTimeRemaining)
		knowledgeBase.setFact("Session.Lap.Remaining", getDeprecatedValue(data, "Session Data", "Stint Data", "SessionLapsRemaining", 0))

		driverForname := getMultiMapValue(data, "Stint Data", "DriverForname", this.DriverForname)
		driverSurname := getMultiMapValue(data, "Stint Data", "DriverSurname", "Doe")
		driverNickname := getMultiMapValue(data, "Stint Data", "DriverNickname", "JD")

		this.updateSessionValues({Driver: driverForname, DriverFullName: driverName(driverForname, driverSurname, driverNickname)
								, TeamSession: (sessionMode = "Team")})

		knowledgeBase.addFact("Lap." . lapNumber . ".Driver.Forname", driverForname)
		knowledgeBase.addFact("Lap." . lapNumber . ".Driver.Surname", driverSurname)
		knowledgeBase.addFact("Lap." . lapNumber . ".Driver.Nickname", driverNickname)

		knowledgeBase.setFact("Position", getMultiMapValue(data, "Stint Data", "Position", 0))

		knowledgeBase.setFact("Driver.Forname", driverForname)
		knowledgeBase.setFact("Driver.Surname", driverSurname)
		knowledgeBase.setFact("Driver.Nickname", driverNickname)

		knowledgeBase.addFact("Lap." . lapNumber . ".Map", getMultiMapValue(data, "Car Data", "Map", "n/a"))
		knowledgeBase.addFact("Lap." . lapNumber . ".TC", getMultiMapValue(data, "Car Data", "TC", "n/a"))
		knowledgeBase.addFact("Lap." . lapNumber . ".ABS", getMultiMapValue(data, "Car Data", "ABS", "n/a"))
		knowledgeBase.addFact("Lap." . lapNumber . ".BB", getMultiMapValue(data, "Car Data", "BB", "n/a"))

		knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound", getMultiMapValue(data, "Car Data", "TyreCompound", "Dry"))
		knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound.Color", getMultiMapValue(data, "Car Data", "TyreCompoundColor", "Black"))

		if this.Provider.supportsTyreManagement(&mixedCompounds, &tyreSet) {
			if (mixedCompounds = "Wheel") {
				for index, tyre in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"] {
					knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound." . tyre
										, getMultiMapValue(data, "Car Data", "TyreCompound" . tyre, "Dry"))
					knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound.Color." . tyre
										, getMultiMapValue(data, "Car Data", "TyreCompoundColor" . tyre, "Black"))
				}
			}
			else if (mixedCompounds = "Axle")
				for index, axle in ["Front", "Rear"] {
					knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound." . axle
										, getMultiMapValue(data, "Car Data", "TyreCompound" . axle, "Dry"))
					knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Compound.Color." . axle
										, getMultiMapValue(data, "Car Data", "TyreCompoundColor" . axle, "Black"))
				}

			if tyreSet {
				tyreSet := getMultiMapValue(data, "Car Data", "TyreSet", kUndefined)

				if (tyreSet != kUndefined)
					knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Set", tyreSet)
			}
		}

		if this.TeamSession
			driverTimeRemaining := getMultiMapValue(data, "Stint Data", "DriverTimeRemaining", sessionTimeRemaining)
		else
			driverTimeRemaining := sessionTimeRemaining

		knowledgeBase.setFact("Driver.Time.Remaining", driverTimeRemaining)
		knowledgeBase.setFact("Driver.Time.Stint.Remaining", getMultiMapValue(data, "Stint Data", "StintTimeRemaining", driverTimeRemaining))

		airTemperature := Round(getMultiMapValue(data, "Weather Data", "Temperature", 0))
		trackTemperature := Round(getMultiMapValue(data, "Track Data", "Temperature", 0))

		if (airTemperature = 0)
			airTemperature := Round(getMultiMapValue(data, "Car Data", "AirTemperature", 0))

		if (trackTemperature = 0)
			trackTemperature := Round(getMultiMapValue(data, "Car Data", "RoadTemperature", 0))

		knowledgeBase.setFact("InPitLane", getMultiMapValue(data, "Stint Data", "InPitLane", false))
		knowledgeBase.setFact("InPit", getMultiMapValue(data, "Stint Data", "InPit", false))

		weatherNow := getMultiMapValue(data, "Weather Data", "Weather", "Dry")
		weather10Min := getMultiMapValue(data, "Weather Data", "Weather10Min", "Dry")
		weather30Min := getMultiMapValue(data, "Weather Data", "Weather30Min", "Dry")

		if !this.Weather
			this.updateDynamicValues({Weather: weatherNow})

		knowledgeBase.setFact("Weather.Temperature.Air", airTemperature)
		knowledgeBase.setFact("Weather.Temperature", airTemperature)
		knowledgeBase.setFact("Weather.Temperature.Track", trackTemperature)
		knowledgeBase.setFact("Weather.Weather.Now", weatherNow)
		knowledgeBase.setFact("Weather.Weather.10Min", weather10Min)
		knowledgeBase.setFact("Weather.Weather.30Min", weather30Min)

		knowledgeBase.setFact("Track.Temperature", trackTemperature)
		knowledgeBase.setFact("Track.Grip", getMultiMapValue(data, "Track Data", "Grip", "Green"))

		lapTime := getMultiMapValue(data, "Stint Data", "LapLastTime", 0)

		if ((lapNumber <= 2) && this.AdjustLapTime) {
			settingsLapTime := (getDeprecatedValue(this.Settings, "Session Settings", "Race Settings", "Lap.AvgTime", lapTime / 1000) * 1000)

			if (settingsLapTime && ((lapTime / settingsLapTime) > 1.2)) {
				lapTime := settingsLapTime

				adjustedLapTime := true
			}
		}

		if (started && (lapNumber < 5))
			if ((knowledgeBase.getValue("Session.Duration", 0) == 0) || (knowledgeBase.getValue("Session.Laps", 0) == 0))
				this.initializeSessionFormat(knowledgeBase, this.Settings, data, lapTime)

		overallTime := ((lapNumber = 1) ? 0 : knowledgeBase.getValue("Lap." . (lapNumber - 1) . ".Time.End", 0))

		if (lapValid = kUndefined)
			lapValid := getMultiMapValue(data, "Stint Data", "LapValid", true)

		if (lapPenalty = kUndefined)
			lapPenalty := getMultiMapValue(data, "Stint Data", "Penalty", false)

		knowledgeBase.setFact("Lap.Valid", lapValid)
		knowledgeBase.setFact("Lap.Penalty", lapPenalty)
		knowledgeBase.setFact("Lap.Warnings", getMultiMapValue(data, "Stint Data", "Warnings", 0))

		key := ("Lap." . lapNumber . ".Valid")

		if ((knowledgeBase.getValue(key, kUndefined) == kUndefined) || (knowledgeBase.getValue(key, true) && !lapValid))
			knowledgeBase.setFact(key, lapValid)

		key := ("Lap." . lapNumber . ".Penalty")

		if ((knowledgeBase.getValue(key, kUndefined) == kUndefined) || (!knowledgeBase.getValue(key, false) && lapPenalty))
			knowledgeBase.setFact(key, lapPenalty)

		knowledgeBase.addFact("Lap." . lapNumber . ".Warnings", getMultiMapValue(data, "Stint Data", "Warnings", 0))

		knowledgeBase.addFact("Lap." . lapNumber . ".Time", lapTime)
		knowledgeBase.addFact("Lap." . lapNumber . ".Time.Start", overallTime)

		overallTime := (overallTime + lapTime)

		values := {OverallTime: overallTime}

		if (lapTime > 0) {
			if ((lapNumber > this.LearningLaps) && lapValid && !adjustedLapTime) {
				if (this.Weather != weatherNow) {
					values.Weather := weatherNow

					values.BestLapTime := 0
				}
				else
					values.BestLapTime := (this.BestLapTime = 0) ? lapTime : Min(this.BestLapTime, lapTime)
			}

			this.updateDynamicValues(values)
		}

		noBaseLap := !this.BaseLap

		knowledgeBase.addFact("Lap." . lapNumber . ".Time.End", overallTime)

		fuelRemaining := getMultiMapValue(data, "Car Data", "FuelRemaining", 0)

		knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.Remaining", Round(fuelRemaining, 2))

		if started
			if ((lapNumber < 5) && noBaseLap) {
				this.updateDynamicValues({BaseLap: lapNumber
										, LastFuelAmount: fuelRemaining, InitialFuelAmount: fuelRemaining, AvgFuelConsumption: 0})

				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.AvgConsumption", 0)
				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.Consumption", 0)
			}
			else if (!this.InitialFuelAmount || (fuelRemaining > this.LastFuelAmount)) {
				; This is the case after a pitstop
				this.updateDynamicValues({BaseLap: lapNumber
										, LastFuelAmount: fuelRemaining, InitialFuelAmount: fuelRemaining, AvgFuelConsumption: 0})

				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.AvgConsumption", knowledgeBase.getValue("Lap." . (lapNumber - 1) . ".Fuel.AvgConsumption", 0))
				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.Consumption", knowledgeBase.getValue("Lap." . (lapNumber - 1) . ".Fuel.Consumption", 0))
			}
			else {
				avgFuelConsumption := Round((this.InitialFuelAmount - fuelRemaining) / (lapNumber - baseLap), 2)

				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.AvgConsumption", avgFuelConsumption)
				knowledgeBase.addFact("Lap." . lapNumber . ".Fuel.Consumption", Round(this.LastFuelAmount - fuelRemaining, 2))

				this.updateDynamicValues({LastFuelAmount: fuelRemaining, AvgFuelConsumption: avgFuelConsumption})
			}

		energyRemaining := getMultiMapValue(data, "Car Data", "EnergyRemaining", kUndefined)

		if (energyRemaining != kUndefined) {
			knowledgeBase.addFact("Lap." . lapNumber . ".Energy.Remaining", Round(energyRemaining, 1))

			if started
				if ((lapNumber < 5) && noBaseLap) {
					this.updateDynamicValues({LastEnergyAmount: energyRemaining, InitialEnergyAmount: energyRemaining, AvgEnergyConsumption: 0})

					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.AvgConsumption", 0)
					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.Consumption", 0)
				}
				else if (!this.InitialEnergyAmount || (energyRemaining > this.LastEnergyAmount)) {
					; This is the case after a pitstop
					this.updateDynamicValues({LastEnergyAmount: energyRemaining, InitialEnergyAmount: energyRemaining, AvgEnergyConsumption: 0})

					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.AvgConsumption", knowledgeBase.getValue("Lap." . (lapNumber - 1) . ".Energy.AvgConsumption", 0))
					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.Consumption", knowledgeBase.getValue("Lap." . (lapNumber - 1) . ".Energy.Consumption", 0))
				}
				else {
					avgEnergyConsumption := Round((this.InitialEnergyAmount - energyRemaining) / (lapNumber - baseLap), 1)

					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.AvgConsumption", avgEnergyConsumption)
					knowledgeBase.addFact("Lap." . lapNumber . ".Energy.Consumption", Round(this.LastEnergyAmount - energyRemaining, 1))

					this.updateDynamicValues({LastEnergyAmount: energyRemaining, AvgEnergyConsumption: avgEnergyConsumption})
				}
		}

		tyrePressures := string2Values(",", getMultiMapValue(data, "Car Data", "TyrePressure", ""))

		if (tyrePressures.Length = 4) {
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Pressure.FL", Round(tyrePressures[1], 2))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Pressure.FR", Round(tyrePressures[2], 2))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Pressure.RL", Round(tyrePressures[3], 2))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Pressure.RR", Round(tyrePressures[4], 2))
		}

		tyreTemperatures := string2Values(",", getMultiMapValue(data, "Car Data", "TyreTemperature", ""))

		if (tyreTemperatures.Length = 4) {
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Temperature.FL", Round(tyreTemperatures[1], 1))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Temperature.FR", Round(tyreTemperatures[2], 1))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Temperature.RL", Round(tyreTemperatures[3], 1))
			knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Temperature.RR", Round(tyreTemperatures[4], 1))
		}

		tyreWear := getMultiMapValue(data, "Car Data", "TyreWear", "")

		if (tyreWear != "") {
			tyreWear := string2Values(",", tyreWear)

			if !exist(tyreWear, (w) => !isNumber(w)) {
				knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Wear.FL", Round(tyreWear[1], 1))
				knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Wear.FR", Round(tyreWear[2], 1))
				knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Wear.RL", Round(tyreWear[3], 1))
				knowledgeBase.addFact("Lap." . lapNumber . ".Tyre.Wear.RR", Round(tyreWear[4], 1))
			}
		}

		brakeTemperatures := string2Values(",", getMultiMapValue(data, "Car Data", "BrakeTemperature", ""))

		if ((brakeTemperatures.Length > 0) && !exist(brakeTemperatures, (t) => !isNumber(t))) {
			knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Temperature.FL", Round(brakeTemperatures[1] / 10) * 10)
			knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Temperature.FR", Round(brakeTemperatures[2] / 10) * 10)
			knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Temperature.RL", Round(brakeTemperatures[3] / 10) * 10)
			knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Temperature.RR", Round(brakeTemperatures[4] / 10) * 10)
		}

		brakeWear := getMultiMapValue(data, "Car Data", "BrakeWear", "")

		if (brakeWear != "") {
			brakeWear := string2Values(",", brakeWear)

			if !exist(brakeWear, (w) => !isNumber(w)) {
				knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Wear.FL", Round(brakeWear[1], 2))
				knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Wear.FR", Round(brakeWear[2], 2))
				knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Wear.RL", Round(brakeWear[3], 2))
				knowledgeBase.addFact("Lap." . lapNumber . ".Brake.Wear.RR", Round(brakeWear[4], 2))
			}
		}

		waterTemperature := getMultiMapValue(data, "Car Data", "WaterTemperature", kUndefined)

		if (waterTemperature != kUndefined)
			knowledgeBase.addFact("Lap." . lapNumber . ".Engine.Temperature.Water", waterTemperature)

		oilTemperature := getMultiMapValue(data, "Car Data", "OilTemperature", kUndefined)

		if (oilTemperature != kUndefined)
			knowledgeBase.addFact("Lap." . lapNumber . ".Engine.Temperature.Oil", oilTemperature)

		knowledgeBase.addFact("Lap." . lapNumber . ".Weather", weatherNow)
		knowledgeBase.addFact("Lap." . lapNumber . ".Weather.10Min", weather10Min)
		knowledgeBase.addFact("Lap." . lapNumber . ".Weather.30Min", weather30Min)
		knowledgeBase.addFact("Lap." . lapNumber . ".Grip", getMultiMapValue(data, "Track Data", "Grip", "Green"))
		knowledgeBase.addFact("Lap." . lapNumber . ".Temperature.Air", airTemperature)
		knowledgeBase.addFact("Lap." . lapNumber . ".Temperature.Track", trackTemperature)

		knowledgeBase.setFact("Update", true)

		if isDebug() {
			start := A_TickCount

			result := knowledgeBase.produce()

			logMessage(kLogWarn, "Add lap knowledge took " . (A_TickCount - start) . " ms...")
		}
		else
			result := knowledgeBase.produce()

		if (dump && this.Debug[kDebugKnowledgeBase])
			this.dumpKnowledgeBase(this.KnowledgeBase)

		if this.CollectSessionKnowledge
			Task.startTask((*) => this.saveSessionKnowledge(lapNumber), 1000, kLowPriority)

		return result
	}

	callUpdateLap(lapNumber, data) {
		local startTime := A_TickCount

		if this.KnowledgeBase {
			if !isObject(data)
				data := readMultiMap(data)

			this.updateLap(lapNumber, &data)
		}

		if isDebug()
			logMessage(kLogInfo, "Updating lap for " . this.AssistantType . " took " . (A_TickCount - startTime) . " ms...")
	}

	updateLap(lapNumber, &data, dump := true, lapValid := kUndefined, lapPenalty := kUndefined) {
		local knowledgeBase := this.KnowledgeBase
		local result, newValue, start

		data := this.prepareData(lapNumber, data)

		if (lapNumber > this.LastLap)
			this.updateDynamicValues({EnoughData: false, Data: data})
		else
			this.updateDynamicValues({Data: data})

		if (lapValid = kUndefined)
			lapValid := getMultiMapValue(data, "Stint Data", "LapValid", true)

		if (lapPenalty = kUndefined)
			lapPenalty := getMultiMapValue(data, "Stint Data", "Penalty", false)

		knowledgeBase.setFact("Sector", getMultiMapValue(data, "Stint Data", "Sector", 0))

		knowledgeBase.setFact("Session.Settings.Fuel.Max", getMultiMapValue(data, "Session Data", "FuelAmount", 0))

		knowledgeBase.setFact("Position", getMultiMapValue(data, "Stint Data", "Position", 0))

		knowledgeBase.setFact("Lap.Valid", lapValid)
		knowledgeBase.setFact("Lap.Penalty", lapPenalty)
		knowledgeBase.setFact("Lap.Warnings", getMultiMapValue(data, "Stint Data", "Warnings", 0))

		knowledgeBase.setFact("InPitLane", getMultiMapValue(data, "Stint Data", "InPitLane", false))
		knowledgeBase.setFact("InPit", getMultiMapValue(data, "Stint Data", "InPit", false))

		newValue := getMultiMapValue(data, "Car Data", "WaterTemperature", kUndefined)

		if isNumber(newValue)
			knowledgeBase.setFact("Lap." . lapNumber . ".Engine.Temperature.Water", Round(newValue, 1))

		newValue := getMultiMapValue(data, "Car Data", "OilTemperature", kUndefined)

		if isNumber(newValue)
			knowledgeBase.setFact("Lap." . lapNumber . ".Engine.Temperature.Oil", Round(newValue, 1))

		knowledgeBase.setFact("Update", true)

		if isDebug() {
			start := A_TickCount

			result := knowledgeBase.produce()

			logMessage(kLogWarn, "Update lap knowledge took " . (A_TickCount - start) . " ms...")
		}
		else
			result := knowledgeBase.produce()

		if (dump && this.Debug[kDebugKnowledgeBase])
			this.dumpKnowledgeBase(knowledgeBase)

		return result
	}

	performPitstop(lapNumber := false, optionsFile := false) {
		if !lapNumber
			lapNumber := this.KnowledgeBase.getValue("Lap")

		this.startPitstop(lapNumber)

		this.executePitstop(lapNumber)

		this.finishPitstop(lapNumber)

		this.updateDynamicValues({LastFuelAmount: 0, InitialFuelAmount: 0, LastEnergyAmount: 0, InitialEnergyAmount: 0, EnoughData: false})
	}

	startPitstop(lapNumber) {
		return true
	}

	executePitstop(lapNumber) {
		local knowledgeBase := this.KnowledgeBase

		if knowledgeBase {
			knowledgeBase.addFact("Pitstop.Lap", lapNumber)

			result := knowledgeBase.produce()

			if this.Debug[kDebugKnowledgeBase]
				this.dumpKnowledgeBase(knowledgeBase)

			return result
		}
		else
			return false
	}

	finishPitstop(lapNumber) {
		local settingsFile, stateFile

		if this.RemoteHandler {
			if isDebug()
				logMessage(kLogDebug, "Saving session state for " . this.AssistantType . "...")

			settingsFile := temporaryFileName(this.AssistantType, "settings")
			stateFile := temporaryFileName(this.AssistantType, "state")

			writeMultiMap(settingsFile, this.createSessionSettings())
			writeMultiMap(stateFile, this.createSessionState())

			this.RemoteHandler.saveSessionState(settingsFile, stateFile)
		}

		return true
	}

	saveSessionSettings() {
		local knowledgeBase, compound, settingsDB, simulator, car, track, weather, oldValue
		local loadSettings, lapTime, fileName, settings

		if this.hasEnoughData(false) {
			knowledgeBase := this.KnowledgeBase
			settingsDB := this.SettingsDatabase

			simulator := settingsDB.getSimulatorName(knowledgeBase.getValue("Session.Simulator"))
			car := knowledgeBase.getValue("Session.Car")
			track := knowledgeBase.getValue("Session.Track")
			weather := knowledgeBase.getValue("Weather.Weather.Now")

			oldValue := getMultiMapValue(this.Configuration, "Race Engineer Startup", simulator . ".LoadSettings", "Default")
			loadSettings := getMultiMapValue(this.Configuration, "Race Assistant Startup", simulator . ".LoadSettings", oldValue)

			lapTime := Round(this.BestLapTime / 1000)

			if ((loadSettings = "SettingsDatabase") || (loadSettings = "SetupDatabase")) {
				if (this.AvgFuelConsumption > 0)
					settingsDB.setSettingValue(simulator, car, track, "*", weather, "Session Settings", "Fuel.AvgConsumption", Round(this.AvgFuelConsumption, 2))

				settingsDB.setSettingValue(simulator, car, track, "*", "*", "Session Settings", "Fuel.Amount"
										 , Max(Round(knowledgeBase.getValue("Session.Settings.Fuel.Max"))
											 , settingsDB.getSettingValue(simulator, car, track, "*", "*", "Session Settings", "Fuel.Amount", 0)))

				if (lapTime > 10)
					settingsDB.setSettingValue(simulator, car, track, "*", weather, "Session Settings", "Lap.AvgTime", Round(lapTime, 1))
			}
			else {
				fileName := getFileName("Race.settings", kUserConfigDirectory)

				settings := readMultiMap(fileName)

				if (this.AvgFuelConsumption > 0)
					setMultiMapValue(settings, "Session Settings", "Fuel.AvgConsumption", Round(this.AvgFuelConsumption, 2))

				if (lapTime > 10)
					setMultiMapValue(settings, "Session Settings", "Lap.AvgTime", Round(lapTime, 1))

				writeMultiMap(fileName, settings)
			}
		}
	}

	savePitstops(lapNumber, pitstopState) {
		local fileName

		if this.RemoteHandler {
			fileName := temporaryFileName("Pitstops." . lapNumber, "state")

			writeMultiMap(fileName, pitstopState)

			this.RemoteHandler.savePitstopState(lapNumber, fileName)
		}
	}

	saveSessionInfo(simulator, car, track, lapNumber, sessionInfo) {
		local fileName

		if this.RemoteHandler {
			fileName := temporaryFileName("Session." . lapNumber, "info")

			writeMultiMap(fileName, sessionInfo)

			this.RemoteHandler.saveSessionInfo(lapNumber, fileName)
		}
	}

	createSessionKnowledge(lapNumber) {
		return false
	}

	saveSessionKnowledge(lapNumber) {
		local simulator := this.Simulator
		local car := this.Car
		local track := this.Track
		local info, laps, knowledge

		static startTime := false
		static lastLap := 0

		if this.TeamSession
			return

		if (lapNumber = "Finish") {
			if startTime {
				laps := this.KnowledgeBase.getValue("Lap", 0)

				if (laps >= 10) {
					info := {Simulator: SessionDatabase.getSimulatorName(simulator)
						   , Car: SessionDatabase.getCarName(simulator, car)
						   , Track: SessionDatabase.getTrackName(simulator, track)
						   , Laps: laps, Started: startTime, Finished: A_Now}

					FileAppend(JSON.print(info, "  "), kTempDirectory . this.AssistantType . "\Sessions\" . startTime . "\Session.json")

					createDirectory(kUserHomeDirectory . "Diagnostics\Sessions\" . startTime)

					FileCopy(kTempDirectory . this.AssistantType . "\Sessions\" . startTime . "\*.*", kUserHomeDirectory . "Diagnostics\Sessions\" . startTime, 1)

					startTime := false
					lastLap := 0
				}
			}
		}
		else if (lapNumber = (lastLap + 1)) {
			if (lapNumber == 1) {
				startTime := this.KnowledgeBase.getValue("Session.StartTime", false)

				if !startTime
					return

				createDirectory(kTempDirectory . this.AssistantType . "\Sessions\" . startTime)
			}

			if FileExist(kTempDirectory . this.AssistantType . "\Sessions\" . startTime) {
				knowledge := this.createSessionKnowledge(lapNumber)

				if (knowledge && ((isInstance(knowledge, Map) ? knowledge.Count : knowledge.Length) > 0))
					FileAppend(JSON.print(knowledge, "  "), kTempDirectory . this.AssistantType . "\Sessions\" . startTime . "\" . this.AssistantType . " Lap " . lapNumber . ".json")

				lastLap += 1
			}
		}
	}

	dumpKnowledgeBase(knowledgeBase) {
		knowledgeBase.dumpFacts()
	}

	dumpRules(knowledgeBase) {
		knowledgeBase.dumpRules()
	}
}

class GridRaceAssistant extends RaceAssistant {
	iOverallGridPosition := false
	iClassGridPosition := false

	iPitstops := CaseInsensitiveMap()
	iLastPitstopUpdate := false

	iNormalizedRunnings := []
	iHasNormalizedRunnings := false

	class Pitstop {
		iID := false

		iTime := false
		iLap := 0
		iDuration := 0

		ID {
			Get {
				return this.iID
			}
		}

		Time {
			Get {
				return this.iTime
			}
		}

		Lap {
			Get {
				return this.iLap
			}
		}

		Duration {
			Get {
				return this.iDuration
			}

			Set {
				return (this.iDuration := value)
			}
		}

		__New(id, time, lap, duration := 0) {
			this.iID := id
			this.iTime := time
			this.iLap := lap
			this.iDuration := duration
		}
	}

	Knowledge {
		Get {
			static knowledge := concatenate(super.Knowledge, ["Positions", "Standings"])

			return knowledge
		}
	}

	Pitstops[id?] {
		Get {
			if isSet(id) {
				if !this.iPitstops.Has(id)
					this.iPitstops[id] := []

				return this.iPitstops[id]
			}
			else
				return this.iPitstops
		}
	}

	MultiClass[data := false] {
		Get {
			static knowledgeBase := false
			static multiClass := false

			if (!knowledgeBase || (knowledgeBase != this.KnowledgeBase)) {
				knowledgaBase := this.KnowledgeBase

				multiClass := (this.getClasses(data).Length > 1)
			}

			return multiClass
		}
	}

	GridPosition[type := "Overall"] {
		Get {
			return ((type = "Overall") ? this.iOverallGridPosition : this.iClassGridPosition)
		}
	}

	updateSessionValues(values) {
		super.updateSessionValues(values)

		if values.HasProp("TrackLength")
			this.initializeNormalizedRunnings()

		if (values.HasProp("Session") && (values.Session == kSessionFinished)) {
			this.iPitstops := CaseInsensitiveMap()
			this.iLastPitstopUpdate := false
		}
	}

	handleVoiceCommand(grammar, words) {
		switch grammar, false {
			case "Position":
				this.positionRecognized(words)
			case "LapTime":
				this.lapTimeRecognized(words)
			case "LapTimes":
				this.lapTimesRecognized(words)
			case "ActiveCars":
				this.activeCarsRecognized(words)
			case "GapToAhead", "GapToFront":
				this.gapToAheadRecognized(words)
			case "GapToBehind":
				this.gapToBehindRecognized(words)
			case "GapToLeader":
				this.gapToLeaderRecognized(words)
			case "GapToFocus":
				this.gapToFocusRecognized(words)
			case "LapTimeFocus":
				this.lapTimeFocusRecognized(words)
			case "LapTimePosition":
				this.lapTimePositionRecognized(words)
			case "DriverNameAhead":
				this.driverNameAheadRecognized(words)
			case "DriverNameBehind":
				this.driverNameBehindRecognized(words)
			case "CarClassAhead":
				this.carClassAheadRecognized(words)
			case "CarClassBehind":
				this.carClassBehindRecognized(words)
			case "CarCupAhead":
				this.carCupAheadRecognized(words)
			case "CarCupBehind":
				this.carCupBehindRecognized(words)
			case "FocusPitstops":
				this.focusPitstopsRecognized(words)
			default:
				super.handleVoiceCommand(grammar, words)
		}
	}

	getData(type, topic, item) {
		local knowledgeBase := this.KnowledgeBase
		local ignore, car, carData, standings
		local cars, classes, drivers, nrs, classPositions, laps, times

		getCar(car) {
			try {
				return {Nr: this.getNr(car)
					  , Car: SessionDatabase.getCarName(this.Simulator, this.Car)
					  , Driver: this.getDriver(car)
					  , Class: this.getClass(car)
					  , OverallPosition: this.getPosition(car, "Overall")
					  , ClassPosition: this.getPosition(car, "Class")
					  , Laps: knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))
					  , LapTime: Round(knowledgeBase.getValue("Car." . car . ".Time", 0) / 1000, 1)}
			}
			catch Any as exception {
				return false
			}
		}

		if (knowledgeBase && (topic = "Standings")) {
			switch item, false {
				case "Position":
					return Values(this.getPosition(), this.getPosition(false, "Class"))
				case "Standings":
					standings := []
					cars := []
					classes := []
					drivers := []
					nrs := []
					classPositions := []
					laps := []
					times := []

					for ignore, car in this.getCars() {
						carData := getCar(car)

						if carData
							standings.Push(carData)
					}

					for ignore, car in bubbleSort(&standings, (c1, c2) => c1.OverallPosition > c2.OverallPosition) {
						nrs.Push(car.Nr)
						cars.Push(car.Car)
						drivers.Push(car.Driver)
						classes.Push(car.Class)
						classPositions.Push(car.ClassPosition)
						laps.Push(car.Laps)
						times.Push(car.Time)
					}

					return Values(nrs, cars, drivers, classes, classPositions, laps, times)
				default:
					return super.getData(type, topic, item)
			}
		}
		else
			return super.getData(type, topic, item)
	}

	getKnowledge(type, options := false) {
		local knowledgeBase := this.KnowledgeBase
		local knowledge := super.getKnowledge(type, options)
		local driver := (knowledgeBase ? knowledgeBase.getValue("Driver.Car", false) : false)
		local standingsData := CaseInsensitiveDefaultMap()
		local standings := []
		local lengthUnit := ((type != "Agent") ? (A_Space . getUnit("Length")) : " Meters")
		local volumeUnit := ((type != "Agent") ? (A_Space . getUnit("Volume")) : " Liters")
		local keys, ignore, car, carData, sectorTimes
		local positions, position, classPosition, car, fuelRemaining

		convert(unit, value, arguments*) {
			if (type != "Agent")
				return convertUnit(unit, value, arguments*)
			else
				return value
		}

		getCar(car, type?) {
			local carID, carData, numPitstops, ignore, position, found, tyreCompound

			try {
				carID := knowledgeBase.getValue("Car." . car . ".ID")
				numPitstops := this.Pitstops[carID].Length

				carData := Map("Nr", this.getNr(car)
							 , "DriverName", driverName(knowledgeBase.getValue("Car." . car . ".Driver.Forname")
													  , knowledgeBase.getValue("Car." . car . ".Driver.Surname")
													  , knowledgeBase.getValue("Car." . car . ".Driver.Nickname"))
							 , "Class", this.getClass(car)
							 , "Laps", knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))
							 , "OverallPosition", this.getPosition(car, "Overall")
							 , "ClassPosition", this.getPosition(car, "Class")
							 , "DistanceIntoTrack", (Round(convert("Length", (this.getRunning(car) * this.TrackLength)), 1) . lengthUnit)
							 , "LapTime", (Round(knowledgeBase.getValue("Car." . car . ".Time", 0) / 1000, 1) . " Seconds")
							 , "NumPitstops", numPitstops
							 , "LastPitstop", ((numPitstops > 0) ? ("Lap " . this.Pitstops[carID][numPitstops].Lap) : kNull)
							 , "InPit", (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false)) ? kTrue : kFalse)

				fuelRemaining := knowledgeBase.getValue("Car." . car . ".FuelRemaining", false)

				if fuelRemaining
					carData["RemainingFuel"] := (convert("Volume", fuelRemaining) . volumeUnit)

				found := false

				for ignore, position in ["FrontLeft", "FrontRight", "RearLeft", "RearRight", "Front", "Rear"] {
					tyreCompound := knowledgeBase.getValue("Car." . car . ".TyreCompound" . position, kUndefined)

					if (tyreCompound != kUndefined) {
						carData["TyreCompound" . position] := tyreCompound

						found := true
					}
				}

				if !found {
					tyreCompound := knowledgeBase.getValue("Car." . car . ".TyreCompound", kUndefined)

					if (tyreCompound != kUndefined)
						carData["TyreCompound"] := tyreCompound
				}

				if isSet(type)
					carData["Delta"] := (Round(knowledgeBase.getValue("Position.Standings.Class." . type . ".Delta", 0) / 1000, 1) . " Seconds")
				else
					carData["Delta"] := (Round(this.getDelta(car) / 1000, 1) . " Seconds")

				return carData
			}
			catch Any as exception {
				return false
			}
		}

		if knowledgeBase {
			position := this.getPosition()
			classPosition := (this.MultiClass ? this.getPosition(false, "Class") : position)

			if this.activeTopic(options, "Stint") {
				knowledge["Stint"]["OverallPosition"] := position
				knowledge["Stint"]["ClassPosition"] := classPosition
			}

			if this.activeTopic(options, "Positions")
				try {
					positions := Map("OverallPosition", position, "ClassPosition", classPosition)

					knowledge["Positions"] := positions

					if (classPosition != 1) {
						car := knowledgeBase.getValue("Position.Standings.Class.Leader.Car", 0)

						if (car && (car := getCar(car, "Leader")))
							positions["Leader"] := car

						car := knowledgeBase.getValue("Position.Standings.Class.Ahead.Car", false)

						if (car && (car := getCar(car, "Ahead")))
							positions["Ahead"] := car
					}

					if (this.getPosition(false, "Class") != this.getCars("Class").Length) {
						car := knowledgeBase.getValue("Position.Standings.Class.Behind.Car")

						if (car && (car := getCar(car, "Behind")))
							positions["Behind"] := car
					}
				}
				catch Any as exception {
					logError(exception, true)
				}
		}

		if (this.activeTopic(options, "Standings") && driver)
			try {
				for ignore, car in this.getCars() {
					/*
					sectorTimes := this.getSectorTimes(car)

					if sectorTimes {
						sectorTimes := sectorTimes.Clone()

						loop sectorTimes.Length
							sectorTimes[A_Index] := Round(sectorTimes[A_Index] / 1000, 1)
					}
					else
						sectorTimes := false
					*/

					carData := getCar(car)

					if carData
						standingsData[carData["OverallPosition"]] := carData
				}

				loop standingsData.Count
					if standingsData.Has(A_Index)
						standings.Push(standingsData[A_Index])

				knowledge["Standings"] := standings
			}
			catch Any as exception {
				logError(exception, true)
			}

		return knowledge
	}

	requestInformation(category, arguments*) {
		switch category, false {
			case "Position":
				this.positionRecognized([])
			case "LapTime":
				this.lapTimeRecognized([])
			case "LapTimes":
				this.lapTimesRecognized([])
			case "ActiveCars":
				this.activeCarsRecognized([])
			case "GapToAheadStandings", "GapToFrontStandings":
				this.gapToAheadRecognized([])
			case "GapToAheadTrack", "GapToFrontTrack":
				this.gapToAheadRecognized(Array(this.getSpeaker().Fragments["Car"]))
			case "GapToAhead", "GapToAhead":
				this.gapToAheadRecognized(inList(arguments, "Track") ? Array(this.getSpeaker().Fragments["Car"]) : [])
			case "GapToBehindStandings":
				this.gapToBehindRecognized([])
			case "GapToBehindTrack":
				this.gapToBehindRecognized(Array(this.getSpeaker().Fragments["Car"]))
			case "GapToBehind":
				this.gapToBehindRecognized(inList(arguments, "Track") ? Array(this.getSpeaker().Fragments["Car"]) : [])
			case "GapToLeader":
				this.gapToLeaderRecognized([])
			case "DriverNameAhead":
				this.driverNameAheadRecognized([])
			case "DriverNameBehind":
				this.driverNameBehindRecognized([])
			case "CarClassAhead":
				this.carClassAheadRecognized([])
			case "CarClassBehind":
				this.carClassBehindRecognized([])
			case "CarCupAhead":
				this.carCupAheadRecognized([])
			case "CarCupBehind":
				this.carCupBehindRecognized([])
			default:
				super.requestInformation(category, arguments*)
		}
	}

	positionRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker, position, classPosition

		if !this.hasEnoughData()
			return

		speaker := this.getSpeaker()
		position := this.getPosition()

		if (position == 0)
			speaker.speakPhrase("Later")
		else {
			speaker.beginTalk()

			try {
				if this.MultiClass {
					classPosition := this.getPosition(false, "Class")

					if (position != classPosition) {
						speaker.speakPhrase("PositionClass", {positionOverall: position, positionClass: classPosition})

						position := classPosition
					}
					else
						speaker.speakPhrase("Position", {position: position})
				}
				else
					speaker.speakPhrase("Position", {position: position})

				if (position <= 3)
					speaker.speakPhrase("Great")
			}
			finally {
				speaker.endTalk()
			}
		}
	}

	lapTimeRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local lap := knowledgeBase.getValue("Lap", 0)
		local lapTime, minute, seconds

		if !this.hasEnoughData()
			return

		if ((lap == 0) || (car == kUndefined) || (car == 0))
			speaker.speakPhrase("Later")
		else {
			lapTime := (knowledgeBase.getValue("Car." . car . ".Time") / 1000)

			minute := Floor(lapTime / 60)
			seconds := (lapTime - (minute * 60))

			speaker.speakPhrase("LapTime", {time: speaker.number2Speech(lapTime, 1), minute: minute, seconds: speaker.number2Speech(seconds, 1)})
		}
	}

	lapTimesRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car, lap, position, cars, driverLapTime, speaker, minute, seconds

		reportLapTime(phrase, driverLapTime, car) {
			local lapTime := knowledgeBase.getValue("Car." . car . ".Time", false)
			local fragments, minute, seconds, delta

			if lapTime {
				lapTime /= 1000

				fragments := speaker.Fragments

				minute := Floor(lapTime / 60)
				seconds := (lapTime - (minute * 60))

				speaker.beginTalk()

				try {
					speaker.speakPhrase(phrase, {time: speaker.number2Speech(lapTime, 1), minute: minute, seconds: speaker.number2Speech(seconds, 1)
											   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
											   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

					delta := (driverLapTime - lapTime)

					if ((Abs(delta) > 0.5) && (Abs(delta) < 5))
						speaker.speakPhrase("LapTimeDelta", {delta: speaker.number2Speech(Abs(delta), 1)
														   , difference: (delta > 0) ? fragments["Faster"] : fragments["Slower"]})
				}
				finally {
					speaker.endTalk()
				}
			}
		}

		if !this.hasEnoughData()
			return

		car := knowledgeBase.getValue("Driver.Car", kUndefined)
		lap := knowledgeBase.getValue("Lap", 0)
		position := this.getPosition(false, "Class")
		cars := knowledgeBase.getValue("Car.Count")

		if ((lap == 0) || (car == kUndefined) || (car == 0))
			speaker.speakPhrase("Later")
		else {
			driverLapTime := (knowledgeBase.getValue("Car." . car . ".Time") / 1000)

			speaker.beginTalk()

			try {
				minute := Floor(driverLapTime / 60)
				seconds := (driverLapTime - (minute * 60))

				speaker.speakPhrase("LapTime", {time: speaker.number2Speech(driverLapTime, 1), minute: minute, seconds: speaker.number2Speech(seconds, 1)})
			}
			finally {
				speaker.endTalk()
			}

			if (position > 2)
				reportLapTime("LapTimeFront", driverLapTime, knowledgeBase.getValue("Position.Standings.Class.Ahead.Car", 0))

			if (position < cars)
				reportLapTime("LapTimeBehind", driverLapTime, knowledgeBase.getValue("Position.Standings.Class.Behind.Car", 0))

			if (position > 1)
				reportLapTime("LapTimeLeader", driverLapTime, knowledgeBase.getValue("Position.Standings.Class.Leader.Car", 0))
		}
	}

	activeCarsRecognized(words) {
		local car

		if !this.KnowledgeBase
			this.getSpeaker().speakPhrase("Later")
		else {
			car := this.KnowledgeBase.getValue("Driver.Car", kUndefined)

			if ((car == kUndefined) || (car == 0))
				this.getSpeaker().speakPhrase("Later")
			else if this.MultiClass
				this.getSpeaker().speakPhrase("ActiveCarsClass", {overallCars: this.getCars().Length, classCars: this.getCars("Class").Length})
			else
				this.getSpeaker().speakPhrase("ActiveCars", {cars: this.getCars().Length})
		}
	}

	gapToAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase

		if !this.hasEnoughData()
			return

		if inList(words, this.getSpeaker().Fragments["Car"])
			this.trackGapToAheadRecognized(words)
		else
			this.standingsGapToAheadRecognized(words)
	}

	trackGapToAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined)
		local delta := Abs(knowledgeBase.getValue("Position.Track.Ahead.Delta", 0))
		local lap, driverLap, otherLap

		if (car = kUndefined)
			speaker.speakPhrase("NoTrackGap")
		else if ((knowledgeBase.getValue("Car." . car . ".Laps", 0) > 0) && (delta != 0)) {
			if (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))
				speaker.speakPhrase("AheadCarInPit")
			else {
				speaker.beginTalk()

				try {
					speaker.speakPhrase("TrackGapToAhead", {delta: speaker.number2Speech(delta / 1000, 1)
														  , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
														  , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

					lap := knowledgeBase.getValue("Lap")
					driverLap := Floor(knowledgeBase.getValue("Standings.Lap." . lap . ".Car." . knowledgeBase.getValue("Driver.Car") . ".Laps"))
					otherLap := Floor(knowledgeBase.getValue("Standings.Lap." . lap . ".Car." . knowledgeBase.getValue("Position.Track.Ahead.Car") . ".Laps"))

					if (driverLap != otherLap)
					  speaker.speakPhrase("NotTheSameLap")
				}
				finally {
					speaker.endTalk()
				}
			}
		}
		else
			speaker.speakPhrase("NoTrackGap")
	}

	standingsGapToAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local speaker := this.getSpeaker()
		local delta, lap, laps, inPit, speaker

		if ((car == kUndefined) || (car == 0))
			speaker.speakPhrase("Later")
		else if (this.getPosition(false, "Class") = 1)
			speaker.speakPhrase("NoGapToAhead")
		else {
			speaker.beginTalk()

			try {
				lap := knowledgeBase.getValue("Lap")
				delta := Abs(knowledgeBase.getValue("Position.Standings.Class.Ahead.Delta", 0) / 1000)
				car := knowledgeBase.getValue("Position.Standings.Class.Ahead.Car", kUndefined)
				inPit := (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))
				laps := knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))

				if isDebug() {
					logMessage(kLogWarn, "SA Lap: " . lap . " Car: " . car . " Laps: " . laps . " Delta: " . delta . " Pit: " . inPit
									   . " Driver: " . knowledgeBase.getValue("Car." . car . ".Driver.Forname")
									   . " Car: " . knowledgeBase.getValue("Car." . car . ".Car")
									   . " Position: " . knowledgeBase.getValue("Car." . car . ".Position"))

					this.dumpKnowledgeBase(knowledgeBase)
				}

				if ((car = kUndefined) || (laps == 0) || (delta == 0)) {
					speaker.speakPhrase("NoTrackGap")

					return
				}
				else if inPit { ; (inPit && (Abs(delta) < 30)) {
					speaker.speakPhrase("AheadCarInPit")

					return
				}
				else {
					if ((laps > lap) && (Abs(delta) > (knowledgeBase.getValue("Lap." . lap . ".Time") / 1000)))
						speaker.speakPhrase("StandingsAheadLapped", {forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
																   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})
					else
						speaker.speakPhrase("StandingsGapToAhead", {delta: speaker.number2Speech(delta, 1)
																  , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
																  , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

					if inPit
						speaker.speakPhrase("GapCarInPit")
				}
			}
			finally {
				speaker.endTalk()
			}
		}
	}

	gapToBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase

		if !this.hasEnoughData()
			return

		if inList(words, this.getSpeaker().Fragments["Car"])
			this.trackGapToBehindRecognized(words)
		else
			this.standingsGapToBehindRecognized(words)
	}

	trackGapToBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined)
		local delta := Abs(knowledgeBase.getValue("Position.Track.Behind.Delta", 0))
		local lap, driverLap, otherLap

		if (car = kUndefined)
			speaker.speakPhrase("NoTrackGap")
		else if ((knowledgeBase.getValue("Car." . car . ".Laps", 0) > 0) && (delta != 0)) {
			if (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))
				speaker.speakPhrase("BehindCarInPit")
			else {
				speaker.beginTalk()

				try {
					speaker.speakPhrase("TrackGapToBehind", {delta: speaker.number2Speech(delta / 1000, 1)
														   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
														   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

					lap := knowledgeBase.getValue("Lap")
					driverLap := Floor(knowledgeBase.getValue("Standings.Lap." . lap . ".Car." . knowledgeBase.getValue("Driver.Car") . ".Laps"))
					otherLap := Floor(knowledgeBase.getValue("Standings.Lap." . lap . ".Car." . knowledgeBase.getValue("Position.Track.Behind.Car") . ".Laps"))

					if (driverLap != otherLap)
					  speaker.speakPhrase("NotTheSameLap")
				}
				finally {
					speaker.endTalk()
				}
			}
		}
		else
			speaker.speakPhrase("NoTrackGap")
	}

	standingsGapToBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local delta, speaker, driver, inPit, lap, laps, lapped

		if ((car == kUndefined) || (car == 0))
			speaker.speakPhrase("Later")
		else if (this.getPosition(false, "Class") = this.getCars("Class").Length)
			speaker.speakPhrase("NoGapToBehind")
		else {
			speaker.beginTalk()

			try {
				lap := knowledgeBase.getValue("Lap")
				delta := Abs(knowledgeBase.getValue("Position.Standings.Class.Behind.Delta", 0) / 1000)
				car := knowledgeBase.getValue("Position.Standings.Class.Behind.Car", kUndefined)
				inPit := (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))
				laps := knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))
				lapped := false

				if isDebug() {
					logMessage(kLogWarn, "SB Lap: " . lap . " Car: " . car . " Laps: " . laps . " Delta: " . delta . " Pit: " . inPit
									   . " Driver: " . knowledgeBase.getValue("Car." . car . ".Driver.Forname")
									   . " Car: " . knowledgeBase.getValue("Car." . car . ".Car")
									   . " Position: " . knowledgeBase.getValue("Car." . car . ".Position"))

					this.dumpKnowledgeBase(knowledgeBase)
				}

				if ((car = kUndefined) || (laps == 0) || (delta == 0)) {
					speaker.speakPhrase("NoTrackGap")

					return
				}
				else if inpit { ; (inPit && (Abs(delta) < 30)) {
					speaker.speakPhrase("BehindCarInPit")

					return
				}
				else {
					if ((laps < lap) && (Abs(delta) > (knowledgeBase.getValue("Lap." . lap . ".Time") / 1000))) {
						speaker.speakPhrase("StandingsBehindLapped", {forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
																	, surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

						lapped := true
					}
					else
						speaker.speakPhrase("StandingsGapToBehind", {delta: speaker.number2Speech(delta, 1)
																   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
																   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

					if (!lapped && inPit)
						speaker.speakPhrase("GapCarInPit")
				}
			}
			finally {
				speaker.endTalk()
			}
		}
	}

	gapToLeaderRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local delta

		if !this.hasEnoughData()
			return

		if ((car == kUndefined) || (car == 0))
			speaker.speakPhrase("Later")
		else if (this.getPosition(false, "Class") = 1)
			speaker.speakPhrase("NoGapToAhead")
		else {
			delta := Abs(knowledgeBase.getValue("Position.Standings.Class.Leader.Delta", 0) / 1000)

			speaker.speakPhrase("GapToLeader", {delta: speaker.number2Speech(delta, 1)
											  , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
											  , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})
		}
	}

	getNumber(words) {
		local numbers := []
		local ignore, candidate, fragment, number

		for ignore, candidate in words {
			if (InStr(candidate, "#") == 1)
				candidate := SubStr(candidate, 2)

			if this.isInteger(candidate, &candidate)
				numbers.Push(candidate)
			else if (numbers.Length > 0)
				break
		}

		if (numbers.Length > 0) {
			number := ""

			for ignore, fragment in numbers
				number .= fragment

			return Integer(number)
		}
		else
			return kUndefined
	}

	getCarNumber(words, &number) {
		local knowledgeBase := this.KnowledgeBase
		local car := false
		local ignore, candidate

		number := this.getNumber(words)

		if (number = kUndefined)
			number := false
		else
			for ignore, candidate in this.getCars()
				if (knowledgeBase.getValue("Car." . candidate . ".Nr", "-") = number) {
					car := candidate

					break
				}

		return car
	}

	getCarIndicatorFragment(speaker, number, position) {
		if number
			return substituteVariables(speaker.Fragments["CarNumber"], {number: number})
		else if position
			return substituteVariables(speaker.Fragments["CarPosition"], {position: position})
		else
			return ""
	}

	gapToFocusRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local number, delta, inPit, lapped, lap, laps

		if !this.hasEnoughData()
			return

		if ((car == kUndefined) || (car == 0))
			this.getSpeaker().speakPhrase("Later")
		else {
			car := this.getCarNumber(words, &number)

			if car {
				speaker.beginTalk()

				try {
					lap := knowledgeBase.getValue("Lap")
					delta := (this.getDelta(car) / 1000)
					inPit := (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))
					laps := knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))
					lapped := false

					if ((delta == 0) || inpit) { ; (inPit && (Abs(delta) < 30))) {
						speaker.speakPhrase(inPit ? "CarInPit" : "NoTrackGap")

						return
					}
					else {
						if ((laps < lap) && (Abs(delta) > (knowledgeBase.getValue("Lap." . lap . ".Time") / 1000))) {
							speaker.speakPhrase((delta < 0) ? "FocusBehindLapped" : "FocusAheadLapped"
											  , {indicator: this.getCarIndicatorFragment(speaker, number, knowledgeBase.getValue("Car." . car . ".Position", false))
											   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
											   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

							lapped := true
						}
						else
							speaker.speakPhrase((delta < 0) ? "FocusGapToBehind" : "FocusGapToAhead"
											  , {indicator: this.getCarIndicatorFragment(speaker, number, knowledgeBase.getValue("Car." . car . ".Position", false))
											   , delta: speaker.number2Speech(Abs(delta), 1)
											   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
											   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})

						if (!lapped && inPit)
							speaker.speakPhrase("GapCarInPit")
					}
				}
				finally {
					speaker.endTalk()
				}
			}
			else if number
				speaker.speakPhrase("NoFocusCar", {number: number})
			else
				speaker.speakPhrase("Repeat")
		}
	}

	lapTimeFocusRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local number, lapTime, minute, seconds, inPit

		if !this.hasEnoughData()
			return

		if ((car == kUndefined) || (car == 0))
			this.getSpeaker().speakPhrase("Later")
		else {
			car := this.getCarNumber(words, &number)

			if car {
				lapTime := (this.getLapTime(car) / 1000)
				inPit := (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))

				if (inPit || (lapTime = 0)) {
					speaker.speakPhrase("CarInPit")

					return
				}
				else {
					minute := Floor(lapTime / 60)
					seconds := (lapTime - (minute * 60))

					speaker.speakPhrase("FocusLapTime", {indicator: this.getCarIndicatorFragment(speaker, number, knowledgeBase.getValue("Car." . car . ".Position", false))
													   , time: speaker.number2Speech(lapTime, 1)
													   , minute: minute, seconds: speaker.number2Speech(seconds, 1)
													   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
													   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")})
				}
			}
			else if number
				speaker.speakPhrase("NoFocusCar", {number: number})
			else
				speaker.speakPhrase("Repeat")
		}
	}

	lapTimePositionRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local position, car, lapTime, minute, seconds, inPit

		getCarPosition(words, &position) {
			local knowledgeBase := this.KnowledgeBase
			local car := false
			local ignore, candidate

			position := this.getNumber(words)

			if (position != kUndefined)
				for ignore, candidate in this.getCars()
					if (knowledgeBase.getValue("Car." . candidate . ".Position", false) = position) {
						car := candidate

						break
					}

			return car
		}

		if !this.hasEnoughData()
			return

		car := getCarPosition(words, &position)

		if car {
			lapTime := (this.getLapTime(car) / 1000)
			inPit := (knowledgeBase.getValue("Car." . car . ".InPitLane", false) || knowledgeBase.getValue("Car." . car . ".InPit", false))

			if (inPit || (lapTime = 0)) {
				speaker.speakPhrase("CarInPit")

				return
			}
			else {
				minute := Floor(lapTime / 60)
				seconds := (lapTime - (minute * 60))

				speaker.speakPhrase("PositionLapTime", {position: position
													  , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
													  , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")
													  , time: speaker.number2Speech(lapTime, 1), minute: minute, seconds: speaker.number2Speech(seconds, 1)})
			}
		}
		else if position
			speaker.speakPhrase("NoPositionCar", {position: position})
		else
			speaker.speakPhrase("Repeat")
	}

	driverNameAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined)
		local forname, surname

		if (car != kUndefined) {
			parseDriverName(this.getDriver(car), &forname, &surname)

			this.getSpeaker().speakPhrase("DriverNameAhead", {forname: forname, surname: surname})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	driverNameBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined)
		local forname, surname

		if (car != kUndefined) {
			parseDriverName(this.getDriver(car), &forname, &surname)

			this.getSpeaker().speakPhrase("DriverNameBehind", {forname: forname, surname: surname})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	carClassAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined)
		local class

		if (car != kUndefined) {
			class := this.getClass(car)

			if (class = kUnknown)
				this.getSpeaker().speakPhrase("NoInformation")
			else
				this.getSpeaker().speakPhrase("CarClassAhead", {class: class})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	carClassBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined)
		local class

		if (car != kUndefined) {
			class := this.getClass(car)

			if (class = kUnknown)
				this.getSpeaker().speakPhrase("NoInformation")
			else
				this.getSpeaker().speakPhrase("CarClassBehind", {class: class})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	carCupAheadRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined)
		local cup

		if (car != kUndefined) {
			cup := this.getClass(car, false, ["Cup"])

			if (cup = kUnknown)
				this.getSpeaker().speakPhrase("NoInformation")
			else
				this.getSpeaker().speakPhrase("CarCupAhead", {cup: cup})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	carCupBehindRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local car := knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined)
		local cup

		if (car != kUndefined) {
			cup := this.getClass(car, false, [Cup])

			if (cup = kUnknown)
				this.getSpeaker().speakPhrase("NoInformation")
			else
				this.getSpeaker().speakPhrase("CarCupBehind", {cup: cup})
		}
		else
			this.getSpeaker().speakPhrase("NoTrackGap")
	}

	focusPitstopsRecognized(words) {
		local knowledgeBase := this.KnowledgeBase
		local speaker := this.getSpeaker()
		local car := knowledgeBase.getValue("Driver.Car", kUndefined)
		local number, numPitstops

		if !this.hasEnoughData()
			return

		if ((car == kUndefined) || (car == 0))
			this.getSpeaker().speakPhrase("Later")
		else {
			car := this.getCarNumber(words, &number)

			if car {
				numPitstops := this.Pitstops[knowledgeBase.getValue("Car." . car . ".ID")].Length

				speaker.speakPhrase((numPitstops = 0) ? "NoFocusPitstops" : "FocusPitstops"
								  , {indicator: this.getCarIndicatorFragment(speaker, number, knowledgeBase.getValue("Car." . car . ".Position", false))
								   , forname: knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
								   , surname: knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")
								   , pitstops: numPitstops})
			}
			else if number
				speaker.speakPhrase("NoFocusCar", {number: number})
			else
				speaker.speakPhrase("Repeat")
		}
	}

	savePitstopState(state := false) {
		if !state
			state := newMultiMap()

		local id, pitstops, index, pitstop

		for id, pitstops in this.Pitstops {
			setMultiMapValue(state, "Pitstop State", "Pitstop." . A_Index . ".ID", id)

			for index, pitstop in pitstops
				setMultiMapValue(state, "Pitstop State", "Pitstop." . id . "." . index
							   , values2String(";", pitstop.Time, pitstop.Lap, pitstop.Duration))

			setMultiMapValue(state, "Pitstop State", "Pitstop." . id . ".Count", pitstops.Length)
		}

		setMultiMapValue(state, "Pitstop State", "Pitstop.Count", this.Pitstops.Count)

		return state
	}

	createSessionState() {
		local state := super.createSessionState()

		this.savePitstopState(state)

		if isDevelopment()
			writeMultiMap(temporaryFileName(this.AssistantType, "pitstops"), state)

		return state
	}

	loadSessionState(state) {
		local carID

		super.loadSessionState(state)

		this.iPitstops := CaseInsensitiveMap()

		loop getMultiMapValue(state, "Pitstop State", "Pitstop.Count", 0) {
			carID := getMultiMapValue(state, "Pitstop State", "Pitstop." . A_Index . ".ID")
			pitstops := this.Pitstops[carID]

			loop getMultiMapValue(state, "Pitstop State", "Pitstop." . carID . ".Count", 0)
				pitstops.Push(GridRaceAssistant.Pitstop(carID, string2Values(";", getMultiMapValue(state, "Pitstop State", "Pitstop." . carID . "." . A_Index))*))
		}
	}

	initializeNormalizedRunnings(trackLength := this.TrackLength) {
		local normalizedRunnings

		if trackLength {
			normalizedRunnings := []

			normalizedRunnings.Capacity := Round(trackLength / 5)

			loop (Round(trackLength / 5))
				normalizedRunnings.Push(false)

			this.iNormalizedRunnings := normalizedRunnings
			this.iHasNormalizedRunnings := true
		}
		else {
			this.iNormalizedRunnings := []
			this.iHasNormalizedRunnings := false
		}
	}

	hasNormalizedRunnings() {
		return this.iHasNormalizedRunnings
	}

	getNormalizedRunnings() {
		return this.iNormalizedRunnings
	}

	setNormalizedRunning(running, normalizedRunning) {
		local normalizedRunnings, index, currentRunning

		if (this.hasNormalizedRunnings() && (running >= 0) && (running <= 1)
										 && (normalizedRunning >= 0) && (normalizedRunning <= 1)) {
			normalizedRunnings := this.getNormalizedRunnings()
			index := Round(Min(running, 1) * normalizedRunnings.Length)

			if index
				try {
					currentRunning := normalizedRunnings[index]

					normalizedRunning := (currentRunning ? ((currentRunning + normalizedRunning) / 2)
														 : normalizedRunning)

					if isDebug()
						logMessage(kLogDebug, "Set normalized running for " . Round(running, 2)
											. " to " . Round(normalizedRunning, 2))

					normalizedRunnings[index] := normalizedRunning
				}
		}
	}

	getNormalizedRunning(running, variability := 25) {
		local normalizedRunnings := this.getNormalizedRunnings()
		local length := normalizedRunnings.Length
		local normalizedRunning := false
		local index

		if (this.hasNormalizedRunnings() && (running >= 0) && (running <= 1))
			try {
				index := Round(Min(running, 1) * length)

				normalizedRunning := normalizedRunnings[index]

				if !normalizedRunning
					loop Round(variability / 5) {
						normalizedRunning := normalizedRunnings[Min(length, index + A_Index)]

						if !normalizedRunning
							normalizedRunning := normalizedRunnings[Max(1, index - A_Index)]

						if normalizedRunning
							break
					}
			}

		if (isDebug() && normalizedRunning)
			logMessage(kLogDebug, "Normalized running for " . Round(running, 2)
								. " is " . Round(normalizedRunning, 2))

		return normalizedRunning
	}

	setTimeIntoLap(car, running, time, lapTime := false, data := false) {
		if !lapTime
			lapTime := this.getLapTime(car, data)

		if lapTime
			this.setNormalizedRunning(running, time / lapTime)
	}

	getTimeIntoLap(car, running, data := false, lapTime := false, variability := 25) {
		local normalizedRunning := this.getNormalizedRunning(running, variability)

		if !lapTime
			lapTime := this.getLapTime(car, data)

		if normalizedRunning
			return (lapTime * normalizedRunning)
		else
			return (lapTime * running)
	}

	getClasses(data := false) {
		local knowledgeBase := this.KnowledgeBase
		local class

		static classes := false
		static lastKnowledgeBase := false

		if (data || !lastKnowledgeBase || (lastKnowledgeBase != knowledgeBase) || !classes) {
			classes := CaseInsensitiveMap()

			loop (data ? getMultiMapValue(data, "Position Data", "Car.Count", 0) : (knowledgeBase ? knowledgeBase.getValue("Car.Count") : 0))
				if (data || knowledgeBase.getValue("Car." . A_Index . ".Car", false)) {
					class := this.getClass(A_Index, data)

					if !classes.Has(class)
						classes[class] := true
				}

			lastKnowledgeBase := (data ? false : knowledgeBase)
		}

		return getKeys(classes)
	}

	getNr(car := false, data := false) {
		local knowledgeBase := this.KnowledgeBase
		local carCategory := kUndefined
		local carClass

		if !car
			car := (data ? getMultiMapValue(data, "Position Data", "Driver.Car") : (knowledgeBase ? knowledgeBase.getValue("Driver.Car", false) : false))

		if data
			return getMultiMapValue(data, "Position Data", "Car." . car . ".Nr", "-")
		else
			return (knowledgeBase ? knowledgeBase.getValue("Car." . car . ".Nr", "-") : false)
	}

	getClass(car := false, data := false, categories := ["Class"]) {
		local knowledgeBase := this.KnowledgeBase
		local carCategory := kUndefined
		local carClass

		if !car
			car := (data ? getMultiMapValue(data, "Position Data", "Driver.Car") : this.KnowledgeBase.getValue("Driver.Car", false))

		if data {
			if inList(categories, "Class") {
				carClass := getMultiMapValue(data, "Position Data", "Car." . car . ".Class", kUnknown)

				carClass := (SessionDatabase.getCarClass(this.Simulator, getMultiMapValue(data, "Position Data"
																							  , "Car." . car . ".Car", false)) || carClass)

				if inList(categories, "Cup")
					carCategory := getMultiMapValue(data, "Position Data", "Car." . car . ".Category", kUndefined)
			}
			else
				carClass := getMultiMapValue(data, "Position Data", "Car." . car . ".Category", kUnknown)
		}
		else {
			if inList(categories, "Class") {
				carClass := (knowledgeBase ? knowledgeBase.getValue("Car." . car . ".Class", kUnknown) : kUnknown)

				carClass := (SessionDatabase.getCarClass(this.Simulator, knowledgeBase.getValue("Car." . car . ".Car", false)) || carClass)

				if inList(categories, "Cup")
					carCategory := (knowledgeBase ? knowledgeBase.getValue("Car." . car . ".Category", kUndefined) : kUndefined)
			}
			else
				carClass := (knowledgeBase ? knowledgeBase.getValue("Car." . car . ".Category", kUnknown) : kUnknown)
		}

		return ((carCategory != kUndefined) ? (carClass . translate(" (") . carCategory . translate(")")) : carClass)
	}

	getCars(class := "Overall", data := false, sorted := false) {
		local knowledgeBase := this.KnowledgeBase
		local positions, ignore, position

		static classGrid := false
		static lastClass := false
		static lastKnowledgeBase := false

		if (class = "Class")
			class := this.getClass()
		else if (class = "Overall")
			class := false

		if (data || sorted || !lastKnowledgeBase || (lastKnowledgeBase != knowledgeBase) || !class || (lastClass != class)) {
			classGrid := []

			if sorted {
				positions := []

				if data {
					loop getMultiMapValue(data, "Position Data", "Car.Count", 0)
						if (!class || (class = this.getClass(A_Index, data)))
							positions.Push(Array(A_Index, getMultiMapValue(data, "Position Data", "Car." . A_Index . ".Position")))
				}
				else if knowledgeBase
					loop knowledgeBase.getValue("Car.Count")
						if (!class || (class = this.getClass(A_Index)))
							if knowledgeBase.getValue("Car." . A_Index . ".Car", false)
								positions.Push(Array(A_Index, knowledgeBase.getValue("Car." . A_Index . ".Position")))

				bubbleSort(&positions, compareClassPositions)

				for ignore, position in positions
					classGrid.Push(position[1])
			}
			else {
				if data {
					loop getMultiMapValue(data, "Position Data", "Car.Count", 0)
						if (!class || (class = this.getClass(A_Index, data)))
							classGrid.Push(A_Index)
				}
				else if knowledgeBase
					loop knowledgeBase.getValue("Car.Count")
						if (!class || (class = this.getClass(A_Index)))
							if knowledgeBase.getValue("Car." . A_Index . ".Car", false)
								classGrid.Push(A_Index)
			}

			if (data || !class) {
				lastKnowledgeBase := false
				lastClass := false
			}
			else {
				lastKnowledgeBase := knowledgeBase
				lastClass := class
			}
		}

		return classGrid
	}

	getPosition(car := false, type := "Overall", data := false) {
		local knowledgeBase := this.KnowledgeBase
		local position, candidate

		if !car {
			if (type = "Overall") {
				if data
					return getMultiMapValue(data, "Position Data", "Car." . getMultiMapValue(data, "Position Data", "Driver.Car") . ".Position", false)
				else
					return (knowledgeBase ? knowledgeBase.getValue("Position", 0) : 0)
			}
			else
				car := (data ? getMultiMapValue(data, "Position Data", "Driver.Car") : knowledgeBase.getValue("Driver.Car", false))
		}

		if ((type != "Overall") && this.MultiClass[data]) {
			for position, candidate in this.getCars(this.getClass(car, data), data, true)
				if (candidate = car)
					return position
		}

		if data
			return getMultiMapValue(data, "Position Data", "Car." . car . ".Position", car)
		else
			return (knowledgeBase ? knowledgeBase.getValue("Car." . car . ".Position", car) : 0)
	}

	getRunning(car, data := false) {
		if data
			return getMultiMapValue(data, "Position Data", "Car." . car . ".Lap.Running")
		else
			return this.KnowledgeBase.getValue("Car." . car . ".Lap.Running")
	}

	getDelta(car, data := false) {
		local knowledgeBase, driverLap, driverTime, carLap, driver

		if data {
			driver := getMultiMapValue(data, "Position Data", "Driver.Car", false)

			if driver {
				driverLap := getMultiMapValue(data, "Position Data", "Car." . driver . ".Laps", getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap"))
				driverTime := this.getLapTime(driver, data)
				carLap := getMultiMapValue(data, "Position Data", "Car." . car . ".Laps", getMultiMapValue(data, "Position Data", "Car." . car . ".Lap"))

				return (((carLap * driverTime) + this.getTimeIntoLap(driver, this.getRunning(car, data), data))
					  - ((driverLap * driverTime) + this.getTimeIntoLap(driver, this.getRunning(driver, data), data)))
			}
			else
				return false
		}
		else {
			knowledgeBase := this.KnowledgeBase

			driver := (knowledgeBase ? knowledgeBase.getValue("Driver.Car", false) : false)

			if driver {
				driverLap := knowledgeBase.getValue("Car." . driver . ".Laps", knowledgeBase.getValue("Car." . driver . ".Lap"))
				driverTime := this.getLapTime(driver)
				carLap := knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0))

				return (((carLap * driverTime) + this.getTimeIntoLap(driver, this.getRunning(car, data)))
					  - ((driverLap * driverTime) + this.getTimeIntoLap(driver, this.getRunning(driver, data))))
			}
			else
				return false
		}
	}

	getLapTime(car, data := false) {
		if data
			return getMultiMapValue(data, "Position Data", "Car." . car . ".Time", false)
		else
			return (this.KnowledgeBase ? this.KnowledgeBase.getValue("Car." . car . ".Time", false) : false)
	}

	getSectorTimes(car, data := false) {
		local sectorTimes

		if data
			sectorTimes := getMultiMapValue(data, "Position Data", car . ".Time.Sectors", false)
		else
			sectorTimes := (this.KnowledgeBase ? this.KnowledgeBase.getValue("Car." . car . ".Time.Sectors", false) : false)

		if (sectorTimes && (sectorTimes != "")) {
			sectorTimes := string2Values(",", sectorTimes)

			loop sectorTimes.Length
				if !isNumber(sectorTimes[A_Index]) {
					sectorTimes := false

					break
				}

			if (sectorTimes && !first(sectorTimes, (s) => (s != 0)))
				sectorTimes := false
		}
		else
			sectorTimes := false

		return sectorTimes
	}

	getDriver(car, data := false) {
		local forname, surname, nickname, knowledgeBase

		if data {
			forname := getMultiMapValue(data, "Position Data", "Car." . car . ".Driver.Forname", "John")
			surname := getMultiMapValue(data, "Position Data", "Car." . car . ".Driver.Surname", "Doe")
			nickname := getMultiMapValue(data, "Position Data", "Car." . car . ".Driver.Nickname", "JD")
		}
		else {
			knowledgeBase := this.KnowledgeBase

			if knowledgeBase {
				forname := knowledgeBase.getValue("Car." . car . ".Driver.Forname", "John")
				surname := knowledgeBase.getValue("Car." . car . ".Driver.Surname", "Doe")
				nickname := knowledgeBase.getValue("Car." . car . ".Driver.Nickname", "JD")
			}
			else {
				forname := "John"
				surname := "Doe"
				nickname := "JD"
			}
		}

		return driverName(forname, surname, nickname)
	}

	prepareData(lapNumber, data, force := false) {
		local sector := getMultiMapValue(data, "Stint Data", "Sector", 0)
		local knowledgeBase, key, value, running

		static lastlap := false
		static lastSector := false

		if (sector = 0) {
			running := getMultiMapValue(data, "Stint Data", "Running", kUndefined)

			if (running != kUndefined)
				if (running > 0.66)
					sector := 3
				else if (running > 0.33)
					sector := 2
				else
					sector := 1
		}

		data := super.prepareData(lapNumber, data)

		if (force || (sector != lastSector) || (lapNumber != lastLap)) {
			lastSector := sector
			lastLap := lapNumber

			knowledgeBase := this.KnowledgeBase

			loop knowledgeBase.getValue("Car.Count", 0) {
				knowledgeBase.clearFact("Car." . A_Index . ".InPit")
				knowledgeBase.clearFact("Car." . A_Index . ".InPitLane")
			}

			; knowledgeBase.clearFacts((k, v) => (InStr(k, "Car.") == 1) && !hasMultiMapValue(data, "Position Data", k))

			for key, value in getMultiMapValues(data, "Position Data")
				knowledgeBase.setFact(key, value)
		}

		return data
	}

	updatePitstops(lap, data) {
		local carID, delta, pitstops, pitstop

		if (lap > this.LearningLaps) {
			if !this.iLastPitstopUpdate {
				this.iLastPitstopUpdate := Round(getMultiMapValue(data, "Session Data", "SessionTimeRemaining", 0) / 1000)

				delta := 0
			}
			else {
				delta := (this.iLastPitstopUpdate - Round(getMultiMapValue(data, "Session Data", "SessionTimeRemaining", 0) / 1000))

				this.iLastPitstopUpdate -= delta
			}

			loop getMultiMapValue(data, "Position Data", "Car.Count", 0)
				if (getMultiMapValue(data, "Position Data", "Car." . A_Index . ".InPitLane", false)
				 || getMultiMapValue(data, "Position Data", "Car." . A_Index . ".InPit", false)) {
					carID := getMultiMapValue(data, "Position Data", "Car." . A_Index . ".ID", A_Index)

					pitstops := this.Pitstops[carID]

					if (pitstops.Length = 0)
						pitstops.Push(GridRaceAssistant.Pitstop(carID, this.iLastPitstopUpdate, lap))
					else {
						pitstop := pitstops[pitstops.Length]

						if ((pitstop.Time - pitstop.Duration - (delta + 20)) < this.iLastPitstopUpdate)
							pitstop.Duration := (pitstop.Duration + delta)
						else
							pitstops.Push(GridRaceAssistant.Pitstop(carID, this.iLastPitstopUpdate, lap))
					}
				}
		}
	}

	createSessionInfo(simulator, car, track, lapNumber, valid, data) {
		local knowledgeBase := this.KnowledgeBase
		local sessionInfo := super.createSessionInfo(simulator, car, track, lapNumber, valid, data)
		local driver, position, classPosition

		if knowledgeBase {
			driver := knowledgeBase.getValue("Driver.Car")
			position := this.getPosition()
			classPosition := (this.MultiClass ? this.getPosition(false, "Class") : position)

			setMultiMapValue(sessionInfo, "Standings", "Position.Overall", position)
			setMultiMapValue(sessionInfo, "Standings", "Position.Class", classPosition)

			if (classPosition != 1) {
				car := knowledgeBase.getValue("Position.Standings.Class.Leader.Car", 0)

				if (car && (car != driver))  {
					setMultiMapValue(sessionInfo, "Standings", "Leader.Nr", knowledgeBase.getValue("Car." . car . ".Nr", "-"))
					setMultiMapValue(sessionInfo, "Standings", "Leader.Lap.Time", Round(knowledgeBase.getValue("Car." . car . ".Time", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Leader.Laps", knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0)))
					setMultiMapValue(sessionInfo, "Standings", "Leader.Delta", Round(knowledgeBase.getValue("Position.Standings.Class.Leader.Delta", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Leader.InPit", (knowledgeBase.getValue("Car." . car . ".InPitLane", false)
																			 || knowledgeBase.getValue("Car." . car . ".InPit", false)))
				}

				car := knowledgeBase.getValue("Position.Standings.Class.Ahead.Car", false)

				if (car && (car != driver)) {
					setMultiMapValue(sessionInfo, "Standings", "Ahead.Nr", knowledgeBase.getValue("Car." . car . ".Nr", "-"))
					setMultiMapValue(sessionInfo, "Standings", "Ahead.Lap.Time", Round(knowledgeBase.getValue("Car." . car . ".Time", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Ahead.Laps", knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0)))
					setMultiMapValue(sessionInfo, "Standings", "Ahead.Delta", Round(knowledgeBase.getValue("Position.Standings.Class.Ahead.Delta", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Ahead.InPit", (knowledgeBase.getValue("Car." . car . ".InPitLane", false)
																			|| knowledgeBase.getValue("Car." . car . ".InPit", false)))
				}
			}

			if (this.getPosition(false, "Class") != this.getCars("Class").Length) {
				car := knowledgeBase.getValue("Position.Standings.Class.Behind.Car")

				if (car && (car != driver))  {
					setMultiMapValue(sessionInfo, "Standings", "Behind.Nr", knowledgeBase.getValue("Car." . car . ".Nr", "-"))
					setMultiMapValue(sessionInfo, "Standings", "Behind.Lap.Time", Round(knowledgeBase.getValue("Car." . car . ".Time", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Behind.Laps", knowledgeBase.getValue("Car." . car . ".Laps", knowledgeBase.getValue("Car." . car . ".Lap", 0)))
					setMultiMapValue(sessionInfo, "Standings", "Behind.Delta", Round(knowledgeBase.getValue("Position.Standings.Class.Behind.Delta", 0) / 1000, 1))
					setMultiMapValue(sessionInfo, "Standings", "Behind.InPit", (knowledgeBase.getValue("Car." . car . ".InPitLane", false)
																			 || knowledgeBase.getValue("Car." . car . ".InPit", false)))
				}
			}
		}

		return sessionInfo
	}

	initializeGridPosition(data, force := false) {
		local count := getMultiMapValue(data, "Position Data", "Car.Count", 0)
		local driver := getMultiMapValue(data, "Position Data", "Driver.Car", false)

		if ((force || !this.GridPosition) && count && driver) {
			if isDebug()
				logMessage(kLogDebug, "Grid Position: " . this.getPosition(driver, "Overall", data) . ", " . this.getPosition(driver, "Class", data) . "; Force: " . (force ? kTrue : kFalse) . "; Position: " . this.GridPosition)

			this.iOverallGridPosition := this.getPosition(driver, "Overall", data)
			this.iClassGridPosition := this.getPosition(driver, "Class", data)
		}
	}

	prepareSession(&settings, &data, formationLap := true) {
		local prepared := this.Prepared
		local facts := super.prepareSession(&settings, &data, formationLap)

		this.initializeGridPosition(data, !prepared && formationLap)

		return facts
	}

	addLap(lapNumber, &data) {
		local knowledgeBase := this.KnowledgeBase
		local driver, lapValid, lapPenalty, timeIntoLap, ignore, car

		if !isObject(data)
			data := readMultiMap(data)

		driver := getMultiMapValue(data, "Position Data", "Driver.Car", false)

		if knowledgeBase {
			knowledgeBase.setFact("Lap." . lapNumber . ".Position.Overall", this.getPosition(false, "Overall", data))
			knowledgeBase.setFact("Lap." . lapNumber . ".Position.Class", this.getPosition(false, "Class", data))
		}

		lapValid := getMultiMapValue(data, "Stint Data", "LapValid", true)
		lapPenalty := getMultiMapValue(data, "Stint Data", "Penalty", false)

		if driver {
			if (getMultiMapValue(data, "Position Data", "Car." . driver . ".Laps", getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap", false)) = lapNumber) {
				lapValid := getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap.Valid", lapValid)
				lapPenalty := getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap.Penalty", lapPenalty)
			}

			if (this.TrackLength && (lapNumber > 0))
				for ignore, car in this.getCars("Class", data) {
					timeIntoLap := getMultiMapValue(data, "Position Data", "Car." . car . ".Lap.Running.Time", false)

					if timeIntoLap
						this.setTimeIntoLap(car
										  , getMultiMapValue(data, "Position Data", "Car." . car . ".Lap.Running", false)
										  , timeIntoLap
										  , getMultiMapValue(data, "Position Data", "Car." . car . ".Time", false))
				}
		}

		this.updatePitstops(lapNumber, data)

		this.initializeGridPosition(data)

		result := super.addLap(lapNumber, &data, true, lapValid, lapPenalty)

		knowledgeBase := this.KnowledgeBase

		if (driver && knowledgeBase)
			for ignore, type in ["Standings.Overall.Leader", "Standings.Overall.Ahead", "Standings.Overall.Behind"
							   , "Standings.Class.Leader", "Standings.Class.Ahead", "Standings.Class.Behind"
							   , "Track.Ahead", "Track.Behind"]
				if this.getNormalizedRunning(knowledgeBase.getValue("Position." . type . ".Distance", false)) {
					delta := this.getDelta(knowledgeBase.getValue("Position." . type . ".Car"))

					if delta
						knowledgeBase.getValue("Position." . type . ".Delta", delta)
				}

		this.savePitstops(lapNumber, this.savePitstopState())

		return result
	}

	updateLap(lapNumber, &data) {
		local knowledgeBase := this.KnowledgeBase
		local noGrid := !this.GridPosition
		local driver, lapValid, lapPenalty, result, timeIntoLap, ignore, car

		if !isObject(data)
			data := readMultiMap(data)

		this.initializeGridPosition(data)

		driver := getMultiMapValue(data, "Position Data", "Driver.Car", false)
		lapValid := getMultiMapValue(data, "Stint Data", "LapValid", true)
		lapPenalty := getMultiMapValue(data, "Stint Data", "Penalty", false)

		if driver {
			if (getMultiMapValue(data, "Position Data", "Car." . driver . ".Laps", getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap", false)) = lapNumber) {
				lapValid := getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap.Running.Valid", lapValid)
				lapPenalty := getMultiMapValue(data, "Position Data", "Car." . driver . ".Lap.Running.Penalty", lapPenalty)
			}

			if (this.TrackLength && (lapNumber > 0))
				for ignore, car in this.getCars("Class", data) {
					timeIntoLap := getMultiMapValue(data, "Position Data", "Car." . car . ".Lap.Running.Time", false)

					if timeIntoLap
						this.setTimeIntoLap(car
										  , getMultiMapValue(data, "Position Data", "Car." . car . ".Lap.Running", false)
										  , timeIntoLap
										  , getMultiMapValue(data, "Position Data", "Car." . car . ".Time", false))
				}
		}

		if !lapValid
			knowledgeBase.setFact("Lap." . (lapNumber + 1) . ".Valid", false)

		if lapPenalty
			knowledgeBase.setFact("Lap." . (lapNumber + 1) . ".Penalty", lapPenalty)

		result := super.updateLap(lapNumber, &data, false, lapValid, lapPenalty)

		if (driver && knowledgeBase)
			for ignore, type in ["Standings.Overall.Leader", "Standings.Overall.Ahead", "Standings.Overall.Behind"
							   , "Standings.Class.Leader", "Standings.Class.Ahead", "Standings.Class.Behind"
							   , "Track.Ahead", "Track.Behind"]
				if this.getNormalizedRunning(knowledgeBase.getValue("Position." . type . ".Distance", false)) {
					delta := this.getDelta(knowledgeBase.getValue("Position." . type . ".Car"))

					if delta
						knowledgeBase.getValue("Position." . type . ".Delta", delta)
				}

		if this.Debug[kDebugKnowledgeBase]
			this.dumpKnowledgeBase(knowledgeBase)

		this.updatePitstops(lapNumber, data)

		return result
	}
}


;;;-------------------------------------------------------------------------;;;
;;;                    Public Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

parseList(list) {
	local compiler := RuleCompiler()
	local nextCharIndex := 1

	list := compiler.readList(&list, &nextCharIndex)

	return compiler.createTermParser(list).parse(list).toList()
}

getDeprecatedValue(data, newSection, oldSection, key, default := false) {
	local value := getMultiMapValue(data, newSection, key, kUndefined)

	if (value != kUndefined)
		return value
	else
		return getMultiMapValue(data, oldSection, key, default)
}


;;;-------------------------------------------------------------------------;;;
;;;                  Internal Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

compareClassPositions(c1, c2) {
	local pos1 := c1[2]
	local pos2 := c2[2]

	if !isNumber(pos1)
		pos1 := 999

	if !isNumber(pos2)
		pos2 := 999

	return (pos1 > pos2)
}

getTime(*) {
	return A_Now
}

computeGrid(context, lapNumber) {
	local knowledgeBase := context.KnowledgeBase
	local carCount := knowledgeBase.getValue("Car.Count", 0)
	local prefix := ("Standings.Lap." . lapNumber)
	local sCarPrefix, cCarPrefix

	knowledgeBase.setFact(prefix . ".Weather", knowledgeBase.getValue("Weather.Weather.Now", "Dry"))
	knowledgeBase.setFact(prefix . ".Time", A_Now)
	knowledgeBase.setFact(prefix . ".Car.Count", carCount)

	loop carCount {
		sCarPrefix := (prefix . ".Car." . A_Index)
		cCarPrefix := ("Car." . A_Index)

		knowledgeBase.setFact(sCarPrefix . ".Nr", knowledgeBase.getValue(cCarPrefix . ".Nr"))
		knowledgeBase.setFact(sCarPrefix . ".ID", knowledgeBase.getValue(cCarPrefix . ".ID", A_Index))
		knowledgeBase.setFact(sCarPrefix . ".Driver.Forname", knowledgeBase.getValue(cCarPrefix . ".Driver.Forname"))
		knowledgeBase.setFact(sCarPrefix . ".Driver.Surname", knowledgeBase.getValue(cCarPrefix . ".Driver.Surname"))
		knowledgeBase.setFact(sCarPrefix . ".Driver.Nickname", knowledgeBase.getValue(cCarPrefix . ".Driver.Nickname"))
		knowledgeBase.setFact(sCarPrefix . ".Driver.Category", knowledgeBase.getValue(cCarPrefix . ".Driver.Category"
																					, "Unknown"))
	}

	return true
}

computePositions(context, lapNumber) {
	local knowledgeBase := context.KnowledgeBase
	local carCount := knowledgeBase.getValue("Car.Count", 0)
	local driverCar := knowledgeBase.getValue("Driver.Car", 0)
	local driverRunning := knowledgeBase.getValue("Car." . driverCar . ".Lap.Running", 0)
	local driverLaps := (knowledgeBase.getValue("Car." . driverCar . ".Laps"
											  , knowledgeBase.getValue("Car." . driverCar . ".Lap", 0))
					   + driverRunning)
	local driverClass := knowledgeBase.getValue("Car." . driverCar . ".Class", "Unknown")
	local driverLapTime := knowledgeBase.getValue("Car." . driverCar . ".Time")
	local position, prefix, carLaps, carRunning
	local standingsDistance, standingsDelta, trackDistance, trackDelta

	updateStandingsClassAhead(class, car, distance, delta) {
		if ((knowledgeBase.getValue("Car." . car . ".Class", "Unknown") = class) && (delta > 0))
			if ((knowledgeBase.getValue("Position.Standings.Class.Ahead.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Standings.Class.Ahead.Delta") > delta)) {
				knowledgeBase.setFact("Position.Standings.Class.Ahead.Car", car)
				knowledgeBase.setFact("Position.Standings.Class.Ahead.Distance", distance)
				knowledgeBase.setFact("Position.Standings.Class.Ahead.Delta", delta)
			}
	}

	updateStandingsClassBehind(class, car, distance, delta) {
		if ((knowledgeBase.getValue("Car." . car . ".Class", "Unknown") = class) && (delta < 0))
			if ((knowledgeBase.getValue("Position.Standings.Class.Behind.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Standings.Class.Behind.Delta") < delta)) {
				knowledgeBase.setFact("Position.Standings.Class.Behind.Car", car)
				knowledgeBase.setFact("Position.Standings.Class.Behind.Distance", distance)
				knowledgeBase.setFact("Position.Standings.Class.Behind.Delta", delta)
			}
	}

	updateStandingsClassLeader(class, car, distance, delta) {
		local leaderCar

		if (knowledgeBase.getValue("Car." . car . ".Class", "Unknown") = class) {
			leaderCar := knowledgeBase.getValue("Position.Standings.Class.Leader.Car", kUndefined)

			if ((leaderCar == kUndefined)
			 || (knowledgeBase.getValue("Car." . car . ".Position") < knowledgeBase.getValue("Car." . leaderCar . ".Position"))) {
				knowledgeBase.setFact("Position.Standings.Class.Leader.Car", car)
				knowledgeBase.setFact("Position.Standings.Class.Leader.Distance", distance)
				knowledgeBase.setFact("Position.Standings.Class.Leader.Delta", delta)
			}
		}
	}

	updateStandingsOverallAhead(car, distance, delta) {
		if (delta > 0)
			if ((knowledgeBase.getValue("Position.Standings.Overall.Ahead.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Standings.Overall.Ahead.Delta") > delta)) {
				knowledgeBase.setFact("Position.Standings.Overall.Ahead.Car", car)
				knowledgeBase.setFact("Position.Standings.Overall.Ahead.Distance", distance)
				knowledgeBase.setFact("Position.Standings.Overall.Ahead.Delta", delta)
			}
	}

	updateStandingsOverallBehind(car, distance, delta) {
		if (delta < 0)
			if ((knowledgeBase.getValue("Position.Standings.Overall.Behind.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Standings.Overall.Behind.Delta") < delta)) {
				knowledgeBase.setFact("Position.Standings.Overall.Behind.Car", car)
				knowledgeBase.setFact("Position.Standings.Overall.Behind.Distance", distance)
				knowledgeBase.setFact("Position.Standings.Overall.Behind.Delta", delta)
			}
	}

	updateStandingsOverallLeader(car, distance, delta) {
		if (knowledgeBase.getValue("Car." . car . ".Position", 0) == 1) {
			knowledgeBase.setFact("Position.Standings.Overall.Leader.Car", car)
			knowledgeBase.setFact("Position.Standings.Overall.Leader.Distance", distance)
			knowledgeBase.setFact("Position.Standings.Overall.Leader.Delta", delta)
		}
	}

	updateStandings(class, car, distance, delta) {
		updateStandingsClassAhead(class, car, distance, delta)
		updateStandingsClassBehind(class, car, distance, delta)
		updateStandingsClassLeader(class, car, distance, delta)
		updateStandingsOverallAhead(car, distance, delta)
		updateStandingsOverallBehind(car, distance, delta)
		updateStandingsOverallLeader(car, distance, delta)
	}

	updateTrackAhead(car, distance, delta) {
		if (distance < 0)
			if ((knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Track.Ahead.Distance") < distance)) {
				knowledgeBase.setFact("Position.Track.Ahead.Car", car)
				knowledgeBase.setFact("Position.Track.Ahead.Distance", distance)
				knowledgeBase.setFact("Position.Track.Ahead.Delta", delta)
			}
	}

	updateTrackBehind(car, distance, delta) {
		if (distance > 0)
			if ((knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Track.Behind.Distance") > distance)) {
				knowledgeBase.setFact("Position.Track.Behind.Car", car)
				knowledgeBase.setFact("Position.Track.Behind.Distance", distance)
				knowledgeBase.setFact("Position.Track.Behind.Delta", delta)
			}
	}

	updateTrack(car, distance, delta) {
		updateTrackAhead(car, distance, delta)
		updateTrackBehind(car, distance, delta)
	}

	loop carCount {
		prefix := ("Standings.Lap." . lapNumber . ".Car." . A_Index)
		position := knowledgeBase.getValue("Car." . A_Index . ".Position")

		knowledgeBase.setFact(prefix . ".Position", position)
		knowledgeBase.setFact(prefix . ".Time", knowledgeBase.getValue("Car." . A_Index . ".Time"))
		knowledgeBase.setFact(prefix . ".Time.Sectors", knowledgeBase.getValue("Car." . A_Index . ".Time.Sectors"))

		if (A_Index = driverCar) {
			knowledgeBase.setFact("Standings.Lap." . lapNumber . ".Position", position)
			knowledgeBase.setFact("Position", position)

			knowledgeBase.setFact(prefix . ".Laps", driverLaps)
			knowledgeBase.setFact(prefix . ".Delta", 0)

			updateStandingsClassLeader(driverClass, driverCar, 0, 0)
			updateStandingsOverallLeader(driverCar, 0, 0)
		}
		else {
			carRunning := knowledgeBase.getValue("Car." . A_Index . ".Lap.Running", 0)
			carLaps := (carRunning + knowledgeBase.getValue("Car." . A_Index . ".Laps"
														  , knowledgeBase.getValue("Car." . A_Index . ".Lap", 0)))

			if (carLaps > 1)
				try {
					standingsDistance := (carLaps - driverLaps)
					standingsDelta := (isNumber(driverLapTime) ? (driverLapTime * standingsDistance)
															   : knowledgeBase.RaceAssistant.BestLapTime)

					knowledgeBase.setFact(prefix . ".Laps", carLaps)
					knowledgeBase.setFact(prefix . ".Delta", standingsDelta)

					trackDistance := (driverRunning - carRunning)
					trackDelta := (-1 * (driverLapTime * trackDistance))

					updateStandings(driverClass, A_Index, standingsDistance, standingsDelta)
					updateTrack(A_Index, trackDistance, trackDelta)
				}
		}
	}

	return true
}

computeTrackAhead(context, driverRemaining) {
	local knowledgeBase := context.KnowledgeBase
	local carCount := knowledgeBase.getValue("Car.Count", 0)
	local driverCar := knowledgeBase.getValue("Driver.Car", 0)
	local lapTime := knowledgeBase.getValue("Car." . driverCar . ".Time", 0)
	local running, distance

	loop carCount
		if (A_Index != driverCar) {
			running := knowledgeBase.getValue("Car." . A_Index . ".Lap.Running", 0)
			distance := (driverRemaining + running)

			if ((knowledgeBase.getValue("Position.Track.Ahead.Car", kUndefined) == kUndefined)
			 || (knowledgeBase.getValue("Position.Track.Ahead.Distance") > (- distance))) {
				knowledgeBase.setFact("Position.Track.Ahead.Car", A_Index)
				knowledgeBase.setFact("Position.Track.Ahead.Distance", (- distance))
				knowledgeBase.setFact("Position.Track.Ahead.Delta", lapTime * distance)
			}
		}

	return true
}

computeTrackBehind(context, driverRunning) {
	local knowledgeBase := context.KnowledgeBase
	local carCount := knowledgeBase.getValue("Car.Count", 0)
	local driverCar := knowledgeBase.getValue("Driver.Car", 0)
	local lapTime := knowledgeBase.getValue("Car." . driverCar . ".Time", 0)
	local running, distance

	loop carCount
		if (A_Index != driverCar) {
			running := knowledgeBase.getValue("Car." . A_Index . ".Lap.Running", 0)
			distance := ((1 - running) + driverRunning)

			if ((knowledgeBase.getValue("Position.Track.Behind.Car", kUndefined) == kUndefined)
			 || (distance < knowledgeBase.getValue("Position.Track.Behind.Distance"))) {
				knowledgeBase.setFact("Position.Track.Behind.Car", A_Index)
				knowledgeBase.setFact("Position.Track.Behind.Distance", distance)
				knowledgeBase.setFact("Position.Track.Behind.Delta", lapTime * (- distance))
			}
		}

	return true
}

callAssistant(context, method, arguments*) {
	local script := isInstance(context, RaceAssistant)
	local assistant := (script ? context : context.KnowledgeBase.RaceAssistant)
	local value

	try {
		value := assistant.%method%(normalizeArguments(arguments)*)

		return (script ? value : true)
	}
	catch Any as exception {
		logError(exception, true)

		return (script ? kUndefined : false)
	}
}

Assistant_Call := callAssistant

propertyAssistant(context, property, arguments*) {
	local script := isInstance(context, RaceAssistant)
	local assistant := (script ? context : context.KnowledgeBase.RaceAssistant)
	local value

	try {
		if (arguments.Length > 0)
			value := assistant.%property%[normalizeArguments(arguments)*]
		else
			value := assistant.%property%

		return (script ? value : true)
	}
	catch Any as exception {
		logError(exception, true)

		return (script ? kUndefined : false)
	}
}

Assistant_Property := propertyAssistant

callProcess(context, process, function, arguments*) {
	return processCall(process, function, arguments*)
}

Process_Call := callProcess

callController(context, method, arguments*) {
	return processCall("Simulator Controller", "SimulatorController.Instance." . method
											 , normalizeArguments(arguments, true)*)
}

Controller_Call := callController

speakAssistant(context, message, arguments*) {
	local assistant, speaker, ignore, part, force

	if inList(kRaceAssistants, context) {
		assistant := context
		force := ((arguments.Length > 0) ? arguments[2] : false)

		processCall(assistant, "speakAssistant", false, message, force)
	}
	else {
		if context
			assistant := (isInstance(context, RaceAssistant) ? context : context.KnowledgeBase.RaceAssistant)
		else
			assistant := RaceAssistant.Instance

		force := ((arguments.Length > 0) ? arguments[1] : false)

		if assistant.Speaker[force] {
			speaker := assistant.getSpeaker()

			if speaker.Phrases.Has(message)
				speaker.speakPhrase(message)
			else if assistant.VoiceManager.UseTalking
				speaker.speak(message)
			else if InStr(message, "。") {
				for ignore, part in string2Values("。", message)
					if (Trim(part) != "")
						speaker.speak(part . "。", false, false, {Click: (A_Index = 1)})
			}
			else if InStr(message, translate(". ")) {
				for ignore, part in string2Values(translate(". "), message)
					if (Trim(part) != "")
						speaker.speak(part . translate("."), false, false, {Click: (A_Index = 1)})
			}
			else
				speaker.speak(message)
		}
	}

	return true
}

Assistant_Speak := speakAssistant

raiseEvent(context, event, arguments*) {
	local assistant

	try {
		if inList(kRaceAssistants, event) {
			assistant := event

			if ProcessExist(assistant . ".exe") {
				processCall(assistant, "raiseEvent", false, normalizeArguments(arguments, true)*)

				return true
			}
			else
				return false
		}
		else {
			if context
				assistant := (isInstance(context, RaceAssistant) ? context : context.KnowledgeBase.RaceAssistant)
			else
				assistant := RaceAssistant.Instance

			return assistant.handleEvent(normalizeArguments(Array(event, arguments*))*)
		}
	}
	catch Any as exception {
		logError(exception, true)

		return false
	}
}

Assistant_Raise := raiseEvent

triggerAction(context, action, arguments*) {
	local assistant

	try {
		if inList(kRaceAssistants, action) {
			assistant := action

			if ProcessExist(assistant . ".exe") {
				processCall(assistant, "triggerAction", false, normalizeArguments(arguments, true)*)

				return true
			}
			else
				return false
		}
		else {
			if context
				assistant := (isInstance(context, RaceAssistant) ? context : context.KnowledgeBase.RaceAssistant)
			else
				assistant := RaceAssistant.Instance

			return assistant.triggerAction(normalizeArguments(Array(action, arguments*))*)
		}
	}
	catch Any as exception {
		logError(exception, true)

		return false
	}
}

Assistant_Trigger:= triggerAction

ask(assistant, question, arguments*) {
	local command

	try {
		if inList(kRaceAssistants, assistant) {
			if ProcessExist(assistant . ".exe") {
				if (arguments.Length > 0)
					command := arguments[1]

				if isSet(command)
					processCall(assistant, "ask", false, question, command)
				else
					processCall(assistant, "ask", false, question)

				return true
			}
			else
				return false
		}
		else {
			if assistant
				assistant := (isInstance(assistant, RaceAssistant) ? assistant : assistant.KnowledgeBase.RaceAssistant)
			else
				assistant := RaceAssistant.Instance

			if inList(kRaceAssistants, question) {
				if (arguments.Length > 1)
					processCall(question, "ask", false, arguments[1], arguments[2])
				else
					processCall(question, "ask", false, arguments[1])
			}
			else {
				if (arguments.Length > 0)
					command := arguments[1]

				assistant.ask("TEXT", question, command?)
			}

			return true
		}
	}
	catch Any as exception {
		logError(exception, true)

		return false
	}
}

Assistant_Ask := ask

command(assistant, grammar, arguments*) {
	local command

	try {
		if inList(kRaceAssistants, assistant) {
			if ProcessExist(assistant . ".exe") {
				if (arguments.Length > 0)
					command := arguments[1]

				if isSet(command)
					processCall(assistant, "command", false, grammar, command)
				else
					processCall(assistant, "command", false, grammar)

				return true
			}
			else
				return false
		}
		else {
			if assistant
				assistant := (isInstance(assistant, RaceAssistant) ? assistant : assistant.KnowledgeBase.RaceAssistant)
			else
				assistant := RaceAssistant.Instance

			if inList(kRaceAssistants, grammar) {

				if (arguments.Length > 1)
					processCall(grammar, "command", false, arguments[1], arguments[2])
				else
					processCall(grammar, "command", false, arguments[1])
			}
			else {
				if (arguments.Length > 0)
					command := arguments[1]

				assistant.ask(grammar, command?)
			}

			return true
		}
	}
	catch Any as exception {
		logError(exception, true)

		return false
	}
}

Assistant_Command := command

query(assistant, question, instructions := "", replyAction := false, timeout := false, arguments*) {
	local id := createGuid()
	local result

	try {
		if inList(kRaceAssistants, assistant) {
			if ProcessExist(assistant . ".exe") {
				processCall(assistant, "callQuery", question, instructions, id, RaceAssistant.Instance.AssistantTye)

				if replyAction {
					RaceAssistant.Instance.registerReplyAction(id, replyAction, timeout)

					return true
				}
				else if RaceAssistant.Instance.waitForReply(id, &result, timeout)
					return result
				else
					return false
			}
			else
				return false
		}
		else {
			if inList(kRaceAssistants, question) {
				assistant := question
				question := instructions
				replyAction := timeout
				timeout := ((arguments.Length > 0) ? arguments[1] : false)

				return query(assistant, question, instructions, replyAction, timeout)
			}
			else {
				if assistant
					assistant := (isInstance(assistant, RaceAssistant) ? assistant : assistant.KnowledgeBase.RaceAssistant)
				else
					assistant := RaceAssistant.Instance

				return assistant.query(question, instructions)
			}
		}
	}
	catch Any as exception {
		logError(exception, true)

		return false
	}
}

Assistant_Query := query


;;;-------------------------------------------------------------------------;;;
;;;                   Private Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

callQuery(question, instructions, id, caller) {
	processCall(caller, "RaceAssistant.Instance.returnReply", id, assistant.query(question, instructions))
}

matchFragment(words, fragment) {
	local score := 0
	local fragmentWords := string2Values(A_Space, fragment)
	local ignore, word, wordScore, candidate

	for ignore, word in fragmentWords {
		wordScore := 0

		for ignore, candidate in words
			wordScore := Max(matchWords(candidate, word), wordScore)

		score += wordScore
	}

	return (score / fragmentWords.Length)
}

createTools(assistant, type, target := false, categories := ["Custom", "Builtin"], chime := true, names := false) {
	local configuration := readMultiMap(kResourcesDirectory . "Actions\" . assistant.AssistantType . ".actions")
	local tools := []
	local loadedRules := CaseInsensitiveMap()
	local activationIndex := 1
	local ignore, action, definition, parameters, parameter, enumeration, handler, enoughData, confirm, required

	static reasoningStopSound := getFileName("Reasoning End.wav", kUserHomeDirectory . "Sounds\", kResourcesDirectory . "Sounds\")
	static explainReasoning := (isDebug() || getMultiMapValue(readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))
																		 , "Booster", "ExplainReasoning", false))

	normalizeCall(&function, parameters, &arguments) {
		local index, argument, ignore, parameter, callArguments, found, value

		normalizeArgument(argument) {
			if isSet(argument) {
				if (argument = kTrue)
					return true
				else if (argument = kFalse)
					return false
				else if (argument = kNull)
					return kNull
				else if ((InStr(argument, "`"") = 1) && (StrLen(argument) > 1) && (SubStr(argument, StrLen(argument)) = "`""))
					return SubStr(argument, 2, StrLen(argument) - 2)
				else
					return argument
			}
			else
				return kNull
		}

		if InStr(function, "(") {
			function := StrSplit(Trim(function), "(", " `t", 2)

			callArguments := string2Values(",", SubStr(function[2], 1, StrLen(function[2]) - 1))

			for index, argument in callArguments {
				argument := Trim(argument, " `t`n")

				if ((InStr(argument, "%") = 1) && (StrLen(argument) > 1) && (SubStr(argument, StrLen(argument)) = "%")) {
					argument := SubStr(argument, 2, StrLen(argument) - 2)
					found := false

					for ignore, parameter in parameters
						if (parameter.Name = argument) {
							if arguments.Has(A_Index) {
								value := normalizeArgument(arguments[A_Index])

								callArguments[index] := ((value = kNull) ? unset : value)

								found := true
							}
						}

					if !found
						callArguments[index] := unset
				}
				else {
					value := normalizeArgument(argument)

					callArguments[index] := ((value = kNull) ? unset : value)
				}
			}

			function := Trim(function[1], " `t`n")
			arguments := callArguments
		}
		else {
			function := Trim(function)
			arguments := arguments.Clone()

			loop arguments.Length {
				value := normalizeArgument(arguments[A_Index])

				arguments[A_Index] := ((value = kNull) ? unset : value)
			}
		}
	}

	printArguments(arguments) {
		arguments := arguments.Clone()

		loop arguments.Length
			if !arguments.Has(A_Index)
				arguments[A_Index] := ""

		return values2String(", ", arguments*)
	}

	addRules(rules) {
		local knowledgeBase := assistant.KnowledgeBase
		local productions := false
		local reductions := false
		local includes := false
		local ignore, rule

		knowledgeBase.compileRules(rules, &productions, &reductions, &includes)

		for ignore, rule in productions
			knowledgeBase.addRule(rule)

		for ignore, rule in reductions
			knowledgeBase.addRule(rule)

		knowledgeBase.registerIncludes(includes)
	}

	runAction(enoughData, confirm) {
		if chime
			playSound("RASoundPlayer", reasoningStopSound, getAudioSettings("Reasoning"))

		if !assistant.KnowledgeBase
			return assistant.hasEnoughData()
		else if (type = "Conversation") {
			if !assistant.confirmCommand(enoughData, confirm)
				return false
		}
		else if (type = "Agent") {
			if (enoughData && !assistant.hasEnoughData(false))
				return false
		}

		return true
	}

	callMethod(method, enoughData, confirm, parameters, arguments*) {
		local ignore, methodArguments

		if !runAction(enoughData, confirm)
			return

		try {
			for ignore, method in StrSplit(method, "`n") {
				if (Trim(method) != "") {
					normalizeCall(&method, parameters, &methodArguments := arguments)

					if isDebug()
						showMessage("LLM -> this." . method . "(" .  printArguments(methodArguments) . ")")

					assistant.%method%(methodArguments*)
				}
			}
		}
		catch Any as exception {
			logError(exception)

			throw exception
		}
	}

	callScript(action, scriptFileName, enoughData, confirm, parameters, arguments*) {
		local knowledgeBase := assistant.KnowledgeBase
		local index, parameter, argument, script, context, message

		setFact(arguments*) {
			local assistant

			if (arguments.Length = 2)
				knowledgeBase.setFact(arguments[1], arguments[2])
			else {
				assistant := arguments[1]

				processCall(assistant, StrReplace(assistant, A_Space, "") . ".Instance.KnowledgeBase.setFact"
									 , arguments[2], arguments[3])
			}
		}

		produce(arguments*) {
			local assistant

			if (arguments.Length = 0)
				knowledgeBase.produce()
			else {
				assistant := arguments[1]

				processCall(assistant, StrReplace(assistant, A_Space, "") . ".Instance.KnowledgeBase.produce")
			}
		}

		if !runAction(enoughData, confirm)
			return

		if knowledgeBase {
			context := scriptOpenContext()

			try {
				script := FileRead(getFileName("Assistant.script"
											 , kUserHomeDirectory . "Scripts\", kResourcesDirectory . "Scripts\"))

				script .= ("`n`n" . FileRead(getFileName(scriptFileName
													   , kUserHomeDirectory . "Actions\"
													   , kResourcesDirectory . "Actions\")))

				for index, parameter in parameters
					script := StrReplace(script, "%" . parameter.Name . "%", parameter.Name)

				scriptFileName := temporaryFileName("Action", "script")

				try {
					FileAppend(script, scriptFileName)

					if !scriptLoad(context, scriptFileName, &message)
						throw message
				}
				finally {
					if !isDebug()
						deleteFile(scriptFileName)
				}

				for index, parameter in parameters
					try {
						argument := arguments[index]

						if (argument = kNotInitialized)
							argument := kUndefined

						scriptPushValue(context, argument)
						scriptSetGlobal(context, parameter.Name)
					}
					catch UnsetItemError {
						scriptPushValue(context, kUndefined)
						scriptSetGlobal(context, parameter.Name)
					}

				scriptPushValue(context, kUndefined)
				scriptSetGlobal(context, "__Undefined")
				scriptPushValue(context, kNotInitialized)
				scriptSetGlobal(context, "__NotInitialized")

				scriptPushValue(context, (c) {
					setFact(scriptGetArguments(c)*)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Rules_SetValue")
				scriptPushValue(context, (c) {
					local value := knowledgeBase.getValue(scriptGetString(c))

					if ((value = kUndefined) || (value = kNotInitialized))
						value := kNull

					scriptPushValue(c, value)

					return Integer(1)
				})
				scriptSetGlobal(context, "__Rules_GetValue")
				scriptPushValue(context, (c) {
					produce(scriptGetArguments(c)*)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Rules_Execute")

				scriptPushValue(context, (c) {
					if inList(kRaceAssistants, scriptGetString(c))
						ask(scriptGetArguments(c)*)
					else
						ask(assistant, scriptGetString(c)
						  , (scriptGetArgsCount(c) > 1) ? scriptGetBoolean(c, 2) : unset)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Assistant_Ask")
				scriptPushValue(context, (c) {
					if inList(kRaceAssistants, scriptGetString(c))
						command(scriptGetArguments(c)*)
					else
						command(assistant, scriptGetString(c)
							  , (scriptGetArgsCount(c) > 1) ? scriptGetString(c, 2) : unset)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Assistant_Command")
				scriptPushValue(context, (c) {
					if inList(kRaceAssistants, scriptGetString(c))
						return query(scriptGetArguments(c)*)
					else
						return query(assistant, scriptGetArguments(c)*)
				})
				scriptSetGlobal(context, "__Assistant_Query")
				scriptPushValue(context, (c) {
					if inList(kRaceAssistants, scriptGetString(c))
						speakAssistant(scriptGetArguments(c)*)
					else
						speakAssistant(assistant, scriptGetString(c)
									 , (scriptGetArgsCount(c) > 1) ? scriptGetBoolean(c, 2) : unset)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Assistant_Speak")
				scriptPushValue(context, (c) {
					return callAssistant(assistant, scriptGetArguments(c)*)
				})
				scriptSetGlobal(context, "__Assistant_Call")
				scriptPushValue(context, (c) {
					return propertyAssistant(assistant, scriptGetArguments(c)*)
				})
				scriptSetGlobal(context, "__Assistant_Property")
				scriptPushValue(context, (c) {
					return raiseEvent(assistant, scriptGetArguments(c)*)
				})
				scriptSetGlobal(context, "__Assistant_Raise")
				scriptPushValue(context, (c) {
					return triggerAction(assistant, scriptGetArguments(c)*)
				})
				scriptSetGlobal(context, "__Assistant_Trigger")
				scriptPushValue(context, (c) {
					callController(assistant, scriptGetArguments(c)*)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Controller_Call")
				scriptPushValue(context, (c) {
					callProcess(assistant, scriptGetArguments(c)*)

					return Integer(0)
				})
				scriptSetGlobal(context, "__Process_Call")

				scriptPushValue(context, (c) {
					local name := scriptGetString(c, 1)

					if (name = "__Session_Data") {
						scriptPushValue(context, (c) {
							local result := assistant.getData(type, scriptGetArguments(c)*)

							if isInstance(result, Values) {
								for ignore, theValue in result
									scriptPushValue(context, theValue)

								result := result.Length
							}
							else {
								scriptPushValue(c, result)

								result := 1
							}

							return Integer(result)
						})

						return Integer(1)
					}
					else
						return scriptExternHandler(c)
				})
				scriptSetGlobal(context, "extern")

				if !scriptExecute(context, &message)
					throw message
			}
			finally {
				scriptCloseContext(context)
			}

			if assistant.Debug[kDebugKnowledgeBase]
				assistant.dumpKnowledgeBase(knowledgeBase)
		}
	}

	callRule(action, ruleFileName, enoughData, confirm, parameters, arguments*) {
		local knowledgeBase := assistant.KnowledgeBase
		local index, parameter, names, variables
		local productions, reductions, includes, ignore, rule, rules

		if !runAction(enoughData, confirm)
			return

		if knowledgeBase {
			if !loadedRules.Has(ruleFileName) {
				rules := FileRead(getFileName(ruleFileName, kUserHomeDirectory . "Actions\", kResourcesDirectory . "Actions\"))

				variables := CaseInsensitiveMap("activation", "__" . action . ".A")
				names := CaseInsensitiveMap()

				for ignore, parameter in parameters
					try {
						names[parameter.Name] := variables[parameter.Name] := ("__" . action . ".P" . A_Index)
					}
					catch Any as exception {
						logError(exception, true)
					}

				knowledgeBase.compileRules(substituteVariables(rules, variables)
										 , &productions := false, &reductions := false, &includes := false)

				for ignore, rule in productions
					knowledgeBase.addRule(rule)

				for ignore, rule in reductions
					knowledgeBase.addRule(rule)

				knowledgeBase.registerIncludes(includes)

				loadedRules[ruleFileName] := [("__" . action . ".A"), names]
			}

			knowledgeBase.setFact(loadedRules[ruleFileName][1], true)

			names := loadedRules[ruleFileName][2]

			for index, parameter in parameters
				try {
					knowledgeBase.setFact(names[parameter.Name], arguments[index])
				}
				catch UnsetItemError {
					knowledgeBase.clearFact(names[parameter.Name])
				}

			knowledgeBase.produce()

			knowledgeBase.clearFact(loadedRules[ruleFileName][1])

			if assistant.Debug[kDebugKnowledgeBase]
				assistant.dumpKnowledgeBase(knowledgeBase)
		}
	}

	callControllerMethod(method, enoughData, confirm, parameters, arguments*) {
		local ignore, methodArguments

		if !runAction(enoughData, confirm)
			return

		if assistant.RemoteHandler {
			for ignore, method in StrSplit(method, "`n") {
				if (Trim(method) != "") {
					normalizeCall(&method, parameters, &methodArguments := arguments)

					if isDebug()
						showMessage("LLM -> Controller." . method . "(" .  printArguments(methodArguments) . ")")

					assistant.RemoteHandler.customAction("Method", method, normalizeArguments(methodArguments, true)*)
				}
			}
		}
	}

	callControllerFunction(function, enoughData, confirm, parameters, arguments*) {
		local ignore, functionArguments

		if !runAction(enoughData, confirm)
			return

		if assistant.RemoteHandler {
			for ignore, function in StrSplit(function, "`n") {
				if (Trim(function) != "") {
					normalizeCall(&function, parameters, &functionArguments := arguments)

					if isDebug()
						showMessage("LLM -> Controller:" . function . "(" .  printArguments(functionArguments) . ")")

					assistant.RemoteHandler.customAction("Function", function, normalizeArguments(functionArguments, true)*)
				}
			}
		}
	}

	addMultiMapValues(configuration, readMultiMap(kUserHomeDirectory . "Actions\" . assistant.AssistantType . ".actions"))

	target := (target ? ("." . target) : "")

	for ignore, action in string2Values(",", getMultiMapValue(configuration, type . target . ".Actions", "Active", ""))
		if (!names || inList(names, action)) {
			definition := (inList(categories, "Custom") ? getMultiMapValue(configuration, type . target . ".Actions.Custom", action, false)
														: false)

			if (!definition && inList(categories, "Builtin"))
				definition := getMultiMapValue(configuration, type . target . ".Actions.Builtin", action, false)

			try {
				if definition {
					definition := string2Values("|", definition)
					parameters := []

					loop definition[5] {
						parameter := string2Values("|", getMultiMapValue(configuration, type . target . ".Actions.Parameters", action . "." . A_Index, ""))

						if (parameter.Length >= 5) {
							enumeration := string2Values(",", parameter[3])

							if (enumeration.Length = 0)
								enumeration := false

							required := ((parameter[4] = kTrue) ? kTrue : ((parameter[4] = kFalse) ? false : parameter[4]))

							parameters.Push(LLMTool.Function.Parameter(parameter[1], parameter[5], parameter[2], enumeration, required))
						}
					}

					enoughData := ((definition[3] = kTrue) ? true : ((definition[3] = kFalse) ? false : definition[3]))
					confirm := ((definition[4] = kTrue) ? true : ((definition[4] = kFalse) ? false : definition[4]))

					switch definition[1], false {
						case "Assistant.Method":
							handler := callMethod.Bind(definition[2], enoughData, confirm, parameters)
						case "Assistant.Rule":
							handler := callRule.Bind(action, definition[2], enoughData, confirm, parameters)
						case "Assistant.Script":
							handler := callScript.Bind(action, definition[2], enoughData, confirm, parameters)
						case "Controller.Method":
							handler := callControllerMethod.Bind(definition[2], enoughData, confirm, parameters)
						case "Controller.Function":
							handler := callControllerFunction.Bind(definition[2], enoughData, confirm, parameters)
						default:
							throw "Unknown action type (" definition[1] . ") detected in createTools..."
					}

					if handler
						tools.Push(LLMTool.Function(action, definition[6], parameters, handler))
				}
				else
					throw "Unknown action (" action . ") detected in createTools..."
			}
			catch Any as exception {
				logError(exception, true)
			}
		}

	if explainReasoning {
		parameters := [LLMTool.Function.Parameter("explanation", "Your thoughts and conclusions that led to your last function call.", "String")]

		tools.Push(LLMTool.Function("__explain_reasoning__"
								  , "Call __explain_reasoning__ additionally if you call any function and provide an explanation of your thoughts and conclusions, if possible."
								  , parameters, callMethod.Bind("explain" . type . "Reasoning", false, false, parameters)))
	}

	return tools
}

normalizeArguments(arguments, remote := false) {
	local result := []
	local ignore, argument

	loop arguments.Length {
		if arguments.Has(A_index)
			argument := arguments[A_Index]
		else
			argument := unset

		if (!isSet(argument) || (argument = kNotInitialized) || (argument = kUndefined) || (argument = kNull))
			result.Push(remote ? kUndefined : unset)
		else
			try {
				if ((InStr(argument, "?") = 1) || (InStr(argument, "!") = 1))
					result.Push(remote ? kUndefined : unset)
				else
					result.Push(argument)
			}
			catch Any {
				result.Push(argument)
			}
		}

	return result
}