Hotkeys represent a single or a combination of several triggers on an input device. Most common are keys on a keyboard, a button on your mouse or a button on your steering wheel or on a connected Button Box. Hotkeys can be used in both directions.

1. A press of a combination of keys on a keyboard, for example, can trigger a function in a software. This is used by Simulator Controller, of course, when [configuring Button Boxes and Stream Decks or other controller](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-controller), or for the typical *Push-To-Talk* button on the steering wheel.

2. On the other hand, it is also possible to send virtual key strokes to an application to emulate user input, thereby triggering functions in that application. This is used by Simulator Controller, for example for the [track automation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Spotter#track-automation).

Following you will find a summary of the concepts and usage of hotkeys and a list of the most commonly used key names. However, full documentation for the concept of hotkeys and how to use them can be found [here](https://www.autohotkey.com/docs/v2/Hotkeys.htm) and [here](https://www.autohotkey.com/docs/v2/KeyList.htm) is a list of all the key names used for special keys on the keyboard as well as for buttons on controller devices.

### Hotkeys and modifiers

The following table shows the most common hotkeys and related modifiers, you can use to connect functions of Simulator Controller to your hardware controllers.

Modifiers can be used together with any hotkey. For example, the string <^<!F1 defines a hotkey for the function key one (F1) on the keyboard, which must be pressed together with the left (<) Control (^) and left (<) Alt (!) key to be triggered. Beside hotkeys for the keyboard or mouse events, AutoHotkey provide a definition for hotkeys for external controllers. For example, 2Joy7 defines the seventh button on the second controller connected to the PC.

| Symbol | Description |
| ------ | ------ |
| ^ | A modifier that represents the CTRL key. |
| ! | A modifier that represents the ALT key. |
| + | A modifier that represents the SHIFT key. |
| # | A modifier that represents the WIN key. Not a good idea to consume them, but they can still be used in the "trigger" controller action function. |
| < | A modifier for all keys that restrict it to be on the left side of the keyboard. |
| > | A modifier for all keys that restrict it to be on the right side of the keyboard. |
| A - Z | A normal alphabetical key on the keyboard. |
| F1 - Fn | A function key on the keyboard, if avilable. |
| Numpad0 - Numpad9 | A numpad key on the keyboard, if avilable. These will only be send, if NumLock is activated on the keyboard. |
| LMouse, RMouse | The left and the right mouse button. |
| {X}Joy{Y}| The y-th button on the x-th connected joystick or general hardware controller. Example: "2Joy7". You can use the [Trigger Detector Tool](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#trigger-detector-tool) to find out, which button codes your connected controller actually use. Please note, that only the first 16 USB controller devices are identified using the format "{X}Joy{Y}". See next hotkey... |
| {X}HID{Y}| All connected USB devices with controller numbers above 16 must be identified by these type of hotkeys. The [Trigger Detector Tool](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#trigger-detector-tool) works here as well. See [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#controllers-beyond-the-first-16-devices) for more information. Please note, that you can also use this hotkey type for controllers with numbers lower than 17, but this is not recommended due to performance reasons. |

> ###### Important
>
> The hotkey definition syntax shown in the table above is valid when defining hotkeys to connect functions of Simulator Controller to a external hardware controller (see [here](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Installation-&-Configuration#tab-controller)). It can also be used to send keyboard commands to an application like the active simulator, but when symbolic key names like *Enter*, *F5*, and so on are used, the syntax is a bit different as shown below.

### Symbolic hotkeys

When sending keystrokes to an application, like in [track automation](https://github.com/SeriousOldMan/Simulator-Controller/wiki/AI-Race-Spotter#track-automation) or when using the [trigger action function](https://github.com/SeriousOldMan/Simulator-Controller/wiki/Action-Functions#trigger-actions), each character in the hotkey string is interpreted as is, as a character. Therefore, *F5* would be send as "F", followed by "5". On the other hand, the modifiers above have a special meaning and cannot be send as a character. Therefore, special escape syntax must be used, when sending hotkey strings to another application.

| Key Name      | Resulting Keystroke |
|---------------|---------------------|
| {F1} - {F24}  | Function keys. For example: {F12} is the F12 key |
| {!}           | !  |
| {#}           | #  |
| {+}           | +  |
| {^}           | ^  |
| {{}           | {  |
| {}}           | }  |
| {Enter}       | ENTER key on the main keyboard  |
| {Escape} or {Esc} | ESCAPE  |
| {Space}       | SPACE (this is only needed for spaces that appear either at the beginning or the end of the string to be sent -- ones in the middle can be literal spaces)  |
| {Tab}         | TAB  |
| {Backspace} or {BS} | Backspace  |
| {Delete} or {Del} | Delete  |
| {Insert} or {Ins} | Insert  |
| {Up}          | Up-arrow key on main keyboard  |
| {Down}        | Down-arrow down key on main keyboard  |
| {Left}        | Left-arrow key on main keyboard  |
| {Right}       | Right-arrow key on main keyboard  |
| {Home} | Home key on main keyboard  |
| {End} | End key on main keyboard  |
| {PgUp} | Page-up key on main keyboard  |
| {PgDn} | Page-down key on main keyboard  |
|  |  |
| {CapsLock}    | CapsLock  |
| {ScrollLock}  | ScrollLock  |
| {NumLock}     | NumLock  |
|  |  |
| {Control} or {Ctrl} | CONTROL (technical info: sends the neutral virtual key but the left scan code)  |
| {LControl} or {LCtrl} | Left CONTROL key |
| {RControl} or {RCtrl} | Right CONTROL key |
|  |  |
| {Alt}         | ALT (technical info: sends the neutral virtual key but the left scan code)  |
| {LAlt}        | Left ALT key |
| {RAlt}        | Right ALT key (or AltGr, depending on keyboard layout) |
|  |  |
| {Shift}       | SHIFT (technical info: sends the neutral virtual key but the left scan code)  |
| {LShift}      | Left SHIFT key |
| {RShift}      | Right SHIFT key |
|  |  |
| {LWin}        | Left Windows key |
| {RWin}        | Right Windows key |