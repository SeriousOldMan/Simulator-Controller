# Latest stable release

## 7.4.3.0

#### Date: 01/01/27

#### Fixes

  - Fixed a naming issue for "Setup Workbench" where the driver name for recorded telemetry was set to "John Doe".
  - Added several missing translations for all languages.
  - Added a workaround for the partially inactive tray menu of applications when screen scaling is active.

#### Changes

  - Changes to track automations in the "Session Database" are now saved automatically. The "Save" button has been removed.
  - The selected track automation can be saved to a file and can be uploaded to a different car on the same track or can be passed to a team mate, or...
  - You can now control which telemetry data is displayed in the Telemetry Viewer while driving using the settings dialog of the Telemetry Viewer.
  - Additional data for sector times and weather is now recorded for telemetry in the "Setup Workbench".
  - A new documentation chapter for [hotkeys](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Hotkeys) has beed added.
  - [Experts] A [script editor for Lua](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-controller) has been integrated for controller function actions. This will make using *Lua* scripts for controller actions much more convinient.
  - [Experts] The same script editor is available for [track automation actions](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Spotter#track-automation).
  - [Experts] And you can now specify a script, command file or an application to be executed as part of the startup process defined by a [Startup Profile](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#startup-profiles). A script editor for *Lua* is also available. 
  - [Experts] The *Lua* integration as script engine has been updated and extended. Some of the changes may require a change in your scripts, so read the following carefully.
    - All module names in the *Lua* [script modules](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules) are now in lowercase to comply with *Lua* naming conventions.
    - Many names for objects and functions in the *Lua* [script modules](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules) have also changed to comply with *Lua* naming conventions. However, the old names are still supported for backward compatibility, but are deprecated and may be removed in a future version.
    - The script module *Environment* has been renamed to ["runtime"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-runtime) and the content has changed. The *old* module is still available, but is deprecated +
	and may be removed in a future version.
	- The global script variable "Answer" used in [LLM answer filters](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#answer-filter) is now also in lowercase. As before the uppercase variable is still available, but deprecated.
	- The global script variable "Arguments" used in all *Lua* scripts started by the [execute controller action](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions#trigger-actions) is in lowercase as well. The uppercase variable is still available, but deprecated.
	- Several builtins for the [strategy validation script](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Strategy-Workbench#script-based-validation) supported by the "Strategy Workbench" have changed as well. And also the old names are supported here for backward compatibility, but are deprecated.
    - The topics in the [script module "assistants"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-assistants) for *Lua* scripts has changed. The *old* topics are still available, but are deprecated and may be removed in a future version.
    - The functions "Assistant.RaiseEvent" and "Assistant.TriggerAction" have been renamed to "assistant.raise" and "assistant.trigger" in the [script module "assistants"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-assistants) for *Lua* scripts. You should change your scripts if you are using this module, because the *old* names are deprecated and may be removed in a future version.
    - The [script module "assistants"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-assistants) for *Lua* scripts exports a new function "speak", which let you trigger an Assistant to speak a given phrase. 
    - A new [script module](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-actions) has been added for *Lua* scripts which provides a convenient use of all [controller action functions](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions).
	- The *Function.Call* and *Controller.Call* functions have been deprecated and are substituted by a more general *process.call* function, which is exported by the [script module "environment"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Script-Modules#module-environment).
    - The "extern" function in *Lua* scripts now can handle object notations like in *extern("RaceEngineer.Instance.planPitstop")*.
  - [Experts] A few changes have been made to the predefined rule sets as well:
    - The *Function.Call* and *Controller.Call* actions and predicates have been deprecated and are substituted by the general *Process.Call* (available both as action and predicate). 
  - [Experts] Several more functions, actions and predicates for scripts and rules now offer the to trigger the corresponding functionality in another Assistant. This together with additional changes in the upcoming releases will allow for a whole new level of collabarotion between the Assistants.
  - [Important] A new interprocess message type using shared memory is supported, which now is the default. It is much more efficient and does not use filesystem anymore. However, the old file based messaging is still active, cause the new one needs some more testing. But you can use a [core setting](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#message-settings), if you want to give it a try.
  - [Important] A new version of the local LLM Runtime is available. If you are using the local runtime, please follow the instructions in the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-743).
  - [Developer] *CaseInsenseMap* has been renamed to *CaseInsensitiveMap* and *CaseInsenseDefaultMap* has been renamed to *CaseInsensitiveDefaultMap*
  - [Internal] Updated all copyright notes to 2027.
  - [Internal] Migrated to AHK 2.1-alpha.41.
  - New car models for "Setup Workbench":
    - Assetto Corsa EVO (by @\|FuZzYyY\|)
	  - Lamborghini Temerario
	  - Ferrari Purosangue
	  - Mercedes-AMG A45 S 4MATIC+

# Upcoming release

Not yet planned...

# Release history

## 7.4.2.2

#### Date: 12/22/26

#### Fixes

  - Fixed another set of issues related to the breaking change in the *iRacing* API. These issues prevented the "Solo Center" to start correctly. Furthermore many data items like driver names, track names and car names showed a **"** in their text.
  - Fixed a bug that prevented the logbook entry to be created correctly when using the Issue Analyzer of "Setup Workbench".

## 7.4.2.1

#### Date: 12/21/26

#### Fixes

  - Fixed several bugs related to car and track names reported by simulators (especially *iRacing*) which cannot be used as file and directory names and provoke operating system exceptions. Saving of sessions in "Solo Center" and "Team Center" were affected.
  
## 7.4.2.0

#### Date: 12/18/26

#### Fixes

  - Fixed the meta data for the Genesis GMR-001 in *Le Mans Ultimate*, which was formerly named "GMR001" by the simulator. If you already have driven this car and collected some data, take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-742).
  - Fixed the startup sequence in "Simulator Startup", when no units had been defined so far.

#### Changes

  - You can now define different names for the *Conversation*, *Driver* and *Data* roles in the [user profile](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#changing-your-name).
  - When saving a lap telemetry, that was recorded with the "Solo Canter" or "Team Center", the suggested name now follows the [naming conventions from the documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Database#naming-conventions).
  - [Startup profiles](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#startup-profiles) can now be reordered.
  - Support has been added for the Yandex V3 speech synthesis API. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#yandex) for more information.
  - [Internal] Extended the special character filter for car and track names provided by the simulators, which are used as folder names and part of file paths.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-742) if you have used the Genesis GMR-001 already.

> ###### Important
>
> Since the last Windows patch day, several user see the following error in the logs:
>
> *Unexpected exception encountered in #1 at line 14695: (123) The filename, directory name, or volume label syntax is incorrect.*
>
> The problem seems to heal itself by a restart, but will come back randomly. The release of today contains special logging which will give me more information about the cause of this problem. Therefore, if you encounter this problem, let me know and send me a ZIP of the log files.

## 7.4.1.0

#### Date: 12/11/26

#### Fixes

  - Fixed a couple of track names for *Le Mans Ultimate*.
  - Fixed a wrong question dialog definition when manually adding drivers to the stint plan in "Team Center".
  - Fixed another bug that prevented the state and Assistant knowledge handover to the next driver in team races with *Le Mans Ultimate*.
  - Fixed the lap history cleanup in the knowledge base of the Race Assistants.
  - Fixed several bugs in the *Lua* script interface for the Race Assistants, especially for the *Assistant.Ask* and *Assistant.Command* functions, that did not handle the optional arguments correctly.
  - Fixed a crash, when *Assistant.Command* is called from a rule or script with a supplied optional argument.
  - Fixed the LLM tool/function handling for the Driving Coach. An exception was thrown due to a wrong signature of *getTools* when a *Reasoning* booster had been activated for the Coach.
  - Fixed the signature of the builtin action "report_low_energy" for the *Reasoning* booster of the Race Engineer.

#### Changes

  - The current reference lap chosen by the Driving Coach is now available in several places in Simulator Controller.
    - The name of the reference lap is displayed in the [dashboard of the "System Monitor"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#monitoring-health-and-activities).
	- The currently chosen reference lap is also available in the "Session State.json" file created by the ["Integration" plugin](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Plugins-&-Modes#plugin-integration).
	- And you can display the name of the reference lap also in dashboards and overlays using the [SimHub plugin](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Plugins-&-Modes#simhub-plugin).
  - Full support for the weather forecast has been added for *rFactor 2*. This data is acquired by using the REST/JSON API of *rFactor 2*.
    - New [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#simulator-settings) have been introduced to finetune the handling of the REST/JSON API.
  - Extensive update of the Assistant grammars for Russian by @Samat Gimadeev.
  - The complete collection of car, tyres and track data for *RaceRoom Racing Experience* has been updated by @inthebagbud UK.
  - Updated 137 car definition files for *RaceRoom Racing Experience* for the "Setup Workbench" by @inthebagbud UK.
  - Added 93 car definition files for *RaceRoom Racing Experience* for the "Setup Workbench" by @inthebagbud UK.
  - The actions input field for [controller actions in "Simulator Configuration"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-controller) now supports an additional pop-up editor for very long actions.
  - [Internal] Migrated to AHK 2.1-alpha.40.
  - New car models for "Setup Workbench":
    - Le Mans Ultimate
	  - Chevrolet Camaro ZL1

## 7.4.0.0

#### Date: 12/04/26

#### Fixes

  - Fixed several command grammars for the Russian language.
  - Fixed some errors in the Polish grammars.
  - Also fixed a few commands for the Japanese language.
  - Fixed a race condition in the "Session Database", when selecting car, track, and so on, that caused the reloading of the current data in the main list to fail.
  - Fixed a bug in the GIF viewer, that caused an endless loop of exceptions when the parent window has been closed.
  - Fixed a bug that prevented the file chooser dialog to be opened from the track automation dialog.

#### Changes

  - The Driving Coach supports a new coaching mode, which helps you to position the car optimal on the track for a perfect entry into the next corner. This is comparable to the ideal line display offered by some simulators, though without those unsightly green markings on the track, which don’t exactly help with immersion, do they?
    - [Documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#practicing-the-ideal-line) has been added for the Driving Coach.
	- A [new voice command](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#list-of-all-voice-commands) has been added to activate this mode.
	- The ideal line coaching mode can also be activated from the tray menu of the "Simulator Controller" process.
	- And of course, it is also available as controller action for your Stream Deck, Button Box or your steering wheel.
	- Lastly, it is available as [selectable function](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#startup-profiles) for a Startup Profile.
	- Several new settings are available in the ["Session Database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#driving-coach-settings), which can be used to fine-tune the ideal line coaching.
      - Coach: Deviation from Ideal Line
      - Coach: Start Ideal Line coaching before the start of the Corner
      - Coach: Stop Ideal Line coaching after the start of the Straight
	- A new controller action function ["startLineCoaching"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions) lets you start ideal line coaching from scripts, rules or any other programmatic source.
    - A new icon has been added to the Stream Deck icon set, which can be used to represent the action to activate the new coaching mode.
  - [Experts] The Driving Coach configuration now supports the definition of actions to let you define your own voice commands for the Driving Coach, similar to the actions in the [*Conversation* booster](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#conversation-booster). See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-driving-coach) for more information.
  - [Experts] A new compression and expansion method named "Internal" has been added. It is now the default method to ZIP archive files. The old methods "PowerShell" and "Tar" can still be activated using the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#archive-settings).
  
## 7.3.6.0

#### Date: 11/27/26

#### Fixes

  - Fixed a redrawing problem in the logbook of the "Setup Workbench" when the window is resized.
  - Fixed an error in the "Team Center" when a session is automatically restarted.
  - Fixed a bug, that prevented the Engineer to welcome you back after a driver swap in a team session.
  - Fixed external references using the "#" operator in the Rule Engine for global variables in the host language.
  - Fixed several Spotter phrases for the Japanese language.
  - Fixed a bug in date/time comparison. This bug could cause numerous problems, among others a failure to load articles for the "News, tips & tricks" system, but also in the handling of automatic updates.
  - With great support of @Timmermann, we could fix another bug related to the "News, tips & tricks" system, which also prevented articels to pop up.
  - Fxied the selection of the default units, when adding a new Startup Profile.
  
#### Changes

  - 138 car models for *RaceRoom Racing Experience* have been added to the "Setup Workbench" by @inthebagbud UK. It is still not possible to edit setup files for this simulator using the "Setup Workbench", but you will now get car specific setup recommendations.
  - The data-driven tyre wear prediction has been optimized. High tyre wear outside the standard distribution caused by spins, for example, is ignored now.
  - The event editor for Assistant boosters now supports an additional pop-up editor for very long LLM instruction phrases. See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#managing-events) for more information.
  - The grammar postprocessor introduced with Release 7.3.4 has been extended for the Russian language.
  - Added a new article for the tipps and tricks system about custom coaching modes.
  - [Developer] Special logging has been implemented for knowledge and session state handover between different drivers in a team session. This logging can be enabled in the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#development-settings).
  
## 7.3.5.0

#### Date: 11/20/26

#### Fixes

  - Fixed the state of track sections for track maps created before the introduction of the *Active* state handling. The default should have been active, but a critical bug prevented that. This caused track sections for these track maps to be ignored.
  - Fixed the display of the laps driven on a specific tyre in the "System Monitor". The value is and was always correct in the underlying data, but the value displayed on the *Session* page of the "System Monitor" was in many cases the number of laps already driven in the current session.
  - Fixed the same bug for the "Integration" plugin and the data integration with SimHub.
  - Fixed a bug introduced recently that prevented the zoom factor to be used in the Telemetry Viewer.
  - Fixed a critical bug in the "Driving Coach", that prevented loading the reference lap in mode "Fastest (incl. Community)" in case of a name conflict.
  
#### Changes

  - Another bunch of improvements and additions for the log book in the "Setup Workbench":
    - The name of a session entry in the logbook can be changed.
	- It is possible to create a full report for a session (for printing, for example).
	- The relative increment values are now shown in the legend of the recommendations chart.
	- For all this see the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#logbook-browser) for more information.
  - The final race review given by the Race Strategist will now be suppressed, when the Strategist is muted or silent.
  - The documentation has been given a lot of love and many specially marked tips have been included.
  - Added a date column to the session list in the "Session Database".
  - [Experts] A new input audio route named "Chat" is supported for the voice interaction with an in-game chat system.
  - [Experts] Improved audio handling for the different coaching modes when audio routes are in effect for the "Driving Coach". Sound volume settings can now be used without specifying an audio device.
  - [Internal] Migrated to AHK 2.1-alpha.39.
  - Updated car models for "Setup Workbench":
    - Le Mans Ultimate
	  - BMW M4 GT3 (fixed the rear wing settings)
  
## 7.3.4.0

#### Date: 11/13/26

#### Fixes

  - Fixed a bug in the settings dialog of the "System Monitor", that prevented the correct loading of the last saved settings.
  - Fixed several potential UTF-related problems in the track names of *Le Mans Ultimate*.
  - Fixed a bug for the Driving Coach that prevented the Coach from telling you that he is available for coaching when a session restarts.
  - Fixed a bug in the automatic unit selection as defined by a Startup Profile.
  
#### Changes

  - More improvements for the logbooks in the "Setup Workbench":
    - Setup recommendations will now also be written to the logbook.
	- It is possible to select the active logbook session in the Logbook Browser. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#logbook-browser) for more information.
  - Implemented a postprocessor for the several languages (incl. Russian) to handle the singular/plural forms of words like lap, second, minute, etc. related to preceeding numbers.
  - The "Solo Center" will now receive data even if some or all Assistants have been disabled. The available data will be quite restricted, though, if the Assistants are deactivated.
  - Multiclass warnings for cars already very close (less than 1 second distance) will no longer be given by the Spotter. Due to the asynchronous processing, this may prevent in many cases superfluous warnings for cars that already have passed or have been passed.

## 7.3.3.0

#### Date: 11/06/26

#### Fixes

  - Fixed several little problems in the Assistants grammars.
  
#### Changes

  - The Pitstop MFD management for *RaceRoom Racing Experience* has been re-implemented. This was necessary to a lot of changes in the recent big "historic" update of *RaceRoom Racing Experience*.
    - The legacy method using the small search images is no longer supported. All refeferences to this method have been removed from the documentation.
	- All available pitstop settings as well as their current values are found using an option walk as in *Assetto Corsa Competizione*.
	- [Important] The new method is still not working, because their is a current bug in the new API of *RaceRoom Racing Experience*. Developers are informed and the new method should work, once this bug has been fixed by the studio.
  - The session state handover at pitstops in *Le Mans Ultimate* team races has been optimized and is more resilient now against sporadic timeouts in the REST/JSON API of *Le Mans Ultimate*.
  - Using the issue analyzer in "Setup Workbench" will now be logged to the log book as well.
  - More unnecessary "Issues" entries are filtered in the log book of the "Setup Workbench".

## 7.3.2.0

#### Date: 10/30/26

#### Fixes

  - Added missing rejoin advice phrase issued by the Spotter for Polish language.
  - Fixed the "Issue..." menu being unavailable when the Characteristics pane is filled to the max in the "Setup Workbench".
  - Fixed lap time corrections based on track position and track distance.
  - Fixed a divide by zero error when analyzing telemetry files in the "Setup Workbench".
  
#### Changes

  - The Spotter can now also inform you about the exact distance (in seconds) to upcoming traffic after an accident or an off-track.
    - New settings "Spotter: Minimum gap for approaching vehicles" and "Spotter: Gap correction for approaching vehicles" in the ["Session Database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#race-spotter-settings), which can be used to fine-tune the timing of the rejoin warning so that the given gap to approaching cars is as exact as possible.
  - A new setting has been added to the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#simulator-settings), which lets you control the timeout for all HTTP requests against the *Le Mans Ultimate* REST API. Increasing this value may help on slower systems, when encountering premature session ends.
  - The support for fixed pitstops in strategy development and simulation has been extended. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Strategy-Workbench#pitstops-fixed) for more information.
  - [Internal] Migrated to AHK 2.1-alpha.37.
    
## 7.3.1.0

#### Date: 10/23/26

#### Fixes

  - Fixed the handling of the *ConstrainWindow* core setting.
  - Fixed a bug, that prevented chat messages to be sent in *rFactor 2*.
  - Fixed chat mode for *Le Mans Ultimate* as well, which completely stopped working with the introduction of *Easy Anti-Cheat*.
  - Fixed another premature session end condition for *Le Mans Ultimate*.
  
#### Changes

  - The Spotter now reminds you to do a proper rejoin after an accident or off-track.
  - Minor enhancements of the new Logbook of the "Setup Workbench"
    - Empty Logbooks will get deleted automatically.
	- The number of available action entries are shown in the list of available Logbooks.
  - Messages for the in-game chat of *Assetto Corsa Competizione*, *rFactor 2* and *Le Mans Ultimate* can now be given by voice. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-chat) for more information.
  - The activation phrase for voice commands of the controller itself can now also contain a name for the controller, so that commands like "Controller, activate wiper" will be possible. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-voice-control) about the *Push-To-Talk* configuration for more information.
  - [Important] It is no longer necessary or even possible to use special keys of AutoHotkey or escape sequences in the message texts of the chat system.
  - [Important] A new version of the local LLM Runtime is available. If you are using the local runtime, please follow the instructions in the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-731).
  - [Internal] Several plugin arguments (*closePitstopMFD* and *openChat*) have been removed for *Le Mans Ultimate*, which are actually not used anymore.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-731) if you are using the chat system and/or if you are using the local LLM Runtime.

## 7.3.0.0

#### Date: 10/16/26

#### Fixes

  - Fixed a bug that caused the driver name to be shown as the internal ID, when recorded telemetry data was saved from the "Setup Workbench".
  - Once again fixed a bug in the new offline installer.
  - Fixed a bug when applying setup recommendations in the "Setup Workbench" with a connected OpenAI model with a version greater or equal to GPT-5.
  - Fixed the Driving Coach *not* to praise a good lap multiple times on tracks with very long laps like Le Mans.
  - Fixed several dangling documentation links in the Wiki, as well as in the application windows.
  
#### Changes

  - The diary system of the "Setup Workbench" has been completely rewritten (and is now named "Logbook").
    - A new logbook browser gives you access to all recent sessions of the "Setup Workbench" and all important actions taken while working with the "Setup Workbench".
    - You can add your own notes to the logbook of the active session.
	- To support all this, a new logbook file format has been implemented.
    - The old diary files will still be preserved, but are invisible to the new logbook browser.
	- See the [new documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#logbook-browser) for more information.
  - An all new USB device manager has been implemented with great support by @Timmermann. This new manager now can handle more than 16 USB devices, thereby solving all issues with unrecognized steering wheels reported by some users.
  - [Internal] Increased compatibility of function/tool calling for OpenAI models with a version greater or equal to GPT-5.
  - [Internal] Migrated to AHK 2.1-alpha.35.
  - [Developer] A Markdown processor and HTML generator has been integrated.

## 7.2.8.0

#### Date: 10/09/26

#### Fixes

  - Fixed a bug, that prevented the program folder to be completely removed, when Simulator Controller was uninstalled.
  - Also fixed a bug, that prevented the user data folder to be removed while uninstalling, when it was not located in the user *Documents* folder.
  - Fixed importing settings in "Session Database" when "Weather" or "Mode" were not selected as "All" for the exported settings.
  - Fixed missing lap time information in the lap selector drop down menu of the Telemetry Viewer, when recording telemetry data in the "Setup Workbench".
  
#### Changes

  - It is now possible to choose between a time-based and a lap-based x-axis for a strategy consumables chart.
  - Added support for the GPT-6 model family of OpenAI.
  - The storage management of persistent application settings (window size and position, chosen menu items, selected functions, and so on) has been completely rewritten. All current settings are preserved and the changes has been thoroughly tested, but if you observe a change in behavior, let me know immediately.
  - [Internal] Migrated to AHK 2.1-alpha.33.
  - [Internal] Added automatic binaries unblocking to the new offline installation process introduced with the last release.
  - [Developer] Introduced a new application settings management module, which prevents the sporadic loss of application setting changes.
  - New and updated car models for "Setup Workbench":
    - Assetto Corsa EVO
	  - Porsche 911 Turbo 3.6 (964) (fixed)
	  - Caterham Academy (fixed caster value unit - clicks instead of degrees)
	  - Caterham 485 CSR
	  - Ferrari 488 Challenge Evo
	  - BMW M3 E30 Sport Evo (Evolution III)
	  - Mercedes 190E 2.5-16 Evo II

## 7.2.7.0

#### Date: 10/02/26

#### Fixes

  - Fixed a very complex problem, that prevented refuel calculation for LMP2 cars in *Le Mans Ultimate*. The bug occurred only when *Le Mans Ultimate* was configured for certain languages ​​that do not use the Latin alphabet, such as Chinese.
  - Fixed several problems, that prevented modified setup files for *Assetto Corsa EVO* to be detected properly by the game.
  
#### Changes

  - Support has been added for full offline installation, which may sometimes be required for our fellows which live behind a great firewall and are not able to use a VPN.
  - [Internal] Improved internal memory management of the Driving Coach.
  - New and updated car models for "Setup Workbench":
    - Assetto Corsa EVO
	  - Porsche 911 GT3 Cup (992) (removed the Caster setting)
	  - Ferrari SF-25 (removed the TC and ABS settings)
	  - Porsche 911 GT3 RS (992)
	  - Caterham Academy
	  - Ferrari F2004

## 7.2.6.0

#### Date: 09/25/26

#### Fixes

  - Fixed a bug in the new standings and gap calculation which showed up sporadically for *iRacing*.
  - A rare bug that prevented the state and Assistant knowledge handover to the next driver in team races with *Le Mans Ultimate* has been fixed.
  - Fixed another rare bug which prevented saving of instructions for Assistant Boosters.
  
#### Changes

  - Added meta data for the tracks of the new *Le Mans Ultimate* DLC.
  - Several optimizations for the telemetry system:
    - The special track spline which is created for *Asetto Corsa Competizione* is now cached and stored together with the track map. This will save one lap for all later telemetry collections.

      Important: If you encounter a problem while collecting telemetry data in *Assetto Corsa Competizione*, delete and re-create the track map.
    - The startup sequence of the telemetry system in "Solo Center" has been optimized, so that for all simulators an additional lap is saved. Telemetry data will now come in for the second lap in most cases, which typically is the first lap with full pace anyway.
  - [Experts] It is now possible to use the asterisk \* as a wildcard for a part of a setting descriptor in a cars rule file for the "Setup Workbench". Example: Bumpstop.\*.\*.\*. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#introducing-new-car-specifications) for an example.
  - Added a new article for the tipps and tricks system.
  - New car models for "Setup Workbench":
    - Assetto Corsa EVO (most of them by @\|FuZzYyY\|)
	  - Lamborghini Huracan ST EVO2
	  - BMW M2 CS Racing
	  - Mini John Cooper S
	  - Datsun 240Z
	  - Abarth 695 Biposto
      - Alpine A110 S
	  - Alpine A290 Beta
	  - Dallara EXP
	  - Hyundai i30 N Hatchback
	  
## 7.2.5.0

#### Date: 09/18/26

#### Fixes

  - Fixed a bug for the Driving Coach, that prevented to store the correct lap time, when auto-saving a reference lap.
  - Fixed a bug in the "Setup Workbench", that prevented to show up cars that have not been driven yet.
  - Fixed the Setup Engineer in "Setup Workbench" sometimes not showing driver names and lap times in the list of available telemetry data.
  - Fixed handling for over long car names in *Assetto Corsa EVO*. This relates to the cars:
    - BMW M3 E30 Sport Evo (Evolution III)
    - Lancia Delta HF integrale Evoluzione II
    - Toyota Sprinter Trueno 1600GT-Apex (AE89)
  - [Experts] Fixed a bug in the *RawHandler* used in car setup definition files and clarified the documentation.
  
#### Changes

  - Updated car database and also the the tyre information for *RaceRoom Racing Experience* by @inthebagbud UK.
  - Introduced extended car name handling for *Assetto Corsa EVO*, so the cars like "KTM X-Bow GT4", which is named without the hyphen internally by *Assetto Corsa EVO*, are named correctly.
  - Added a new field to the Setup Editor of "Setup Workbench", which allows you to restrict the number of setting increments when applying recommendations to a setup file.
  - [Internal] Migrated to AHK 2.1-alpha.31.
  - New and updated car models for "Setup Workbench":
    - Le Mans Ultimate
	  - BMW M4 LMGT3 (update with differential preload setting)
    - Assetto Corsa EVO
	  - BMW M3 E30 Sport Evo (Evolution III)
	  - Lotus Exige V6 Cup
	  - Mazda MX-5 ND Cup
	  - Audi R8 LMS GT4 Evo
	  - Porsche 718 Cayman GT4 Clubsport
	  - KTM X Bow GT4
    - Assetto Corsa EVO (by @\|FuZzYyY\|)
	  - Ford Escort RS Cosworth

## 7.2.4.0

#### Date: 09/11/26

#### Fixes

  - Implemented a workaround for a sporadic premature session end in *Le Mans Ultimate* that is caused by the game sometimes reporting to be in the main menu while the car is actually pitting at that moment.
  - Fixed several wrong setting units in the car setup definitions added for *Assetto Corsa EVO* in the last release.
  - Added tyre data information for several missing or wrongly spelled cars in *Assetto Corsa EVO*.
  
#### Changes

  - It is now possible to define several sets of units, for example "Metric", "Imperial" or whatever you like. Switching between unit sets if possible using [Startup Profiles](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#startup-profiles). This allows you to switch to those units which are used by the simulator you are running.
  - Implemented several optimizations in the strategy simulation when tyre sets are restricted and tyre wear is quite different between the available tyre compounds.
  - Updated track names database for *Automobilista 2* by @inthebagbud UK.
  - Updated track names database as well as car database for *RaceRoom Racing Experience* by @inthebagbud UK. All cars and tracks are now visible in the "Session Database", for example, if so chosen in the settings.
  - New and updated car models for "Setup Workbench":
    - Assetto Corsa EVO
	  - Ferrari SF25 (renamed, was formerly SF-25)
	  - Porsche 992 GT3 R Rennsport (renamed, was formerly 911)
	  - BMW M4 GT3 Evo (fixed rear spring rate settings)
	  - Porsche 911 Turbo 3.6 (964)
	  - Ferrari Daytona SP3
	  - Ferrari F40 LM
	  - Ferrari 288 GTO
	  - Audi R8 LMS GT3 Evo II
	  - Maserati GT2
	  - Mercedes-AMG GT2
	  - KTM X-Bow GT2
	  - Porsche 911 GT2 RS Clubsport EVO

## 7.2.3.0

#### Date: 09/04/26

#### Fixes

  - Fixed a critical bug introduced two releases ago, that caused the issue analyzer of the "Setup Workbench" to report superfluous heavy oversteer handling problems for *Assetto Corsa EVO* and *Assetto Corsa Competizione*.
  
#### Changes

  - Several important improvements for the "Setup Workbench":
    - All known tracks are now shown in "Setup Workbench", not only the ones which already had been driven.
	- All tracks are now available for the *All* cars selection, which allows you to use the telemetry system and also the Setup Engineer for a car that has no definition in the "Setup Workbench".
    - All ever driven cars will now show up in the "Setup Workbench" for moddable simulators, not only the cars, which have a setup file definition.
  - The "Setup Workbench" now supports reading, manipulation and writing of the setup files of *Assetto Corsa EVO*. For now, only a few cars are supported (see below). More cars will follow with future releases, but you can also [create your own car definitions](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#extending-and-cutomizing-setup-workbench) as described in the documentation for the "Setup Workbench".
    - The current implementation is to be considered in *Alpha* state. There are still cases where it is also possible that a generated setup file is not accepted by *Assetto Corsa EVO*. This will be fixed with the next release.
    - [Experts] The definition and behavior of *FloatHandler* in the [car definition files](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#introducing-new-car-specifications) of "Setup Workbench" has changed. This handler was never used so far and is now the main handler for all car definition files of *Assetto Corsa EVO*.
	- [Experts] The *ClicksHandler* and *RawHandler* both support a second variant which is also used for *Assetto Corsa EVO*. With this variant a list of values can be defined to be used in the setup file for each click.
	- [Experts] A new handler *ValuesHandler* has been added, which allows you to define a list of allowed values, which are used for both the internal, as well as the display values,
  - [Important] Huge performance improvements for all standings and track gap computations. This will allow even lower data update frequencies.
    - As a result, the default for the setting ["Data: Update Frequency"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#data-settings) has changed from 4 to 3 seconds now. If this causes problems on your computer, change the value in the "Session Database".
  - [Internal] Implemented a filter in the creation of the community database to suppress cars with the old naming scheme in *Le Mans Ultimate*. Tracks with UTF coding errors are suppressed as well.
  - Tyre information has been added for the new cars of *Assetto Corsa EVO 0.9*.
  - Thanks to @inthebagbud UK we have a fully updated list of cars and tyre data information for *RaceRoom Racing Experience*.
  - [Internal] Migrated to AHK 2.1-alpha.31.
  - New car models for "Setup Workbench":
    - Assetto Corsa EVO
	  - Ferrari SF-25
	  - BMW M4 GT3 Evo
	  - Ferrari 296 GT3
	  - Ford Mustang GT3
	  - Porsche 911 GT3 R Rennsport
	  - Porsche 911 GT3 Cup (992)

## 7.2.2.0

#### Date: 08/28/26

#### Fixes

  - Fixed a very complex bug, which prevented lap or wear based tyre change decision, if tyres could be changed individually for each wheel, but a single tyre compound must be used for all wheels. This is especially the case for *iRacing*.
  - Fixed a redraw problem on the *Data* tab in "Solo Center".
  - Fixed selection of pitstop repair requests using controller actions for *Le Mans Ultimate*.
  - Fixed several car names for *Le Mans Ultimate*, which are reported with incomplete names by the game and therefore had missing information like tyre data:
    - Chevrolet Corvette Z06 LMGT3.R (the car's name is reported without the trailing "R")
    - Aston Martin Vantage AMR LMGT3 (the car's name is reported without the trailing "3")
    - Lamborghini Huracan LMGT3 Evo2 (the car's name is reported without the trailing "2")
  
#### Changes

  - The Driving Coach provides a new coaching mode, which is most helpful during a race. He will now praise you for a good lap, but will also blame you and call you back to focus, if you lose your pace. Additionally, he can give you advice where on the track you are losing time and what to change.
    - [Documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#motivation-on-the-track) has been added for the Driving Coach.
	- A [new voice command](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#list-of-all-voice-commands) has been added to activate this mode.
	- The motivation mode can also be activated from the tray menu of the "Simulator Controller" process.
	- And of course, it is also available as controller action for your Stream Deck, Button Box or even your steering wheel.
	- Lastly, it is available as [selectable function](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#startup-profiles) for a Startup Profile.
  - A new speech synthesis method is supported. [Piper](https://github.com/OHF-Voice/piper1-gpl/tree/main), which is in widespread use for home automation, can now be used to generate speech using a web server in your local network (or even on localhost). See the [added documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#piper) for more information.
  - Sliders for Volume, Pitch and Speed will now be disabled in voice configuration, if the corresponding option is not supported by the chosen speech synthesis method.
  - The car meta data for the latest version of *RaceRoom Racing Experience* has been included.
  - A new article has been written for the *News* system.
  - Added car meta data for the Ferrari 206 LMGT3 EVO, which was *forgotten* to be included and therefore had no tyre information.
  - New car models for "Setup Workbench":
    - Le Mans Ultimate
	  - Ferrari 296 LMGT3 Evo (has been forgotten on release, sorry)
    - Automobilista 2 (by @inthebagbud UK)
	  - Formula V10 Gen2 (has been removed)
      - Formula V10 Gen2 (B)
      - Formula V10 Gen2 (M)
      - Formula V10 Gen3 (B)
      - Formula V10 Gen3 (M)
      - Formula V8 Gen1 (B)
      - Formula V8 Gen1 (M)
      - Formula V8 Gen2
      - Gillet Vertigo Streiff
      - Lister Storm GTM
      - Maserati GranSport Trofeo
      - Milano GT55
      - Panoz Esperante GTLM
      - Renault R25
      - Renault R26
      - Renault R28
      - Saleen S7-R GT1
      - Spyker C8 Spyder GT2-R
      - TVR Tuscan T400R GT2

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-722). A few fixes have been applied for cars in *Le Mans Ultimate* and your data may have been moved to an archive.

## 7.2.1.0

#### Date: 08/21/26

#### Fixes

  - Added missing translations for all languages.
  - Fixed several minor bugs in the telemetry handling especially in "Setup Workbench".
  - Fixed cerating the analysis by the new Setup Engineer in the "Setup Workbench" for telemetry not loaded from the session database.
  - Fixed the location handling of the diary folder location in "Setup Workbench".
  - Automatic scrolling of the telemetries list of the Setup Engineer that prevented selection of laps lower in the list does not happen anymore.
  - "Simulator Setup" no longer crashes when the startup video file cannot play with sound.
  
#### Changes

  - Several visual enhancements in "Simulator Setup" and "Simulator Configuration".
  - [Internal] Sounds that do not require an audio route will now also be played by SoX, if installed.
  - [Developer] The plugin registration method has been extended, so that it is now possible to *overwrite* plugins with own, custom implementations.

## 7.2.0.0

#### Date: 08/14/26

#### Fixes

  - Fixed missing meta information when loading lap telemetries from the session database into the Telemetry Viewer.
  - Fixed the coordinate system transformation for the Second Monitor connector. Telemetry files acquired from Second Monitor will now be compatible with all position related functions.
  - Once more we have a fix for the community database synchronization.
  - Fixed a bug in Second Monitor integration, when no suspension information is available.
  - Fixed missing lap time information, when Second Monitor is used as telemetry provider.
  - Fixed a bug in "Simulator Setup" that caused the language selection on the "General settings & voice control" page to reset to the UI language on each run of "Simulator Setup".
  
#### Changes

  - The "Setup Workbench" offers a new tool. Using a GPT provider and a high end LLM, an integrated *Setup Engineer* can analyze complete telemetry data and create a detailed analysis and recommendations for setup changes based on this. See the [new documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#setup-engineer) for more information and instructions.
  
    The idea of ​​the *Setup Engineer* had been on my mind for a long time, but it was only recently that LLMs became powerful enough to handle the vast amounts of data and mathematical calculations required for a robust analysis of telemetry data. The catch, however, is that you need one of the latest state-of-the-art models from providers like OpenAI, Anthropic, or Google — and those aren't exactly cheap. But the results are worth it, I promise.
  - A diary (log file) has been implemented for the "Setup Workbench". The diary folder can be [configured in the settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#settings) of the "Setup Workbench".
  - It is no longer possible to close the settings dialog of the "Session Database", if there is an invalid configuration for a Team Server connection.
  - The "Session Database" provides a new inspector which gives you detailed information about the tyre wear per lap for each wheel in specific weather conditions. Depending on your settings, the number of usable laps per tyre will be calculated automatically. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Database#tyres) for more information.
  - IBT files can now be opened directly from the telemetry select dialog.
  - Suspension information and the lap time is now included in telemetry data acquired by the Second Monitor provider.

## 7.1.5.0

#### Date: 08/07/26

#### Fixes

  - A critical bug has been fixed in the synchronization process of the community database.
  - The calculated suspension deflection has been fixed for telemtries recorded for *RaceRoom Racing Experience* and *iRacing*.
  
#### Changes

  - A new suspension dynamics inspector is available when telemetry data is inspected in the "Setup Workbench". This inspector allows you to optimize the settings for low- and high-speed damping. See the [new documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#analyzing-suspension-dynamics) for more information.
  - The Driving Coach will try to load a track map at the beginning of each lap until success. This helps when the Coach is used on a track, that has neven been driven before.
  - Many improvements for the telemetry system:
    - The lap time of a recorded lap will now be displayed in the list of telemetries in the "Session Database", if available.
	- The high resolution telemetry files implemented in the last release will now load much faster in the Telemetry Viewer.
	- The IBT file importer for *iRacing* will now import suspension deflection information, if available.
	- The Second Monitor importer and also the corresponding telemetry provider for the telemetry system will now import suspension deflection information, if available.
  - [Internal] Handling of modal windows has been optimized so that always the window, which was on top before the modal window had been opened, will be on top again.
  - [Internal] A caching has been implemented for loaded telemetry files to prevent to many disc requests.

## 7.1.4.0

#### Date: 07/31/26

#### Fixes

  - Fixed the optional acoustic feedback for handling problems in the issue analyzer of "Setup Workbench" for *Project Motor Racing* and *F1 25/26*.
  - Fixed a bug that prevented the usage of the handling thresholds applied in the issue analyzer of "Setup Workbench" when the Drivng Coach is asked about handling problems for the same car / track combination.
  - Fixed a bug introduced with the last release, which could prevent the transfer of issues detected by the telemetry-based issue analyzer to the working area of "Setup Workbench".
  - Fixed a bug in the configuration tools, which prevented LLM instructions to be saved, which had been reverted to original. The previous instructions kept being active.
  - Fixed a bug in "Simulator Setup", which caused the "Basic" configuration page to stay visible during initial configuration, independent of whatever other page has been selected.
  
#### Changes

  - Changed settings are no longer saved in the issue analyzer in "Setup Workbench" when the dialog is cancelled and the analysis run is not started.
  - The automatic detection of suspension bottom out events introduced with the last release has been finalized for all simulators, except *Project Motor Racing* (which does not supply nessecary data in the API).
  - The mathematical model, which is used to detect bottom out events, is now fully customizeable in the issue analyzer of "Setup Workbench". See the [added documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#suspension) for more information.
  - The recommendations for bottom out issues have been changed and optimized in "Setup Workbench".
    - The weighting of the spring stiffness has changed.
	- Bumpstop rates will be taken into account, if available.
	- Changes to heave suspension settings will be applied more aggressively.
  - The internal telemetry file format has been extended with information about suspension travel. The [importer for CSV files](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Database#importing-telemetry-data) support the new information.
  - The resolution of telemetry data have been increased 10-fold from roughly 200 ms per sample down to 20 ms (50 Hz). This allows very detailed analysis of *fast* channels like suspension movement. But this comes for a price, of course. The file size also increased 10-fold and the processing time, for example by the Driving Coach, increased by several seconds for each lap.
  - Telemetry is now only recorded for valid laps in some simulators. This may change again with a future release, but for the time being it was necessary.
  - The builtin Telemetry Viewer now offers five additional channels: Yaw rate and suspension deflection seperately for each wheel. Please note that *Automobilista 2* does not provide deflection, but remaining travel in the data. Therefore, this value is used with a reversed sign and will typically show negative values in the graphs. For all other simulators, deflection will show as positive values.
  - The [offline issue analysis](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#analyzing-handling-issues-based-on-saved-lep-telemetry-files), which uses telemetry files, can also detect suspension issues with all files generated with this release or later. However, because the sampling frequency for telemetry data is somewhat lower than that used by the live issue analyzer, some or even all bottom out events may be missed by the detection method.
  - The synchronization of the session database can now detect corrupt or invalid data objects and will skip them automatically.
  - New tracks of *Le Mans Ultimate* are included.

## 7.1.3.0

#### Date: 07/24/26

#### Fixes

  - Fixed a startup crash in "Strategy Workbench", when community tyre wear data is used.
  - Fixed a bug for the Driving Coach, who did not use the correct settings for the handing issue analyzer in some rare cases.
  
#### Changes

  - The real time [issue analyzer](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#real-time-issue-analyzer) in "Setup Workbench" can now detect suspension related issues like bottoming out.
    - Not yet supported for *Project Motor Racing* and *RaceRoom Racing Experience*.
	- Not yet fully tested and calibrated for all simulators.
	- The next release will include options to finetune the bottom out detection based on car and track.
  - The same suspension related issues will also be recognized by the Driving Coach, when *handling* information is enabled during conversation. You may have to include the new *suspension* instructions, though. See the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-713)
  - The filter in the telemetry based issue analyzer of "Setup Workbench" can now also decide between light, medium and heavy issues.
  - [Important] The default value for the setting ["Data: Update Frequency"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#data-settings) has been reduced from 10 to 4 seconds. Reducing the data update frequency will increase the responsiveness of the Assistants. The change reflects the fact, that most users of Simulator Controller are now on the latest generation of gaming PCs. But if you are not that lucky and encounter problems, for example stutter or stalled Assistants, increase the value again in the "Session Database".
  - [Developer] A few extensions to the internal Rule Engine:
    - Objects (and properties) in the global namespace of the host programming language can be referenced using a literal. Example:
	
			#RaceEngineer.Instance.LastPitstop
		
    - A similar, even more flexible functionality is available as predicates *extern*, which only accesses the object (useful for functional properties), and *extern=*, which also unifies the value with a supplied term. See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates) for more information.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-713) for a required update to the Driving Coach configuration.

## 7.1.2.0

#### Date: 07/17/26

#### Fixes

  - Fixed loading of custom cars in "Setup Workbench", that were installed locally in the user data folder, but are otherwise unknown in Simulator Controller.
  - Fixed some phrases in the Assistant grammars for Portuguese.
  - Fixed a bug which prevents the calling of an action without parameters in the *Conversation* booster when the Anthropic GPT service provider is used.
  
#### Changes

  - Meta data for the latest cars of *Assetto Corsa EVO* has been included.
  - [Experts] A new filter script allows you to post process the answers generated by LLMs and remove any unwanted text or other elements from the answer. See the [added documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#answer-filter) for more information.
  - [Experts] The local LLM Runtime, which can be installed from a downloadable preset in "Simulator Setup", has been completely rewritten.
    - It now supports tool/function calling, which is required to run actions in the *Conversation* booster or even to use it for the *Reasoning* booster. The LLM Runtime therefore now provides the same functionality as running a LLM in Ollama locally, but with a much better resource footprint and even some minor performance improvements. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#llm-runtime) for more information.
	
	  A good model for successful experiments with local model execution incl. tool calling (actions) might be Google Gemma 3 with 27B parameters in minimum Q4_K_M quantization (Q6_K or higher will be much better, of course, if your system can handle it). Can be found on [Hugging Face](https://huggingface.co/deltanym/gemma-3-27b-pt-Q4_K_M-GGUF), for example. Requires at least a machine with 64 GB Ram and 16 GB VRam. Even then the model needs to be run partially on CPU.
  
      Important: The old version of the LLM Runtime is no longer compatible with the other components of Simulator Controller. Therefore, if you are using the local runtime, please follow the instructions in the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-712).
    - Changed the process priority of the local LLM Runtime to *BelowNormal*, so that it can be run alongside the running simulator on the CPU without causing stutter in most cases.
    - New settings for fine-tuning LLM processing, especially by the LLM Runtime, have been added to the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#llm-settings).
    - Multiple instances of the LLM Runtime are now supported, although it is more a hypothetical case running multiple LLMs on the same machine at the same time.
	- Booster that are using the same model in the LLM Runtime will share the same backend process, thereby saving memory. However, this is only possible, when the LLM Runtimes have been configured for the same process.
    - Instances of LLM Runtime will be killed automatically when the owning process of Simulator Controller terminates.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-712), if you are using the local LLM Runtime.

## 7.1.1.0

#### Date: 07/10/26

#### Fixes

  - The driver names for *rFactor 2*, which had been broken since Release 7.0.2, had been fixed. Driver names had shown sometimes as "System.Byte[]", which now should not happen again.
  - Fixed several bugs, which could cause the Assistants to miss the session start in *F1 25/26*.
  
#### Changes

  - API integration for *F1 25* has been updated, so that the new tracks and driver names of the 2026 season DLC are recognized. The integration now supports the UDP protocol 2025 as well as the new 2026 protocol.
  - All fuel related input fields has been optimized in "Strategy Workbench", so that fractional units and the up/down control are handled more intuitively.
  - Suspension related issues (swaying, bottoming out) have been added to the "Setup Workbench". Currently only available when selecting the issue manually, but telemetry based anylysis will be added in one of the next releases.

## 7.1.0.0

#### Date: 07/03/26

#### Fixes

  - Fixed a critical problem with driver names for some simulators. This bug was introduced with the last release.
  - Fixed many translations for all languages.
  - Fixed an exception appearing in the logs of the community database synchronization process, which occured when no synchronization was actually required.
  
#### Changes

  - With the help of @Samat Gimadeev, full support for the Russian language has been added.
	- The UI has been fully translated, incl. all help texts for the setup and configuration tool "Simulator Setup".
	- Russian language can be used to communicate with the Assistants.
	- The command reference sheets are available for the Russian language. See the reference sheet for the [Race Engineer](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Race-Engineer-Commands-(RU)), for example.
	- Support for Yandex cloud services (speech synthesis and recognition as well as GPT services) already has been added in one of the last releases.
  - Lap time and sector times for invalid laps will now be grayed out in the lap data lists of "Solo Center" and "Team Center".
  - The setting "Data: Driver name pattern" introduced with the last release will now also support regular expressions with named subpatterns.
  - A customizeable pattern based filter has now been implemented for car names as well. In some simulators more than just the name of the car model is returned as the name of the car. In *rFactor 2*, for example, the car name can contains the race number, the car model, the team name and other information. Using this setting, you can supply a regular expression, which parses the given car name string into the optional parts *nr*, *model* and *class*, *category* and *team*. Please see the new [setting "Data: Car name pattern"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#data-settings) for more information.
  - Added a new setting "Whisper.Options" to the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#voice-settings). This setting let you pass additional arguments to Whisper. For example, if you want to run Whisper on a specific GPU, use "Whisper.Options=--cuda:2". If you are running a "Whisper Server", please take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-710), because the server needs an update.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-710), if you are using the "Whisper Server" to run Whisper on a second PC.

## 7.0.2.0

#### Date: 06/26/26

#### Fixes

  - Fixed a bug for the Strategist, who occasionally did not pick up a strategy for a race with less than 20 laps.
  - Fixed a bug in the "Generic" GPT service connector for fully OpenAI-compatible endpoints.
  
#### Changes

  - A customizeable pattern based filter has been implemented for driver names. Some leagues (for example LFM for *Assetto Corsa*) code additional information like the race number into the driver name in the entry list. Please see the new [setting "Data: Driver name pattern"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#data-settings) for more information.
  - The "Generic" GPT service connector now also supports Service URLs, that do not follow the OpenAI naming scheme.
  - [Internal] Added a bunch of debugging code to hunt down an occasional premature session end in LMU team races. Looks like the API is reporting weird state information in the moment of a driver swap. The debug code can be switched on using the "LogSimlator" setting in the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#development-settings).

## 7.0.1.0

#### Date: 06/19/26

#### Fixes

  - Fixed the handling of brake balance values in the laps data stored in the session database. Due to an internal error when running team races under control of the Team Server, wrong values could have end up in the database. An automatic correction has been implemented which will run automatically during update. Depending on the amount of data in your database, this can take a while.
  - Fixed several rare, but critical bugs for the Driving Coach, which caused the track sections to be mixed up, thereby generating wrong instructions for the next corner.
  
#### Changes

  - Lap time reporting by the Spotter is now suppressed for a few laps for cars that have been in the pit.
  - The Driving Coach now uses only valid laps for reference laps.
  - The Driving Coach can now automatically use telemetry data from the community database, if they have been recorded for faster laps than your own ones. This is *Off* by default. Please take a look at the [setting "Load reference lap from database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#driving-coach-settings) in the "Session Database".
  - Extended corner performance analytics by the Driving Coach, thus enabling current high end LLMs like GPT 5.5 to give a lot more detailed instructions while coaching on the track.

## 7.0.0.0

#### Date: 06/12/26

#### Fixes

  - Fixed a problem in the internal representation of the settings for minimum tyre tread depth and the minimum brakepad thickness in the "Session Database". See the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-700), if you have used these settings.
  - Fixed a bug for the Driving Coach, which prevented loading of the fastest reference lap from the session database in some cases.
  - Fixed calculation of remaining laps on fuel for cars without VE in *Le Mans Ultimate*.
  - Fixed calculation of fuel capacity for cars without VE in *Le Mans Ultimate*.
  - Fixed several car rules for *Automobilista 2* for "Setup Workbench".
  
#### Changes

  - The storage and synchronization process of the community database has changed. The new process will be used at the very first next synchronization.
  - [Important] Tyre wear data can now be shared in the community database. The consent dialog will be shown automatically the next time you use one of the applications of Simulator Controller. If you share your tyre wear data, you will be rewarded with tyre wear data of all other community members, of course.
    - A new setting "Data: Use tyre wear data from community" in the ["Session Database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#data-settings) lets you choose, whether you want to use the wear data of the community beside your own collected data for any tyre wear related decisions (for example see next item).
  - The Engineer can now decide based on tyre wear data or a specified number of usable laps, which will be the best tyre compound mixture when changing tyres for the next stint.
    - A new setting "Pitstop: Choose Compound Mixture" in the ["Session Database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#pitstop-settings) allows you to enable this decision for the Engineer (it is disabled by default).
    - [Important] The definition of the [setting "Pitstop: Minimum tyre tread depth"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#pitstop-settings) in the "Session Database" has changed. It can now be either a single percentage value (as before) or a descriptor for all available tyre compounds. See the [explanation of tyre compound life](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Tyre-Compounds#usable-life-of-a-tyre-compound) for more information.
	- The decision for a specific tyre compound mixture will either be taken based on the configured number of laps usable for a compound mixture (setting ["Pitstop: Tyre Compound Usage"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#pitstop-settings) in the "Session Database") or by the tyre wear (see above), if this information is available in the simulator API. You can choose between the different methods using the setting ["Pitstop: Change Tyres"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#pitstop-settings) in the "Session Database".
	- The max. tyre wear for all available tyre compounds will also be passed to the *Reasoning* booster for the synthetical "Pitstop Planning" event for pitstop planning by the LLM, if enabled.
	- More details can be found in the [extended documentation for the Race Engineer](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Engineer#how-it-works) and for [tyre compound handling](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Tyre-Compounds#usable-life-of-a-tyre-compound) in general.
  - In preparation for the upcoming support for the Russian language, Yandex can be used now for speech recognition. See the [added documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#yandex) for more information.
  - And support for using [GPT services from Yandex](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#yandex) has been added to the Driving Coach and the Assistant Boosters.
  - New car models for "Setup Workbench":
    - Le Mans Ultimate
	  - ADESS AD25 LMP3

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-700), if you are using the settings for minimum tyre tread depth and the minimum brakepad thickness.

## 6.9.9.0

#### Date: 06/05/26

#### Fixes

  - Fixed a critical bug in the community database synchronization process, which was broken since two releases.
  - Fixed a critical bug for *iRacing*, which prevented some of the pitstop settings (for example tyre pressure) to be changed correctly from a controller or by voice command.
  - Fixed a bug for *RaceRoom Racing Experience*, which caused the readout of the current selection of pitstop settings to fail sometimes.
  - Fixed some translations in the session settings for Chinese.
  - Fixed a bug, that caused the Spotter to inform about a potential problem of an opponent who actually pitted in the last lap.
  - Fixed the background color to be transparent for the icons in the new modal dialogs introduced with Release 6.9.4.
  
#### Changes

  - Pitstops of all cars are no longer registered during the first few laps for two reasons:
    1. Some sims report a car being in the pit during the initial grid formation, if that car has not entered the grid formation yet.
	2. A car which pits so early (for examople for repairs), will have no benefit later in the race at all. So the pitstop does not count for strategy decisions.
  - The Engineer will now avoid tyre configurations with a too high difference in tyre wear, when only some of the tyres have to be swapped at a pitstop.
	- Two new settings "Max. tyre wear difference (axle)" and "Max. tyre wear difference (front/rear)" have been integrated in the ["Session Database"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Session-Settings#pitstop-settings), which let you specify the maximum imbalance in tyre wear you are willing to accept (with a default of 30%).
    - See the [extended documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Engineer#how-it-works) for more information.
  - Added the new car "ADESS AD25 LMP3" for *Le Mans Ultimate*. Support for "Setup Workbench" will follow with the next release.
  - [Developer] The support for using composite variables in the different rule types has been extended. Here are some examples:

		[?Compose] => (Set: L = Object)
		{All: [?Compose], [?L]} => (Set: ?L.prop1 = Yes)
		{All: [?Compose], [?L]} => (Prove: setProp2(?L, No))
		{All: [?Compose], [?L]} => (Prove: Set(?L.prop3, Maybe))

		setProp2(?object, ?value) <= Set(?object.prop2, ?value)

## 6.9.8.0

#### Date: 05/29/26

#### Fixes

  - None this time...
  
#### Changes

  - Around 10 % performance improvement of the Rule Engine, which will reduce the CPU load of all Assistants a bit.
  - [Developer] More useful extensions to the Rule Engine.
    - General expressions can now be used in the production rule predicate for list containment. Example:
  
			{All: {Is: ?L1 = [1, 2]}, {Is: ?L2 = [3]},
				  {Prove: concat(?L1, ?L2, ?L)}, {None: [?L contains 4]}} => (Set: Success = true)
				  
			concat([], ?L, ?L)
			concat([?H | ?T], ?L, [?H | ?R]) <= concat(?T, ?L, ?R)
	- Fact names in *Set* and *Clear* actions of production rules can now also be represented by dotted variables.
    - The Rule Engine supports a new call method for external functions, which does not pass the special first argument to this function. Using this method which is available for [actions in production rules](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#actions) and also for [predicates in reduction rules](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates), any global function in the host programming language can be called.
	- External functions called by the Rule Engine can now return values of any type supported by the Rule Engine. See the [extended documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates) for more information.
	- External functions called by the Rule Engine can now actually be methods identified by a qualified name like *Singleton.Instance.myMethod*, as long as the name before the first dot identifies a valid object or class in the global name space.
	- [Important] The behavior of the *ProveAll* action has changed in a way, which can brake current production rules that use the *ProveAll* action. You can now use *ProveAll* to create powerful loops in the action part of a reduction rule. Please see the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#actions) for more information.
	- *Rules* and *Terms* can now be serialized to and from JSON on the implementation level of the Rule Engine.
	- The [documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#literals) on using dotted names for *Variables* and *Facts* has been extended and clarified.

## 6.9.7.0

#### Date: 05/22/26

#### Fixes

  - Fixed a rare race condition, which caused the FCY simulation by the Race Strategist to fail.
  
#### Changes

  - [Experts] Clarified the behavior of *Assistant.Property* and *Assistant.Call* in the [documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#managing-actions) for rules and scripts running in an Assistant process.
  - [Experts] Added new predicates *Assistant.Call=* and *Assistant.Property=* for the Rule Engine running in an Assistant process as well as the equally named functions for the *Lua* script engine. They allow to acquire the return value of the called method or property.
  - [Developer] Some very useful features have been added to the Rule Engine.
    - Added support for foreign functions called by the Rule Engine to return a value, which then is unified with the last argument to the function call. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates) for more information.
	- Added support for using foreign function aliases (with or without return values) in production rule conditions and actions. Example:
	
			{Is: :foreignCall=(Foo, ?Result)} => (Set: CallResult = ?Result)
    - General terms (compounds, lists and so on) are now supported in *Let* actions in production rules. Example:
	
			[?FuelSavingLaps > 0] => (Let: ?target = Laps(?FuelSavingLaps)), (Prove: calculateSaveAmount(?target))
			[?FuelSavingPct > 0]  => (Let: ?target = Pct(?FuelSavingPct)), (Prove: calculateSaveAmount(?target))
    - The [*Set* and *Clear* actions of production rules](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#actions) now accept pseudo object notation to compose fact names dynamically during runtime.
    - Added two new [builtin predicates "parse" and "print"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates) for reduction rules.
	- Added two new [builtin predicates "productions" and "reductions"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates), which generate a list of all rules for the corresponding category.
	- Added two new [builtin predicates "addRule" and "removeRule"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Rule-Engine#builtin-predicates) for the Rule Engine. Using these predicates, the Rule Engine is now capable of adding and removing rules during runtime, thereby supporting learning through feedback loops.
  - [Internal] Migrated to AHK 2.1-alpha.30.

## 6.9.6.0

#### Date: 05/15/26

#### Fixes

  - Fixed a bug in the new themed dialog boxes, which caused a crash when a message box overlays another message box.
  
#### Changes

  - Optimized and standardized the naming of the data folders of loaded sessions in "Solo Center" and "Team Center".
  - Standardized folder paths for stored telemetry data for Driving Coach, "Solo Center", "Team Center" and "Setup Workbench". Documentation updated accordingly.
  - The "Setup Workbench" can now analyze telemetry data from a session after it already ended, as long as the telemetry data is still available. The Issue Analyzer can then create handling issues based on the telemetry data. See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Setup-Workbench#analyzing-handling-issues-based-on-saved-lep-telemetry-files) for more information.
  - The automatic installation of Windows runtimes and language specific speech recognition libraries can now be rejected on the "Basic" configuration page in "Simulator Setup". Once rejected, they can still be installed later on using the extended configuration mode.
  - [Internal] The background processes for the Race Engineer, the Race Strategist and the Race Spotter got new icons. You can see them in the tray menu of Windows. The old colors have been preserved for a recognition effect.
  
## 6.9.5.0

#### Date: 05/08/26

#### Fixes

  - Fixed a bug for *Le Mans Ultimate* in mixed weather conditions, which caused the Spotter to announce the wrong weather at the sessions start when the last weather node of the session had a different weather than the second to last weather node.
  
#### Changes

  - Support for the new shared memory API of *Le Mans Ultimate* has been added.
    - No more short stutter at the start of a session, because the data which was acquired using several HTTP requests against the REST/JSON API of *Le Mans Ultimate* is now available in the shared memory.
	- More important, information about TC and ABS activations is now available in the telemetry data, thereby enabling the Driving Coach to give you more precise hints for cornering and ca handling.
	- Please note, that the information about brake wear has been removed for the time being, because this information is for the brake disc and not for the brake pads anyway.
	- A few data items are still acquired using the REST/JSON API, for example information about any suspension damage. It is possible to disable this API using a core setting [core setting](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#simulator-settings), if it becomes necessary due to performance issues.
    - For safety reasons, the old style API can be reactivated using a new [core setting](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#simulator-settings).
  - Many performance optimizations in the handling of the data API of *Le Mans Ultimate*.
  - The API for *Assetto Corsa EVO* has been updated to the latest game version.
  - [Developer] A new [core setting "LogSimulator"](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#development-settings) let you track down performance issues in the simulator API control flow.

## 6.9.4.0

#### Date: 05/01/26

#### Fixes

  - Fixed a bug in the handling issue analyzer (used by the Driving Coach and the "Setup Workbench"), which caused a crash, when custom sound files have been created by the user.
  - Fixed on-track and brake coaching for *Assetto Corsa* which had been broken since two releases.
  
#### Changes

  - The meta data for *RaceRoom Racing Experience* has been updated to the latest version.
  - The tyre decision of the Race Engineer has been optimized for the last pitstop in a multi-stint race.
  - [Important] A new version of the local LLM Runtime is available. If you are using the local runtime, please follow the instructions in the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-684).
  - [Internal] All modal dialogs (alert boxes, question dialogs, input boxes and so on) have been re-implemented for better theming support. There are hundreds of them. If you find a problem, let us know immediately.
  - [Internal] Migrated to AHK 2.1-alpha.28.

Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-694), if you are using the local LLM Runtime.

## 6.9.3.1

#### Date: 04/26/26

#### Fixes

  - Fixed a critical bug in the timing calculations of the telemetry analyzer, which caused startup problems of on-track coaching and brake coaching in many cases.

## 6.9.3.0

#### Date: 04/24/26

#### Fixes

  - Fixed calculation of remaining session time in timed sessions for *Assetto Corsa*.
  - Fixed a bug introduced with the last release which prevented uninstalling Simulator Controller, when the data folder was not located in the user *Documents* folder.
  - Fixed a bug which prevented in rare cases that coaching instrutions was passed to SimHub using the "Session State.json" file (by the "Integration" plugin).
  - Fixed a couple of smaller issues in the Portuguese grammar files for the Assistants.
  
#### Changes

  - Complete rework of the Portuguese voice command recognition patterns by @Jimmy Sant'ana. If you are using the Portuguese language to interact with the Assistants, make sure that you understand all the changes to the different commands.
  - Support for the new shared memory API of *Assetto Corsa EVO* version 0.6 has been added, thereby introducing full integration for this great game.
    - The *Assetto Corsa EVO* API is not yet complete - participant information is missing, no weather information is available, and so on.
    - Tyre compound information for all current cars has been added by @neophyte.
	- Configuration support is available in "Simulator Setup".
	- The current implementation is far from being complete, as is the current state of implementation of the API of *Assetto Corsa EVO*.

## 6.9.2.0

#### Date: 04/17/26

#### Fixes

  - Fixed the session end detection for *Le Mans Ultimate* when leaving the server or a session. This was broken with the latest update of *Le Mans Ultimate*.
  
#### Changes

  - The native interface of Anthropic (for the experts: the *Messages* API) is now supported as [GPT provider](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Driving-Coach#anthropic).
  - The installer of Simulator Controller now allows new users to specify the location of the local data folder, which is normally located in the user *Documents* folder. There will still be a small folder in the *Documents* folder, though, to point to the *real* data folder, if a different location is chosen.
  - [Experts] A new version of the *Lua* 5.5 runtime is included. Default is still version 5.4 for compatibility reasons.
  - [Developer] The class tree of "LLMConnector" is no longer *sealed*, i.e. it is now possible to create own connector classes in custom plugins.
  - [Internal] Migrated to AHK 2.1-alpha.24.
  
## 6.9.1.0

#### Date: 04/10/26

#### Fixes

  - Fixed a critical bug in the download process, when one of the download mirrors is unavailable.
  - Added several missing translations.
  - Fixed a bug in "Race Settings", which caused the tyre compound drop downs to be empty when this application is run for the very first time.
  - Fixed a so called race condition when a new car/track is recognized, which caused the car and or track drop down menus in "Solo Center" to be empty.
  
#### Changes

  - Changed session finish detection for races based on a fixed number of laps.
  - Support has been added to run Simulator Controller in a virtualized environment like [VirtualBox](https://www.virtualbox.org/).
  - Support has been added to connect to simulators running on a remote machine, which can also be consoles. See the [added documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Using-Simulator-Controller#connecting-to-remote-simulators) for more information.
    - A new [keyboard modifier](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Keyboard-Modifiers#simulator-startup) has been added to "Simulator Startup", which let's you start Simulator Controller for games running on a remote machine.
    - A new [keyboard modifier](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Keyboard-Modifiers#simulator-setup) has been added to "Simulator Setup", which let's you configure simulators not running on the PC, where Simulator Controller is installed.
  - Full documentation and an installation video have been added for the [*F1 25* integration](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Plugins-&-Modes#plugin-f125), especially the [important notes on operation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Plugins-&-Modes#special-notes-for-f1-25).
    - As the *F1 25* integration is now considered stable and is officially supported, I want to thank @Awesome-XV for the great base implementation of the "F125" plugin.
	- With the special requirement to run Simulator Controller remotely to the *F1 25* game, problems may still lurk around the corner. Therefore, please report any issues you encounter.
  - The car meta data for *Automobilista 2* has been updated by @inthebagbud UK.
  - New car models for "Setup Workbench":
    - Automobilista 2 (by @inthebagbud UK; no setup editor support)
	  - Formula V12 (removed, replacement see below)
	  - Formula Edge Model1
	  - Formula Edge Model2
	  - Formula Edge Model3
	  - Formula Ultimate Hybrid Gen1

## 6.9.0.0

#### Date: 04/03/26

#### Fixes

  - A bug has been fixed in the *Reasoning* booster configuration used in "Simulator Configuration", that could cause the booster to be partially active, after it had been disabled by the user in the configuration.
  - Fixed a bug in the handling of the voice drop down in "Simulator Setup". This bug caused the menu to jump back to "Random", if only one voice was available for the selected speech synthesizer method.
  - Fixed some internal problems related to extracting ZIP archives, which could lead to failure of downloading the community database. Side effect: Big performance improvements in some areas. See also the changes section below.
  - Fixed a bug in tyre wear calculation after a pitstop where not all tyres had been changed.
  - Fixed a bug that prevented the "News, tips and tricks" menu to open after the window theme had been changed in the settings in "Simulator Startup".
  - Fixed a bug in "Solo Center" which prevented the list of used tyre sets to be updated when saved sessions are being loaded from a file.
  
#### Changes

  - Initial support for EA F1 25 has been added with this release. Please note, that it is currently required to run Simulator Controller on a separate PC, because the EA AntiCheat software "Javelin" flags Simulator Controller as cheating software. Beside that, the current state of implementation is to be considered *Alpha*, does not include any documentation yet and requires a manual configuration. In case, you want to try the F1 support in its current stage of development, contact me on our Discord.
  - "Simulator Setup" now supports different configuration modes to hide more complex and seldomly used stuff from new users. See the [updated documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#running-the-setup-tool) for more information.
  - A new [keyboard modifier](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Keyboard-Modifiers) has been introduced that allows you to change the new configuration mode to *Extended* in "Simulator Setup", when switching between pages.
  - Rearranged the documentation for all [keyboard modifiers](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Keyboard-Modifiers) for better structure and readability.
  - Update track names for *Le Mans Ultimate*.
  - [Expert] Handling of ZIP archives can now now be configured to either use the *PowerShell* or the Windows builtin *tar* command. *Tar*, which is now the default method, is much faster and reliable, but cannot handle directories which contain symbolic links. If you have moved your user *Documents* folder to a different drive, you need to change the *Expander* method in the [core settings](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Core-Settings#archive-settings).
  - New car models for "Setup Workbench":
    - Le Mans Ultimate
	  - Genesis GMR001
	  - Duqueine D09 P3
      - Ginetta G61-LT-P325 Evo (fixed engine mixture and some unit labels)
	  - Ligier JS P325 (fixed engine mixture and some unit labels)
		  
Please also take a look at the [Update Notes](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Update-Notes#release-690) for instructions how configure the new handling of ZIP archives.

***

[Release Notes Archive](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Release-Notes-Archive)