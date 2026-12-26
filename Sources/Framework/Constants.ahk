;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - Global Constants Library        ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2027) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Public Constant Section                         ;;;
;;;-------------------------------------------------------------------------;;;

global kAHKDirectory := "C:\Program Files\Aut" . "oHo" . "tkey\"
global kMSBuildDirectory := ""

global kHomeDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\" : "\..\..\"))
global kUserHomeDirectory := A_MyDocuments . "\Simulator Controller\"

global kResourcesDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Resources\" : "\..\..\Resources\"))
global kSourcesDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Sources\" : "\..\..\Sources\"))
global kFrameworkDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Sources\Framework\" : "\..\..\Sources\Framework\"))
global kExtensionsDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Sources\Framework\Extensions\" : "\..\..\Sources\Framework\Extensions\"))
global kBinariesDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Binaries\" : "\..\..\Binaries\"))

global kLogsDirectory := kUserHomeDirectory . "Logs\"
global kTempDirectory := kUserHomeDirectory . "Temp\"
global kProgramsDirectory := kUserHomeDirectory . "Programs\"
global kDatabaseDirectory := kUserHomeDirectory . "Database\"

global kPluginsDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Sources\Plugins\" : "\..\..\Sources\Plugins\"))
global kUserPluginsDirectory := kUserHomeDirectory . "Plugins\"

global kConfigDirectory := normalizeFilePath(A_ScriptDir . (A_IsCompiled ? "\..\Config\" : "\..\..\Config\"))
global kUserConfigDirectory := kUserHomeDirectory . "Config\"

global kTranslationsDirectory := kResourcesDirectory . "Translations\"
global kUserTranslationsDirectory := kUserHomeDirectory . "Translations\"

global kGrammarsDirectory := kResourcesDirectory . "Grammars\"
global kUserGrammarsDirectory := kUserHomeDirectory . "Grammars\"

global kRulesDirectory := kResourcesDirectory . "Rules\"
global kUserRulesDirectory := kUserHomeDirectory . "Rules\"

global kSplashMediaDirectory := kResourcesDirectory . "Splash Media\"
global kUserSplashMediaDirectory := kUserHomeDirectory . "Splash Media\"

global kScreenImagesDirectory := kResourcesDirectory . "Screen Images\"
global kUserScreenImagesDirectory := kUserHomeDirectory . "Screen Images\"

global kButtonBoxImagesDirectory := kResourcesDirectory . "Button Box Images\"
global kStreamDeckImagesDirectory := kResourcesDirectory . "Stream Deck Images\"
global kIconsDirectory := kResourcesDirectory . "Icons\"

global kSimulatorConfigurationFile := "Simulator Configuration.ini"
global kSimulatorSettingsFile := "Simulator Settings.ini"

global kUndefined := "__Undefined__"
global kNotInitialized := "__NotInitialized__"
global kVersion := "0.0.0.0-dev"

global kSimulatorConfiguration := newMultiMap()

global kSilentMode := false

global kNirCmd := false
global kSoX := false

global kBackgroundApps := ["Simulator Tools", "Simulator Download", "Database Synchronizer", "Simulator Controller", "Voice Server", "Driving Coach", "Race Engineer", "Race Strategist", "Race Spotter", "Race Settings", "Team Server", "Process Manager"]

global kForegroundApps := ["Simulator Startup", "System Monitor", "Simulator Setup", "Simulator Configuration", "Simulator Settings", "Server Administration", "Session Database", "Race Reports", "Race Settings", "Solo Center", "Team Center", "Strategy Workbench", "Setup Workbench"]

global kRaceAssistants := ["Driving Coach", "Race Engineer", "Race Strategist", "Race Spotter"]

global k1WayToggleType := "1WayToggle"
global k2WayToggleType := "2WayToggle"
global kButtonType := "Button"
global kDialType := "Dial"
global kCustomType := "Custom"

global kTrue := "true"
global kFalse := "false"

global kNull := "null"

global kActivate := "activate"
global kDeactivate := "deactivate"

global kIncrease := "increase"
global kDecrease := "decrease"

global kLogDebug := 1
global kLogInfo := 2
global kLogWarn := 3
global kLogCritical := 4
global kLogOff := 5

global kLogLevels := Map("Off", kLogOff, "Debug", kLogDebug, "Info", kLogInfo, "Warn", kLogWarn, "Critical", kLogCritical)
global kLogLevelNames := ["Debug", "Info", "Warn", "Critical", "Off"]


;;;-------------------------------------------------------------------------;;;
;;;                   Private Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

initializeUserPaths(userPath) {
	global kUserHomeDirectory, kLogsDirectory, kTempDirectory, kProgramsDirectory, kDatabaseDirectory
	global kUserPluginsDirectory, kUserConfigDirectory, kUserTranslationsDirectory
	global kUserGrammarsDirectory, kUserRulesDirectory
	global kUserSplashMediaDirectory, kUserScreenImagesDirectory

	kUserHomeDirectory := (normalizeDirectoryPath(userPath) . "\")

	kLogsDirectory := kUserHomeDirectory . "Logs\"
	kTempDirectory := kUserHomeDirectory . "Temp\"
	kProgramsDirectory := kUserHomeDirectory . "Programs\"
	kDatabaseDirectory := kUserHomeDirectory . "Database\"

	kUserPluginsDirectory := kUserHomeDirectory . "Plugins\"
	kUserConfigDirectory := kUserHomeDirectory . "Config\"
	kUserTranslationsDirectory := kUserHomeDirectory . "Translations\"
	kUserGrammarsDirectory := kUserHomeDirectory . "Grammars\"
	kUserRulesDirectory := kUserHomeDirectory . "Rules\"
	kUserSplashMediaDirectory := kUserHomeDirectory . "Splash Media\"
	kUserScreenImagesDirectory := kUserHomeDirectory . "Screen Images\"
}

initializeConstants() {
	local userLocation := getMultiMapValue(readMultiMap(A_MyDocuments . "\Simulator Controller\Config\Simulator Controller.install")
										 , "Install", "User"
										 , RegRead("HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SimulatorController"
												 , "UserLocation", kUserHomeDirectory))

	initializeUserPaths(userLocation)
}


;;;-------------------------------------------------------------------------;;;
;;;                         Initialization Section                          ;;;
;;;-------------------------------------------------------------------------;;;

initializeConstants()