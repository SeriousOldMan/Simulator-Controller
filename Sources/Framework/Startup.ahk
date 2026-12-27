;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - Global Functions                ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO)                                    ;;;
;;;   License:    (2027) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Global Include Section                          ;;;
;;;-------------------------------------------------------------------------;;;

#Include "Framework.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\Framework\Extensions\Task.ahk"
#Include "..\Framework\Extensions\Messages.ahk"
#Include "..\Framework\Extensions\FTP.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                         Public Constant Section                         ;;;
;;;-------------------------------------------------------------------------;;;

global kGuardExit := true


;;;-------------------------------------------------------------------------;;;
;;;                        Internal Constant Section                        ;;;
;;;-------------------------------------------------------------------------;;;

global kUninstallKey := "SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SimulatorController"

global kDetachedInstallation := false
global kProperInstallation := true


;;;-------------------------------------------------------------------------;;;
;;;                    Private Function Declaration Section                 ;;;
;;;-------------------------------------------------------------------------;;;

coreCall(function, arguments*) {
	local callable, object

	try {
		function := %function%
	}
	catch Any {
		try {
			if InStr(function, ".") {
				callable := string2Values(".", function)

				loop callable.Length
					if (A_Index = callable.Length) {
						function := object.%callable[A_Index]%

						if isInstance(function, Func)
							function := ObjBindMethod(object, callable[A_Index])
					}
					else if (A_Index = 1)
						object := %callable[A_Index]%
					else
						object := object.%callable[A_Index]%
			}
		}
		catch Any {
			function := false
		}
	}

	if function
		function.Call(arguments*)
}

loadSimulatorConfiguration() {
	global kSimulatorConfiguration, kVersion, kDatabaseDirectory, kAHKDirectory, kMSBuildDirectory, kNirCmd, kSox, kSilentMode, kDiagnosticsStartup

	local appName := StrSplit(A_ScriptName, ".")[1]
	local packageInfo, type, pid, path, argIndex, settings, usage, diagnostics

	if kLogStartup
		logMessage(kLogOff, "Loading configuration...")

	updateNeeded(components) {
		local component, version, ignore, path, part, type, installedVersion

		for component, version in components {
			path := Trim(getMultiMapValue(packageInfo, "Components", component . "." . version . ".Path", ""))

			if (path && (path != "") && (path != "."))
				path := (kHomeDirectory . path . "\")
			else
				path := kHomeDirectory

			if !FileExist(path)
				return true

			for ignore, part in string2Values(",", getMultiMapValue(packageInfo, "Components", component . "." . version . ".Content")) {
				type := FileExist(path . part)

				if !type
					return true
				else if InStr(type, "D") {
					installedVersion := getMultiMapValue(readMultiMap(path . part . "\VERSION"), "Component", "Version", false)

					if (installedVersion != version)
						return true
				}
			}
		}

		return false
	}

	if kLogStartup
		logMessage(kLogOff, "Checking downloadable component versions...")

	argIndex := inList(A_Args, "-Configuration")

	if argIndex {
		kSimulatorConfiguration := readMultiMap(A_Args[argIndex + 1])

		setLanguage(getMultiMapValue(kSimulatorConfiguration, "Configuration", "Language", getSystemLanguage()))
	}
	else {
		kSimulatorConfiguration := readMultiMap(kConfigDirectory . "Simulator Configuration.ini")

		addMultiMapValues(kSimulatorConfiguration, readMultiMap(kSimulatorConfigurationFile))

		if !FileExist(getFileName(kSimulatorConfigurationFile, kUserConfigDirectory))
			setLanguage(getSystemLanguage())
		else
			setLanguage(getMultiMapValue(kSimulatorConfiguration, "Configuration", "Language", getSystemLanguage()))
	}

	packageInfo := readMultiMap(kHomeDirectory . "VERSION")
	type := getMultiMapValue(packageInfo, "Current", "Type", false)

	if type {
		if (inList(kForegroundApps, appName) && !inList(A_Args, "-Repair"))
			if updateNeeded(string2Map(",", "->", getMultiMapValue(packageInfo, type, "Components", ""))) {
				Run("`"" . kBinariesDirectory . "Simulator Tools.exe`" -Repair -Start `"" . A_ScriptName . "`"")

				ExitApp(0)
			}

		kVersion := getMultiMapValue(packageInfo, type, "Version", false)

		if !kVersion
			kVersion := getMultiMapValue(packageInfo, "Release", "Version", "0.0.0.0-dev")
	}
	else
		kVersion := getMultiMapValue(packageInfo, "Current", "Version", getMultiMapValue(packageInfo, "Version", "Current", "0.0.0.0-dev"))

	if kLogStartup
		logMessage(kLogOff, "Starting common runtime...")

	pid := ProcessExist()

	logMessage(kLogOff, "---------------------------------------------------------------------")
	logMessage(kLogOff, translate("      Running ") . StrSplit(appName, ".")[1] . " (" . kVersion . ") [" . pid . "]")
	logMessage(kLogOff, "---------------------------------------------------------------------")

	if (kSimulatorConfiguration.Count == 0)
		logMessage(kLogCritical, translate("No configuration found - please run the configuration tool"))

    logMessage(kLogInfo, translate("Installation path set to ") . kHomeDirectory)

	path := getMultiMapValue(readMultiMap(kUserConfigDirectory . "Session Database.ini"), "Database", "Path")
	if path {
		kDatabaseDirectory := (normalizeDirectoryPath(path) . "\")

		createDirectory(kDatabaseDirectory)
		createDirectory(kDatabaseDirectory . "Community")
		createDirectory(kDatabaseDirectory . "User")

		if !FileExist(kDatabaseDirectory . "ID")
			FileCopy(kUserConfigDirectory . "ID", kDatabaseDirectory . "ID")

		logMessage(kLogInfo, translate("Session database path set to ") . path)
	}

	path := getMultiMapValue(kSimulatorConfiguration, "Configuration", "AHK Path")
	if path {
		kAHKDirectory := path . "\"

		logMessage(kLogInfo, translate("Aut" . "oHo" . "tkey path set to ") . path)
	}

	path := getMultiMapValue(kSimulatorConfiguration, "Configuration", "MSBuild Path")
	if path {
		kMSBuildDirectory := path . "\"

		logMessage(kLogInfo, translate("MSBuild path set to ") . path)
	}

	path := getMultiMapValue(kSimulatorConfiguration, "Configuration", "NirCmd Path")
	if path {
		kNirCmd := path . "\NirCmd.exe"

		logMessage(kLogInfo, translate("NirCmd executable set to ") . kNirCmd)
	}
	else
		logMessage(kLogWarn, translate("NirCmd executable not configured"))

	path := getMultiMapValue(kSimulatorConfiguration, "Voice Control", "SoX Path")
	if path {
		kSoX := path . "\sox.exe"

		logMessage(kLogInfo, translate("SoX executable set to ") . kSox)
	}
	else
		logMessage(kLogWarn, translate("SoX executable not configured"))

	kSilentMode := getMultiMapValue(kSimulatorConfiguration, "Configuration", "Silent Mode", false)

	settings := readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))

	if (getMultiMapValue(settings, "Debug", "Debug", kUndefined) = kUndefined)
		if (!A_IsCompiled || getMultiMapValue(kSimulatorConfiguration, "Configuration", "Debug", false))
			setDebug(true)

	if (getMultiMapValue(settings, "Debug", "LogLevel", kUndefined) = kUndefined)
		if !isDevelopment()
			setLogLevel(inList(kLogLevelNames, getMultiMapValue(kSimulatorConfiguration, "Configuration", "Log Level", "Warn")))

	if getMultiMapValue(settings, "Diagnostics", "Usage", true) {
		Task.startTask(() {
			local usage, diagnostics

			if FileExist(kUserHomeDirectory . "Diagnostics\Usage.stat")
				usage := readMultiMap(kUserHomeDirectory . "Diagnostics\Usage.stat")
			else {
				usage := newMultiMap()

				setMultiMapValue(usage, "General", "Created", A_Now)
			}

			setMultiMapValue(usage, "General", "Updated", A_Now)

			diagnostics := getMultiMapValues(settings, "Diagnostics")

			if (diagnostics.Count > 0)
				setMultiMapValues(usage, "Diagnostics", diagnostics)
			else
				setMultiMapValue(usage, "Diagnostics", "Default", true)

			setMultiMapValue(usage, "Applications", appName, getMultiMapValue(usage, "Applications", appName, 0) + 1)

			writeMultiMap(kUserHomeDirectory . "Diagnostics\Usage.stat", usage)
		}, 1000, kLowPriority)
	}

	if kLogStartup
		logMessage(kLogOff, "Common runtime started...")
}

initializeEnvironment() {
	global kSimulatorConfiguration, kDetachedInstallation, kProperInstallation, kTempDirectory, kProgramsDirectory
	global kUserHomeDirectory, kBuildConfiguration

	local installOptions, installLocation, userLocation, install, newID, idFileName, ID, ticks
	local wait, major, minor, msgResult, path, settings, buildConfiguration

	if kLogStartup
		logMessage(kLogOff, "Initializing environment...")

	settings := readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))

	path := getMultiMapValue(settings, "Locations", "Temp", false)
	if path
		kTempDirectory := (normalizeDirectoryPath(path) . "\")

	path := getMultiMapValue(settings, "Locations", "Programs", false)
	if path
		kProgramsDirectory := (normalizeDirectoryPath(path) . "\")

	if !isDebug() {
		if FileExist(kConfigDirectory . "Simulator Controller.install") {
			installOptions := readMultiMap(kConfigDirectory . "Simulator Controller.install")
			installLocation := getMultiMapValue(installOptions, "Install", "Location", "..\")

			if ((installLocation = "*") || (installLocation = "..\"))
				kDetachedInstallation := true
		}

		installOptions := readMultiMap(A_MyDocuments . "\Simulator Controller\Config\Simulator Controller.install")

		installLocation := getMultiMapValue(installOptions, "Install", "Location"
														  , RegRead("HKLM\" . kUninstallKey, "InstallLocation", ""))
		userLocation := getMultiMapValue(installOptions, "Install", "User"
													   , RegRead("HKLM\" . kUninstallKey, "UserLocation", kUserHomeDirectory))

		if !isDetachedInstallation() {
			if kLogStartup
				logMessage(kLogOff, "Ensuring correct installation...")

			install := (installLocation && (installLocation != "") && (InStr(kHomeDirectory, installLocation) != 1))
			install := (install || !installLocation || (installLocation = ""))

			if (install || inList(A_Args, "-Repair"))
				kProperInstallation := false

			if (!isProperInstallation() && inList(kForegroundApps, StrSplit(A_ScriptName, ".")[1])) {
				kSimulatorConfiguration := readMultiMap(kSimulatorConfigurationFile)

				if !FileExist(getFileName(kSimulatorConfigurationFile, kUserConfigDirectory))
					setLanguage(getSystemLanguage())
				else
					setLanguage(getMultiMapValue(kSimulatorConfiguration, "Configuration", "Language", getSystemLanguage()))

				msgResult := withBlockedWindows(MsgDlg, translate("You have to install Simulator Controller before starting any of the applications. Do you want run the Setup now?")
													  , translate("Installation")
													  , {Options: 262436, Mode: "Question"
													   , Buttons: collect(["Yes", "No"], translate)})

				if (msgResult = translate("Yes"))
					Run((!A_IsAdmin ? "*RunAs `"" : "`"") . kBinariesDirectory . "Simulator Tools.exe`"")

				ExitApp(0)
			}
		}
	}
	else {
		installOptions := readMultiMap(A_MyDocuments . "\Simulator Controller\Config\Simulator Controller.install")

		installLocation := getMultiMapValue(installOptions, "Install", "Location"
														  , RegRead("HKLM\" . kUninstallKey, "InstallLocation", ""))
		userLocation := getMultiMapValue(installOptions, "Install", "User"
													   , RegRead("HKLM\" . kUninstallKey, "UserLocation", kUserHomeDirectory))
	}

	if !InStr(normalizeDirectoryPath(userLocation), A_MyDocuments . "\Simulator Controller") {
		deleteFile(A_MyDocuments . "\Simulator Controller\Config\ID")
		deleteFile(A_MyDocuments . "\Simulator Controller\Config\UPDATES")

		deleteDirectory(A_MyDocuments . "\Simulator Controller\Temp")

		path := getMultiMapValue(readMultiMap(kUserConfigDirectory . "Session Database.ini"), "Database", "Path")
		if (!path || !InStr(path, A_MyDocuments . "\Simulator Controller\Database"))
			deleteDirectory(A_MyDocuments . "\Simulator Controller\Database")

		path := []

		loop Files, A_MyDocuments . "\Simulator Controller\*.*", "D"
			if !inList(["Config", "Plugins", "Database"], A_LoopFileName)
				path.Push(A_LoopFileFullPath)

		do(path, deleteDirectory)
	}

	initializeUserPaths(userLocation)

	buildConfiguration := getMultiMapValue(readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))
										 , "Build", "Configuration", kUndefined)

	if (buildConfiguration != kUndefined)
		kBuildConfiguration := buildConfiguration

	if kLogStartup
		logMessage(kLogOff, "Preparing standard folders...")

	createDirectory(A_MyDocuments . "\Simulator Controller")
	createDirectory(A_MyDocuments . "\Simulator Controller\Config")
	createDirectory(A_MyDocuments . "\Simulator Controller\Plugins")

	createDirectory(normalizeDirectoryPath(kUserHomeDirectory))
	createDirectory(kUserHomeDirectory . "Config")
	createDirectory(kUserHomeDirectory . "Actions")
	createDirectory(kUserHomeDirectory . "Rules")
	createDirectory(kUserHomeDirectory . "Scripts")
	createDirectory(kUserHomeDirectory . "Instructions")
	createDirectory(kUserHomeDirectory . "Garage")
	createDirectory(kUserHomeDirectory . "Garage\Definitions")
	createDirectory(kUserHomeDirectory . "Garage\Rules")
	createDirectory(kUserHomeDirectory . "Garage\Definitions\Cars")
	createDirectory(kUserHomeDirectory . "Garage\Rules\Cars")
	createDirectory(kUserHomeDirectory . "Validators")
	createDirectory(kUserHomeDirectory . "Logs")
	createDirectory(kUserHomeDirectory . "Diagnostics")
	createDirectory(kUserHomeDirectory . "Sounds")
	createDirectory(kUserHomeDirectory . "Splash Media")
	createDirectory(kUserHomeDirectory . "Screen Images")
	createDirectory(kUserHomeDirectory . "Translations")
	createDirectory(kUserHomeDirectory . "Grammars")
	createDirectory(kUserHomeDirectory . "Simulator Data")
	createDirectory(kDatabaseDirectory)
	createDirectory(kDatabaseDirectory . "Community")
	createDirectory(kDatabaseDirectory . "User")
	createDirectory(kTempDirectory)
	createDirectory(kProgramsDirectory)

	if FileExist(kResourcesDirectory . "Templates") {
		if !FileExist(A_MyDocuments . "\Simulator Controller\Plugins\Controller Plugins.ahk")
			FileCopy(kResourcesDirectory . "Templates\Controller Plugins.ahk", A_MyDocuments . "\Simulator Controller\Plugins")

		if !FileExist(A_MyDocuments . "\Simulator Controller\Plugins\Configuration Plugins.ahk")
			FileCopy(kResourcesDirectory . "Templates\Configuration Plugins.ahk", A_MyDocuments . "\Simulator Controller\Plugins")

		if !FileExist(A_MyDocuments . "\Simulator Controller\Plugins\Simulator Providers.ahk")
			FileCopy(kResourcesDirectory . "Templates\Simulator Providers.ahk", A_MyDocuments . "\Simulator Controller\Plugins")
	}

	newID := !FileExist(kUserConfigDirectory . "ID")

	if !newID {
		idFileName := kUserConfigDirectory . "ID"

		try {
			ID := StrSplit(FileRead(idFileName), "`n", "`r")[1]

			newID := ((ID = false) || (Trim(ID) = ""))
		}
		catch Any {
			newID := true
		}
	}

	if newID {
		ID := createGUID()

		deleteFile(kUserConfigDirectory . "ID")

		FileAppend(ID, kUserConfigDirectory . "ID")
	}

	if !FileExist(kDatabaseDirectory . "ID")
		FileCopy(kUserConfigDirectory . "ID", kDatabaseDirectory . "ID")

	if (!FileExist(kUserConfigDirectory . "UPDATES") && FileExist(kResourcesDirectory . "Templates"))
		FileCopy(kResourcesDirectory . "Templates\UPDATES", kUserConfigDirectory)

	registerMessageHandler("Core", functionMessageHandler)

	SetWorkingDir(kUserHomeDirectory)
}


;;;-------------------------------------------------------------------------;;;
;;;                    Public Function Declaration Section                  ;;;
;;;-------------------------------------------------------------------------;;;

processCall(process, function, arguments*) {
	local pid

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

	if !InStr(process, ".exe")
		process .= ".exe"

	pid := ProcessExist(process)

	if pid {
		messageSend(kProcMessage, "Core", "coreCall:" . values2String(";", function, normalizeArguments(arguments, true)*), pid)

		return true
	}
	else
		return false
}

isDetachedInstallation() {
	return kDetachedInstallation
}

isProperInstallation() {
	return kProperInstallation
}


;;;-------------------------------------------------------------------------;;;
;;;                         Initialization Section                          ;;;
;;;-------------------------------------------------------------------------;;;

initializeEnvironment()
loadSimulatorConfiguration()