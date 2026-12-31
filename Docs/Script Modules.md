This documentation provides reference information for all modules which are available to include in *Lua* scripts. These modules can be used to interface with the simulator and provide information about the current session. The modules can be loaded into any script which is used to implement an action for an [Assistant Booster](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants) as described [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#managing-actions). They also can be called as a response to a button press, of course.
   
> ###### Important
>
> *Lua* is a case-sensitive language. Therefore all identifiers and names documented in this chapter must be used exactly as shown below. Even string arguments are handled case-sensitive by most of the functions in *Lua*, so be precise.

Use the "require" function to load a given module, which then defines some global objects (called *topics* in the remainder of this this chapter) which provide the specific properties and functions. which in turn keeps the namespace clean. Example:

	require("session")

Additionally, the execution environment includes the special function *extern* which can be used to reference any global function or object in the host process.

	local msg_box = extern("MsgBox")
   
> ###### Good to know
>
> *extern* also accepts dot notation to traverse object hierarchies. Example (for a validation script in the "Strategy Workbench"):
>
>     extern("StrategyWorkbench.Instance.runSimulation")()
>
> This will ask the Engineer to plan a pitstop for tyre change only.

After the module references below, several examples are provided which demonstrate some of the provided functionality.

## Module *runtime*

This module provides global state for scripts that are running in the same process. This state is persistent as long as the current process is alive. Additionally, a simple form of interprocess communication is available.

### Topics

Two topics are defined which are described below.

#### persistent

The topic *persistent* provides a persistent memory. The content of the memory is preserved between invocations of the script, as long as the host process, for example an Assistant, does not terminate.

| Function | Arguments                      | Description |
|----------|--------------------------------|-------------|
| get      | name, [Optional] default       | Returns the global value for the given *name*. If no value is defined, either the value *default* (if provided) or *nil* is returned. |
| set      | name, value                    | Sets the global value for the given *name*. *value* may be of type string, number or simple arrays, that consists of values of these types. Please note, that *name* is case-sensitive. |

#### process

The topic *process* defines the following function:

| Function | Arguments                      | Description |
|----------|--------------------------------|-------------|
| call     | process, function, ...         | Invokes the global *function* in the process named by *process* with some arguments. A variable number of arguments is supported and dotted notation can be used in the *function* name for object access paths. Example: "SimulatorController.Instance.setMode". |

## Module *simulator*

This module defines two functions, which allows you to read data from the simulation and also send some data to the simulator or activate commands for the simulator, if supported.

### Topics

Only one topic is defined, which is named "simulator". It defines the following functions:

| Function | Arguments                      | Description |
|----------|--------------------------------|-------------|
| read     | simulator, [Optional] topics, [Optional] car, [Optional] track | Returns the data provided by the *simulator* for the given *car* and *track* combination for the specified *topics* (see below) incl. all post processing for tyre compound names, track names, etc. If *car* and *track* are not provided, the result will be the same, but processing will be slower, because two passes are required. The data is returned as string coded in "INI" format as [described in the Assistants documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Engineer#telemetry-integration).<br><br>The argument for *topics*, if supplied, must be a string containing a comma separated list of "All", "Session", "Standings" or "Pitstop" where "All" (which is also the default) stands for all of them. For performance aspects, only request the data you really need, because especially requesting the pitstop settings can take some time in several simulators.<br><br>Example: Simulator.Read("rFactor 2", "Session, Standings") |
| call     | simulator, [Optional] command  | Sends the given command to the simulator and returns the result (if any). See the examples below to see some of the available commands. |

## Module *session*

The "session" module for the integrated script engine defines three global objects (named topic in the following documentation), which can be used to access important information about the current session.

> ###### Important
>
> This module is only available for scripts running in an Assistant process, either called by the Rule Engine or as an action in a *Conversation* or *Reasoning* booster.

### Topics

In the following sections you will find an overview for all objects. Please note that not every property may be available for all simulators or that individual properties will have individual value ranges for a specific simulator.

#### session

The *session* topic gives you access to the overall state of the current session. *session* provides the following properties:

| Property      | Description |
|---------------|-------------|
| active        | Is *true*, a simulation is running and a session is currently active. Only if this is *true*, all other properties described below will have a meaningful value. Accessing them may even raise an error, if accessed, if *active == false*. |
| simulator     | The name of the currently active simulator. |
| car           | The name of the car in use in the currently active session. |
| track         | The name of the track in use in the currently active session. |
| Type          | The type of the currently active session. This will be one of "Practice", "Qualifying", "Race", "Time Trial" and "Other". |
| format        | The value of this property is either "Time" or "Laps". |
| remaining_laps | The number of laps in the current session. In "Time"-based session this value is based on the average lap time. |
| remaining_time | The remaining time of the current session. In "Laps"-based session this value is based on the average lap time. |
| data          | This property gives you access to the internal data represenation of the current session state (as returned by *Simulator.Read* (without pitstop setup information). It is a string in "INI" format as [described in the Assistants documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Engineer#telemetry-integration). Using this property is almost identical to calling the *Read* function of the "Simulator" module, but since this information is processed asynchronously, it may be a few seconds *old*. |
| knowledge     | This property returns a JSON object, which is also passed to a LLM of a *Conversation* booster. An example for the structure and contents of this object can be found [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#conversation-booster). |

#### stint

The *stint* topic provides a couple of properties which rerpesents real-time data of the currently running stint:

| Property      | Description |
|---------------|-------------|
| driver        | The name of the driver of the current stint. |
| lap           | The current lap. |
| sector        | The number of the current sector, if available by the simulator. |
| laps          | The number of laps that have already been run in the current stint. |
| remaining_laps | The number of laps remaining for the current stint. This is either restricted by the available fuel or by the remaing time available for the stint or even the driver. |
| remaining_time | The remaining time for the current stint. This is either restricted by the available fuel or by the remaing time available for the stint or even the driver. |
| last_time      | The lap time in seconds of the last lap in the stint. |
| best_time      | The lap time in seconds of the best lap in the stint. |
| conditions    | This property returns an object with the following properties:<br><br>1.*weather* = "Dry", "Drizzle", "LightRain", "MiddleRain", "HeavyRain" or "Thunderstorm"<br>2. *air_temperature* = air temperature in Celsius<br>3. *track_temperature* = track temperature in Celsius<br>4.*weather_10_min* = weather forecast in 10 minutes<br>5.*weather_30_min* = weather forecast in 30 minutes<br>6.*grip* = "Dusty", "Old", "Slow", "Greasy", "Damp", "Wet", "Flooded", "Green", "Fast" or "Optimum" |
| Car          | Returns a structured object which represents the current state of the car. It has the following properties:<br><br>1.*tyres* = an object with 4 properties (*frontLeft* up to *rearRight*) each of which has the properties *compound*, *pressure*, *temperature* and *wear*<br>2. brakes = an object with 4 properties (*frontLeft* up to *rearRight*) each of which has the properties *temperature* and *wear*<br>3. *fuelConsumption* = the average fuel consumption in liters for the last laps<br>4.*remainingFuel* = the currently remaining fuel in liters<br>5.*damage* = an object with the properties *bodywork*, *suspension* and *engine* each of which holding a number representing the current damage respectively<br><br>Please note, that this property is only available in scripts which are defined for the Race Engineer. |

#### standings

This topic gives you access to the current standings including information about all opponents. This information is only available in scripts which have been defined for either the Race Strategist, the Race Spotter or the Driving Coach.

| Property         | Description |
|------------------|-------------|
| overall_position | The current overall position in the grid. |
| class_position   | The current position in the standings for the class of the car. |
| position         | Synonymous for *overall_position*. |
| standings        | Returns the full table of standings, sorted by the overall position. It contains objects for each car with the following properties::<br><br>1.*overall_position* = the current overall position<br>2.*class_position* = the current position with regards to the class-specific standings<br>3.*car* = the car in this position<br>4.*nr* = the race number of the car in this position<br>5.*driver* = the name of the driver in this position<br>6.*laps* = the number of laps the car in this position already has driven<br>7.*time* = the last lap time of the car in this position |

## Module *assistants*

The "assistants" module can be used in scripts which have been started from the controller action function [*execute*](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions#trigger-actions) or started as action in the currently active [track automation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Spotter#track-automation) or as startup command from a Startup Profile.

> ###### Important
>
> When running scripts in an Assistant process, similar functions are already predefined and this module cannot be used. See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants#managing-actions) for more information.

### Topics

Two topics are defined, which allow an interaction with a running Assistant.

#### assistant

The topic "assistant" allows a general interaction with an Assistant by simulating voice command or triggering events and actions in the *Reasoning* booster.

| Function      | Arguments                                  | Description |
|---------------|--------------------------------------------|-------------|
| speak         | assistant, phrase, [Optional] force       | Outputs the given *phrase* using the voice of the specified Race Assistant. *phrase* can be the label of a predefined phrase from the grammar definition of the Assistant. If *phrase* is not one of the predefined phrases it will be spoken as is. The *phrase* will not be spoken, if the Assistant is muted, unless you supply *true* for the optional parameter *force*. |
| ask           | assistant, question, [Optional] command    | This function will send the given *question* to the specified *assistant* as if it has been given by voice. If the optional argument *command* is supplied and *true*, full command processing is carried out, otherwise the *question* is passed directly to the *Conversation* booster. This function will have no effect, if the Assistant is not configured for listening. |
| command       | assistant, grammar, [Optional] command     | This function will trigger the command with the name *grammar* for the specified *assistant* as if it has been given by voice. This function will have no effect, if the Assistant is not configured for listening.<br><br>If the definition for the *grammar* requires variable parts in the command text, for example a number of liters for refueling, a full command text, that matches the defined grammar, must be supplied with *command*. Otherwise, it is optional. Example (for Race Engineer):<br><br>command("Race Engineer", "PitstopAdjustPressureUp", "Can we increase front left by 0.4?")<br><br>The names of the different command grammars can be found by looking into grammar files of the corresponding Assistant, which can be found in the *Resources\Grammars* folder which is located in the installation folder of Simulator Controller. |
| raise         | assistant, event, [Optional] arguments...  | Raises *event* in the *Reasoning* booster of the given *assistant*. Any number of arguments can be supplied as defined for the given *event*. See the documentation on [Customizing Assistants](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants) for more information. |
| trigger       | assistant, action, [Optional] arguments... | Triggers *action* in the *Reasoning* booster of the given *assistant*. Any number of arguments can be supplied as defined for the given *action*. See the documentation on [Customizing Assistants](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Customizing-Assistants) for more information. |

#### rules

The topic "rules" allow you to interact with the knowledge base of a given Race Assistant:

| Function      | Arguments                                  | Description |
|---------------|--------------------------------------------|-------------|
| set_value     | assistant, fact, value  | Changes the *value* for the given *fact* in the knowledge base of the specified *assistant*. |
| produce / execute | assistant  | Triggers an execution of the Rule Engine of the specified *assistant*. *produce* and *execute* are synonymous. |

## Module *actions*

The "actions" module is useful in scripts which have been started from the controller action function [*execute*](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions#trigger-actions) or started as action in the currently active [track automation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Spotter#track-automation), for example.

### Topics

Only one topic is defined, which contains all [controller action functions](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions).

#### actions

The topic "actions" contains all public functions which typically are used as actions for controller functions like a button on a Stream Deck. The functions accept all arguments as described in the [reference documentation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions). Example: *actions.trigger("!w")*

> ###### Good to know
>
> All action functions exsit either with the original camel-case name (like *actions.selectTrackAutomation*). Additionally, they are available under a name according to the *Lua* coding conventions in snake_case (like *actions.select_track_automation*).

## Examples

Following you will find several examples which demonstrate the use of some of the modules described above.

### Controlling the fuel ratio in *Le Mans Ultimate*

This example demonstrates a conversation action which let you control the fuel ratio using a voice command like "Can you set the fuel ratio to 94 percent."

![](https://github.com/SeriousOldMan/Simulator-Controller/blob/main/Docs/Images/Session%20Module%20Example%201.jpg)

This example demonstrates many techniques to interface to a simulator. *Le Mans Ultimate* provide an HTTP-based API for which you can get the documentation uing a Swagger page while the simulator is running. With regards to the "Session" module, only the property *Session.Simulator* is used to make sure, that *Le Mans Ultimate* is actually running, before calling the HTTP API. Here is the full code:

	-- Action:      set_fuel_ratio
	-- Activation:  "Can you set the fuel ratio to 94 percent."
	-- Description: Call this, if the driver wants to assign a new value to the fuel ratio.
	-- Parameters:  1: Name: newRatio
	--                 Type: Number
	--                 Required: Yes
	--                 Description: Represents the new value for fuel ratio. Must be a fractional value between 0 and 1. 

	require("session")

	if session.simulator == "Le Mans Ultimate" then
		local json = require("lunajson")
		local http_get = extern("httpGet")
		local http_post = extern("httpPost")

		function lookup(data, name)
			for ignore, candidate in ipairs(data) do
				if candidate.name == name then
					do return candidate end
				end
			end
					
			return false
		end

		function round(value, places)
			local mult = 10 ^ (places or 0)

			return math.floor(value * mult + 0.5) / mult
		end

		local pitstop = json.decode(http_get("http://localhost:6397/rest/garage/PitMenu/receivePitMenu"))
		local ratio = lookup(pitstop, "FUEL RATIO:")

		if ratio then
			local value = round(%newRatio%, 2)
		 
			for index, candidate in ipairs(ratio.settings) do
				candidate = tonumber(candidate.text)

				if index == 1 and value < candidate then
					ratio.currentSetting = 0
					
					break
				elseif value == candidate or index == (#ratio.settings - 1) then
					ratio.currentSetting = (index - 1)
				
					break
				end
			end

			http_post("http://localhost:6397/rest/garage/PitMenu/loadPitMenu", json.encode(pitstop))
		else
			assistant.speak("This is not possible right now!")
		end
	else
		assistant.speak("Are you kidding?")
	end

### Choosing service for selected tyres / axles

This example demonstrates simulator specific coding of pitstop service requests. It represents an action which can be used to fulfill a driver command to the Engineer like "Do not change the tyres at the front axle." As you can see by the script, support is available for *Le Mans Ultimate*, *rFactor 2* and *iRacing*. A similar action for controlling the change of the rear tyres can be defined accordingly.

	-- Action:      no_front_tyre_change
	-- Activation:  "Do not change the tyres at the front axle."
	-- Description: Call this, if the driver do not want to change the front tyres at the next pitstop.
	-- Parameters:  -

	require("session")
	require("simulator")

	if session.simulator == "Le Mans Ultimate" then
		local json = require("lunajson")
		local pitstop = json.decode(extern("httpGet")("http://localhost:6397/rest/garage/PitMenu/receivePitMenu"))

		function lookup(data, name)
			for ignore, candidate in ipairs(data) do
				if candidate.name == name then
					do return candidate end
				end
			end
					
			return false
		end

		local tire = lookup(pitstop, "FL TIRE:")

		if tire then
			tire.currentSetting = 0

			lookup(pitstop, "FR TIRE:").currentSetting = 0

			extern("httpPost")("http://localhost:6397/rest/garage/PitMenu/loadPitMenu", json.encode(pitstop))
		else
			assistant.speak("Cannot do this right now!")
		end
	elseif session.simulator == "rFactor 2" then
		simulator.call("rFactor 2", "Pitstop=Set=Tyre Compound Front:None")
	elseif session.simulator == "iRacing" then
		simulator.call("iRacing", "Pitstop=Set=Tyre Change Front Left:false")
		simulator.call("iRacing", "Pitstop=Set=Tyre Change Front Right:false")
	else
		assistant.speak("Are you kidding?")
	end
	
***

### Activating fixed presets for TC, ABS, Brake Balance and so on in *Le Mans Ultimate*

And here comes an example how to use a *Lua* script as an action for a button on your steering wheel. This example shows how to use the data supplied by the game API and sending commands to the game. Define the action in "Simulator Configuration" or "Simulator Setup":

![](https://github.com/SeriousOldMan/Simulator-Controller/blob/main/Docs/Images/Simulator%20Module%20Example%201.jpg)

	-- Activation:  For example using a Custom conroller action:
	--              1Joy9 -> execute('C:\Users\juwig\Documents\Simulator Controller\Scripts\BBPresets.script')
	-- Description: 1. When called without argument, it cycles thrugh the predefined presets.
	--              2. When called with a preset number as argument, this preset gets activated.
	
	require("simulator")
	require("runtime")
	require("actions")

	local HOTKEY_BB_UP     = ","
	local HOTKEY_BB_DOWN   = "."

	local BB_SETTING_THRESHOLD	= 0.25
	local PRESETS 				= { 49.0, 50.0, 51.0 }

	local PRESET

	if #Arguments > 0 then
		PRESET = arguments[1]
	else
		PRESET = persistent.get("Brake Balance", 1) + 1

		if PRESET > #PRESETS then
			PRESET = 1
		end
	end

	PRESET = math.min(#PRESETS, math.max(0, PRESET))

	local function current_brake_balance()
		local ok, ini = pcall(simulator.read, "Le Mans Ultimate", "Session")
	  
		if not ok or type(ini) ~= "string" then
			return nil
		end

		local w = string.match(ini, "BB%s*=%s*[%d%p]+")
		
		if not w then
			return nil
		end
		
		w = string.gsub(w, "BB", "")
		w = string.gsub(w, "=", "")
		w = string.match(w, "[%d%p]+")
		
		return tonumber(w)
	end

	repeat
		local current_bb = current_brake_balance()

		if not current_bb then
			return nil
		end

		if math.abs(current_bb - PRESETS[PRESET]) > BB_SETTING_THRESHOLD then
			if (PRESETS[PRESET] - current_bb) > 0 then
				actions.trigger(HOTKEY_BB_UP)
			else
				actions.trigger(HOTKEY_BB_DOWN)
			end
		else
			break
		end
	until nil

	persistent.set("Brake Balance", PRESET)