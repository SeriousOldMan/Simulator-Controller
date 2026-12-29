;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;   Modular Simulator Controller System - Speech Synthesizer              ;;;
;;;                                                                         ;;;
;;;   Part of this code is based on work of evilC and Learning one.         ;;;
;;;   See www.autohotkey.com/forum/topic57773.html and                      ;;;
;;;   https://www.autohotkey.com/boards/viewtopic.php?t=71363 and also      ;;;
;;;   http://msdn.microsoft.com/en-us/library/ms717077(v=vs.85).aspx        ;;;
;;;   for more information about the technical details.                     ;;;
;;;                                                                         ;;;
;;;   Author:     Oliver Juwig (TheBigO), Samat Gimadeev                    ;;;
;;;   License:    (2027) Creative Commons - BY-NC-SA                        ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;-------------------------------------------------------------------------;;;
;;;                         Global Include Section                          ;;;
;;;-------------------------------------------------------------------------;;;

#Include "..\Framework.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                         Local Include Section                           ;;;
;;;-------------------------------------------------------------------------;;;

#Include "HTTP.ahk"
#Include "JSON.ahk"
#Include "Task.ahk"
#Include "CLR.ahk"
#Include "Translator.ahk"


;;;-------------------------------------------------------------------------;;;
;;;                        Private Constant Section                         ;;;
;;;-------------------------------------------------------------------------;;;

global kAzureVoices := Map("de", [["de-AT", "de-AT-IngridNeural"], ["de-AT", "de-AT-JonasNeural"]
								, ["de-DE", "de-DE-KatjaNeural"], ["de-DE", "de-DE-ConradNeural"]
								, ["de-CH", "de-CH-LeniNeural"], ["de-CH", "de-CH-JanNeural"]]
						 , "en", [["en-AU", "en-AU-NatashaNeural"], ["en-AU", "en-AU-WilliamNeural"]
								, ["en-CA", "en-CA-ClaraNeural"], ["en-CA", "en-CA-LiamNeural"]
								, ["en-HK", "en-HK-YanNeural Neu"], ["en-HK", "en-HK-SamNeural Neu"]
								, ["en-IN", "en-IN-NeerjaNeural"], ["en-IN", "en-IN-PrabhatNeural"]
								, ["en-GB", "en-GB-LibbyNeural"], ["en-GB", "en-GB-MiaNeural"], ["en-GB", "en-GB-RyanNeural"]
								, ["en-US", "en-US-AriaNeural"], ["en-US", "en-US-JennyNeural"], ["en-US", "en-US-GuyNeural"]])


;;;-------------------------------------------------------------------------;;;
;;;                          Public Class Section                           ;;;
;;;-------------------------------------------------------------------------;;;

class SpeechSynthesizer {
	iSynthesizer := "Windows"

	iServerURL := ""
	iAPIKey := ""
	iInstructions := ""

	iSpeechSynthesizer := false
	iVoices := []

	iLanguage := ""
	iTranslator := false
	iLocale := ""
	iVoice := ""

	iRate := 0
	iPitch := 0
	iVolume := 100

	iCache := CaseInsensitiveMap()
	iCacheDirectory := false

	static sElevenLabsSampleFrequency := false
	static sOpenAISampleFrequency := false
	static sYandexSampleFrequency := false

	static sInitializePostProcessing := true

	static sOverdriveGain := 20
	static sOverdriveColor := 20
	static sFilterHighpass := 800
	static sFilterLowpass := 2200
	static sNoiseVolume := Round(0.3 * 66 / 100, 2)
	static sClickVolume := Round(0.6 * 80 / 100, 2)

	iSoundPlayer := false
	iSoundPlayerLevel := 1.0
	iPlaysCacheFile := false

	iSpeechStatusCallback := false

	iGoogleMode := "HTTP"

	iYandexMode := "V1"

	class WAVHeader {
		riff		: UInt32
		fLength		: Int32
		wave    	: UInt32
		fmt			: UInt32
		fSize		: Int32
		fTag		: Int16
		nChans		: Int16
		sRate		: Int32
		bytesPerSec	: Int32
		bytesPerSmp	: Int16
		bitsPerSmp	: Int16
		data		: UInt32
		dLength		: Int32

		__New(rate := 16000, bits := 16, channels := 1) {
			this.initialize(rate, bits, channels)
		}

		initialize(rate := 16000, bits := 16, channels := 1) {
			encodeDWORD(string) {
				local result := 0

				loop StrLen(string) {
					result <<= 8

					result += Ord(SubStr(string, A_Index, 1))
				}

				return result
			}

			this.riff := encodeDWORD("FFIR")
			this.wave := encodeDWORD("EVAW")
			this.fmt := encodeDWORD(" tmf")

			this.fSize := 16
			this.fTag := 1

			this.nChans := channels
			this.sRate := rate
			this.bytesPerSec := (rate * (bits / 8) * channels)
			this.bytesPerSmp := ((bits / 8) * channels)
			this.bitsPerSmp	:= bits

			this.data := encodeDWORD("atad")
		}

		setLength(length) {
			this.dLength := length

			this.fLength := (ObjGetDataSize(this) + length - 8)
		}
	}

	class YandexProvider {
		static Tone(text) {
			text := StrLower(text)

			if RegExMatch(text, "i)(чёрт|черт|блин|позор|дисквалифик|катастроф|провал|безобраз|твою мать)")
				return "Angry"

			if RegExMatch(text, "i)(флаг убран|зеленый флаг|зелёный флаг|не критичн|не проблема|все в порядке|всё в порядке|никак не влия)")
				return "Warm"

			if RegExMatch(text, "i)(внимание|авари|флаг|осторожн|сбрось|пропусти|опасн|соберись|держись|тормози|быстрей|быстро|жми|конча|медленн(?:ая|ой|ую|ые|ых|ый)|поврежден|беда|теряет давление|удар)")
				return "Urgent"

			if RegExMatch(text, "i)(молодец|отличн|красава|умница|зверь|поздравля|гордиться|так держать|продолжай|(?<![а-яё])мощно(?![а-яё]))")
				return "Warm"

			return "Neutral"
		}

		static Preset(tone) {
			if (tone = "Angry")
				return Map("Role", "evil", "Speed", 1.10, "Pitch", 30)
			else if (tone = "Urgent")
				return Map("Role", "strict", "Speed", 1.15, "Pitch", 20)
			else if (tone = "Warm")
				return Map("Role", "good", "Speed", 1.05, "Pitch", 15)
			else
				return Map("Role", "", "Speed", 1.0, "Pitch", 0)
		}

		static Synthesize(text, voice, apiKey, serverURL, sampleRate := 16000, speed := 1.0, pitch := 0, role := "") {
			local body := SpeechSynthesizer.YandexProvider.Body(text, voice, role, speed, pitch, sampleRate)
			local response, frame

			try {
				response := SpeechSynthesizer.YandexProvider.POST(body, apiKey, serverURL)
			}
			catch Any {
				body := SpeechSynthesizer.YandexProvider.Body(text, voice, "", speed, pitch, sampleRate)

				response := SpeechSynthesizer.YandexProvider.POST(body, apiKey, serverURL)
			}

			return SpeechSynthesizer.YandexProvider.Decode(response)
		}

		static Body(text, voice, role, speed, pitch, sampleRate) {
			local body := Map("text", SpeechSynthesizer.YandexProvider.Escape(text)
							, "outputAudioSpec", Map("rawAudio", Map("audioEncoding", "LINEAR16_PCM"
																	,"sampleRateHertz", sampleRate)))
			local hints := [Map("voice", SpeechSynthesizer.YandexProvider.Escape(voice))]

			if (role != "")
				hints.Push(Map("role", SpeechSynthesizer.YandexProvider.Escape(role)))

			hints.Push(Map("speed", Round(Min(3, Max(0.1, speed)), 2)))

			if (pitch != 0)
				hints.Push(Map("pitchShift", Round(Min(1000, Max(-1000, pitch)))))

			body["hints"] := hints

			return body
		}

		static POST(request, apiKey, serverURL) {
			local result := WinHttpRequest().POST(serverURL, JSON.print(request)
												, Map("Authorization", "Api-Key " . apiKey
													, "Content-Type", "application/json")
												, {Encoding: "UTF-8"})

			if ((result.Status < 200) || (result.Status >= 300))
				throw ("Yandex SpeechKit v3 returned HTTP " . result.Status . " in SpeechSynthesizer.YandexProvider.POST...")

			return result.Text
		}

		static Decode(response) {
			local pcm := Buffer(0)
			local position := 1
			local chunk, match, decoded, combined


			while RegExMatch(response, '"data"\s*:\s*"([^"]*)"', &match, position) {
				decoded := SpeechSynthesizer.YandexProvider.Base64Decode(match[1])

				combined := Buffer(pcm.Size + decoded.Size)

				if (pcm.Size > 0)
					DllCall("RtlMoveMemory", "Ptr", combined.Ptr, "Ptr", pcm.Ptr, "UPtr", pcm.Size)

				DllCall("RtlMoveMemory", "Ptr", combined.Ptr + pcm.Size, "Ptr", decoded.Ptr, "UPtr", decoded.Size)

				pcm := combined
				position := match.Pos + match.Len
			}

			return pcm
		}

		static WriteWAV(fileName, pcm, sampleRate) {
			local file := FileOpen(fileName, "w")
			local dataSize := pcm.Size


			file.Write("RIFF")
			file.WriteUInt(36 + dataSize)
			file.Write("WAVEfmt ")
			file.WriteUInt(16)
			file.WriteUShort(1)
			file.WriteUShort(1)
			file.WriteUInt(sampleRate)
			file.WriteUInt(sampleRate * 2)
			file.WriteUShort(2)
			file.WriteUShort(16)
			file.Write("data")
			file.WriteUInt(dataSize)

			if (dataSize > 0)
				file.RawWrite(pcm, dataSize)

			file.Close()
		}

		static Base64Decode(text) {
			local length := 0
			local size, bytes

			static CRYPT_STRING_BASE64 := 0x1

			if !DllCall("crypt32\CryptStringToBinary", "Str", text, "UInt", 0, "UInt", CRYPT_STRING_BASE64
													 , "Ptr", 0, "UIntP", &length, "Ptr", 0, "Ptr", 0)
				throw "Decoding failed in SpeechSynthesizer.YandexProvider.Base64Decode..."

			size := length
			bytes := Buffer(size)
			length := size

			if !DllCall("crypt32\CryptStringToBinary", "Str", text, "UInt", 0, "UInt", CRYPT_STRING_BASE64
													 , "Ptr", bytes, "UIntP", &length, "Ptr", 0, "Ptr", 0)
				throw "Decoding failed in SpeechSynthesizer.YandexProvider.Base64Decode..."

			return bytes
		}

		static Escape(text) {
			text := StrReplace(text, "\", "\\")
			text := StrReplace(text, '"', '\"')
			text := StrReplace(text, "`n", "\n")
			text := StrReplace(text, "`r", "\r")
			text := StrReplace(text, "`t", "\t")

			return text
		}
	}

	Synthesizer {
		Get {
			return this.iSynthesizer
		}
	}

	Routing {
		Get {
			return "Standard"
		}
	}

	Voices[language := false] {
		Get {
			local voices, voice, lcid, ignore, candidate, name

			if (!language || (this.Synthesizer = "ElevenLabs") || (this.Synthesizer = "OpenAI")
						  || (this.Synthesizer = "Yandex"))
				return this.iVoices
			else if (this.Synthesizer = "Piper") {
				if language
					return choose(this.iVoices, (v) => (InStr(v, language . "_") == 1))
				else
					return this.iVoices
			}
			else {
				voices := []

				if this.iSpeechSynthesizer
					if (this.Synthesizer = "Windows") {
						loop this.iSpeechSynthesizer.GetVoices.Count {
							voice := this.iSpeechSynthesizer.GetVoices.Item(A_Index - 1)
							lcid := voice.GetAttribute("Language")

							if (getLanguageFromLCID(lcid) = language)
								voices.Push(voice.GetAttribute("Name"))
						}
					}
					else if inList(["dotNet", "Azure", "Google"], this.Synthesizer) {
						for ignore, candidate in this.iVoices {
							name := string2Values("(", candidate)

							if (InStr(name[2], language) == 1)
								voices.Push(candidate)
						}
					}

				return voices
			}
		}
	}

	Language {
		Get {
			return this.iLanguage
		}
	}

	Translator {
		Get {
			return this.iTranslator
		}
	}

	Awaitable {
		Get {
			return (kSox != false)
		}
	}

	Stoppable {
		Get {
			return true
		}
	}

	Locale {
		Get {
			return this.iLocale
		}
	}

	Voice {
		Get {
			return this.iVoice
		}
	}

	Speaking {
		Get {
			return this.isSpeaking()
		}
	}

	AudioSettings {
		Get {
			return getAudioSettings(this.Routing)
		}
	}

	SpeechStatusCallback {
		Get {
			return this.iSpeechStatusCallback
		}

		Set {
			return (this.iSpeechStatusCallback := value)
		}
	}

	__New(synthesizer, voice := false, language := false) {
		local dllName, dllFile, voices, languageCode, voiceInfos, ignore, voiceInfo, dirName, configuration
		local settings, endpoint

		dirName := ("PhraseCache." . StrSplit(A_ScriptName, ".")[1] . "." . kVersion)

		createDirectory(kTempDirectory . dirName)

		this.iCacheDirectory := (kTempDirectory . dirName . "\")

		this.clearCache()

		OnExit(ObjBindMethod(this, "clearCache"))

		if (synthesizer = "Windows") {
			this.iSynthesizer := "Windows"

			try {
				this.iSpeechSynthesizer := ComObject("SAPI.SpVoice")

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
			}
		}
		else if (synthesizer = "dotNET") {
			this.iSynthesizer := "dotNET"

			dllName := "Microsoft.Speech.Synthesizer.dll"
			dllFile := (kBinariesDirectory . "Microsoft\" . dllName)

			try {
				if (!FileExist(dllFile)) {
					logMessage(kLogCritical, translate("Speech.Synthesizer.dll not found in ") . kBinariesDirectory)

					throw "Unable to find Speech.Synthesizer.dll in " . kBinariesDirectory . "..."
				}

				this.iSpeechSynthesizer := CLR_LoadLibrary(dllFile).CreateInstance("Speech.MicrosoftSpeechSynthesizer")

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)

				voices := []
			}
		}
		else if (InStr(synthesizer, "Azure|") == 1) {
			this.iSynthesizer := "Azure"

			dllName := "Microsoft.Speech.Synthesizer.dll"
			dllFile := (kBinariesDirectory . "Microsoft\" . dllName)

			try {
				if (!FileExist(dllFile)) {
					logMessage(kLogCritical, translate("Speech.Synthesizer.dll not found in ") . kBinariesDirectory)

					throw "Unable to find Speech.Synthesizer.dll in " . kBinariesDirectory . "..."
				}

				this.iSpeechSynthesizer := CLR_LoadLibrary(dllFile).CreateInstance("Speech.MicrosoftSpeechSynthesizer")

				synthesizer := string2Values("|", synthesizer, 3)

				endpoint := Trim(synthesizer[2])

				if ((endpoint != "") && !InStr(endpoint, "sts/v1.0/issuetoken"))
					endpoint .= ((SubStr(endpoint, StrLen(endpoint), 1) = "/") ? "sts/v1.0/issuetoken"
																			   : "/sts/v1.0/issuetoken")

				this.iAPIKey := synthesizer[3]

				if !this.iSpeechSynthesizer.Connect(endpoint, synthesizer[3]) {
					logMessage(kLogCritical, translate("Could not communicate with speech synthesizer library (") . dllName . translate(")"))
					logMessage(kLogCritical, translate("Try running the Powershell command `"Get-ChildItem -Path '.' -Recurse | Unblock-File`" in the Binaries folder"))

					throw "Could not communicate with speech synthesizer library (" . dllName . ")..."
				}

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)

				voices := ""
			}
		}
		else if (InStr(synthesizer, "Google|") == 1) {
			this.iSynthesizer := "Google"

			dllName := "Google.Speech.Synthesizer.dll"
			dllFile := (kBinariesDirectory . "Google\" . dllName)

			try {
				if (!FileExist(dllFile)) {
					logMessage(kLogCritical, translate("Speech.Synthesizer.dll not found in ") . kBinariesDirectory)

					throw "Unable to find Speech.Synthesizer.dll in " . kBinariesDirectory . "..."
				}

				this.iSpeechSynthesizer := CLR_LoadLibrary(dllFile)
				this.iSpeechSynthesizer := this.iSpeechSynthesizer.CreateInstance("Speech.GoogleSpeechSynthesizer")

				synthesizer := string2Values("|", synthesizer, 2)

				if (this.iGoogleMode = "RPC")
					EnvSet("GOOGLE_APPLICATION_CREDENTIALS", synthesizer[2])
				else
					this.iAPIKey := synthesizer[2]

				if !this.iSpeechSynthesizer.Connect(this.iGoogleMode, synthesizer[2]) {
					logMessage(kLogCritical, translate("Could not communicate with speech synthesizer library (") . dllName . translate(")"))
					logMessage(kLogCritical, translate("Try running the Powershell command `"Get-ChildItem -Path '.' -Recurse | Unblock-File`" in the Binaries folder"))

					throw "Could not communicate with speech synthesizer library (" . dllName . ")..."
				}

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
			}
		}
		else if ((InStr(synthesizer, "ElevenLabs|") == 1) || (InStr(synthesizer, "OpenAI|") == 1)
														  || (InStr(synthesizer, "Yandex|") == 1)) {
			this.iSynthesizer := ((InStr(synthesizer, "OpenAI|") == 1) ? "OpenAI"
																	   : ((InStr(synthesizer, "ElevenLabs|") == 1) ? "ElevenLabs"
																												   : "Yandex"))

			try {
				if (this.Synthesizer = "OpenAI") {
					this.iServerURL := Trim(string2Values("|", synthesizer, 4)[2])
					this.iAPIKey := string2Values("|", synthesizer, 4)[3]

					try
						this.iInstructions := StrReplace(string2Values("|", synthesizer, 4)[4], "\n", A_Space)

					if (this.iServerURL != "")
						while (SubStr(this.iServerURL, StrLen(this.iServerURL), 1) = "/")
							this.iServerURL := SubStr(this.iServerURL, 1, StrLen(this.iServerURL) - 1)
				}
				else if (this.Synthesizer = "Yandex") {
					this.iServerURL := Trim(string2Values("|", synthesizer, 3)[2])
					this.iAPIKey := string2Values("|", synthesizer, 3)[3]

					if (this.iServerURL != "")
						while (SubStr(this.iServerURL, StrLen(this.iServerURL), 1) = "/")
							this.iServerURL := SubStr(this.iServerURL, 1, StrLen(this.iServerURL) - 1)

					if InStr(this.iServerURL, "tts/v3/utteranceSynthesis")
						this.iYandexMode := "V3"
				}
				else
					this.iAPIKey := string2Values("|", synthesizer, 2)[2]

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
			}
		}
		else if (InStr(synthesizer, "Piper|") == 1) {
			this.iSynthesizer := "Piper"

			try {
				this.iServerURL := Trim(string2Values("|", synthesizer, 3)[2])

				if (this.iServerURL != "")
					while (SubStr(this.iServerURL, StrLen(this.iServerURL), 1) = "/")
						this.iServerURL := SubStr(this.iServerURL, 1, StrLen(this.iServerURL) - 1)

				this.iVoices := this.getVoices()

				this.setVoice(language, this.computeVoice(voice, language))
			}
			catch Any as exception {
				logError(exception, true)

				logMessage(kLogCritical, translate("Error while initializing speech synthesizer module - please install the speech synthesizer software"))

				if !kSilentMode
					showMessage(translate("Error while initializing speech synthesizer module - please install the speech synthesizer software") . translate("...")
										, translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
			}
		}
		else
			throw "Unsupported speech synthesizer service detected in SpeechSynthesizer.__New..."

		if !SpeechSynthesizer.sElevenLabsSampleFrequency {
			settings := readMultiMap(getFileName("Core Settings.ini", kUserConfigDirectory, kConfigDirectory))

			SpeechSynthesizer.sElevenLabsSampleFrequency := getMultiMapValue(settings, "Voice", "ElevenLabs.Sample Frequency"
																		   , getMultiMapValue(settings, "Voice", "Sample Frequency", 16000))
			SpeechSynthesizer.sOpenAISampleFrequency := getMultiMapValue(settings, "Voice", "OpenAI.Sample Frequency"
																	   , getMultiMapValue(settings, "Voice", "Sample Frequency", 24000))
			SpeechSynthesizer.sYandexSampleFrequency := getMultiMapValue(settings, "Voice", "Yandex.Sample Frequency", 16000)
		}

		this.setVolume(100)
		this.setRate(0)
		this.setPitch(0)
	}

	static initializePostProcessing(configuration := kSimulatorConfiguration) {
		SpeechSynthesizer.sOverdriveGain := getMultiMapValue(configuration, "Voice Control", "Speaker.Overdrive", 20)
		SpeechSynthesizer.sOverdriveColor := getMultiMapValue(configuration, "Voice Control", "Speaker.Color", 20)
		SpeechSynthesizer.sFilterHighpass := getMultiMapValue(configuration, "Voice Control", "Speaker.HighPass", 800)
		SpeechSynthesizer.sFilterLowpass := getMultiMapValue(configuration, "Voice Control", "Speaker.LowPass", 1800)

		try {
			SpeechSynthesizer.sNoiseVolume := Round(0.3 * getMultiMapValue(configuration, "Voice Control", "Speaker.NoiseVolume", 66) / 100, 2)
		}
		catch Any as exception {
			logError(exception, true)

			SpeechSynthesizer.sNoiseVolume := Round(0.3 * 66 / 100, 2)
		}

		try {
			SpeechSynthesizer.sClickVolume := Round(0.6 * getMultiMapValue(configuration, "Voice Control", "Speaker.ClickVolume", 80) / 100, 2)
		}
		catch Any as exception {
			logError(exception, true)

			SpeechSynthesizer.sClickVolume := Round(0.6 * 80 / 100, 2)
		}

		if !isInteger(SpeechSynthesizer.sOverDriveGain)
			SpeechSynthesizer.sOverDriveGain := 20

		if !isInteger(SpeechSynthesizer.sOverDriveColor)
			SpeechSynthesizer.sOverDriveColor := 20

		if !isInteger(SpeechSynthesizer.sFilterHighpass)
			SpeechSynthesizer.sFilterHighpass := 800

		if !isInteger(SpeechSynthesizer.sFilterLowpass)
			SpeechSynthesizer.sFilterLowpass := 1800
	}

	setTranslator(translator) {
		this.iTranslator := translator
	}

	getVoices() {
		local result, voices, languageCode, voiceInfos, ignore, voiceInfo, element, ignore, voice

		try {
			if (this.Synthesizer = "Windows") {
				result := []

				loop this.iSpeechSynthesizer.GetVoices.Count
					result.Push(this.iSpeechSynthesizer.GetVoices.Item(A_Index - 1).GetAttribute("Name"))

				return result
			}
			else if (this.Synthesizer = "dotNET")
				return string2Values("|", this.iSpeechSynthesizer.GetVoices())
			else if (this.Synthesizer = "Azure") {
				if (Trim(this.iAPIKey) != "") {
					voices := this.iSpeechSynthesizer.GetVoices()

					if (voices = "") {
						result := []

						for languageCode, voiceInfos in kAzureVoices
							for ignore, voiceInfo in voiceInfos
								result.Push(voiceInfo[2] . " (" . voiceInfo[1] . ")")

						return result
					}
					else
						return string2Values("|", voices)
				}
				else
					return []
			}
			else if ((this.Synthesizer = "OpenAI") || (this.Synthesizer = "Yandex"))
				return []
			else if (this.Synthesizer = "ElevenLabs") {
				voices := []

				if (Trim(this.iAPIKey) != "") {
					result := WinHttpRequest().GET("https://api.elevenlabs.io/v2/voices?voice_type=default", ""
												 , Map("xi-api-key", this.iAPIKey), {Encoding: "UTF-8"})

					if ((result.Status >= 200) && (result.Status < 300))
						for ignore, voiceInfo in result.JSON["voices"]
							voices.Push(voiceInfo["name"] . " (" . voiceInfo["voice_id"] . ")")

					result := WinHttpRequest().GET("https://api.elevenlabs.io/v2/voices?voice_type=personal", ""
												 , Map("xi-api-key", this.iAPIKey), {Encoding: "UTF-8"})

					if ((result.Status >= 200) && (result.Status < 300))
						for ignore, voiceInfo in result.JSON["voices"]
							voices.Push(voiceInfo["name"] . " (" . voiceInfo["voice_id"] . ")")

					result := WinHttpRequest().GET("https://api.elevenlabs.io/v2/voices?voice_type=workspace", ""
												 , Map("xi-api-key", this.iAPIKey), {Encoding: "UTF-8"})

					if ((result.Status >= 200) && (result.Status < 300))
						for ignore, voiceInfo in result.JSON["voices"]
							voices.Push(voiceInfo["name"] . " (" . voiceInfo["voice_id"] . ")")
				}

				return voices
			}
			else if (this.Synthesizer = "Piper") {
				result := WinHttpRequest().GET(this.iServerURL . "/voices", "", Map(), {Encoding: "UTF-8"})

				if ((result.Status >= 200) && (result.Status < 300)) {
					voices := []

					result := result.JSON

					if result.Has("voices") {
						for ignore, voice in result["voices"]
							voices.Push(voice)
					}
					else
						for voice, ignore in result
							voices.Push(voice)

					return voices
				}
				else
					return []
			}
			else if (this.iGoogleMode = "HTTP") {
				if (Trim(this.iAPIKey) != "") {
					result := WinHttpRequest().GET("https://texttospeech.googleapis.com/v1/voices?key=" . this.iAPIKey, "", Map(), {Encoding: "UTF-8"})

					if ((result.Status >= 200) && (result.Status < 300)) {
						voices := []

						for ignore, voiceInfo in result.JSON["voices"]
							voices.Push(voiceInfo["name"] . " - " . voiceInfo["ssmlGender"] . " (" . voiceInfo["languageCodes"][1] . ")")

						return voices
					}
					else
						return []
				}
				else
					return []
			}
			else
				return string2Values("|", this.iSpeechSynthesizer.GetVoices())
		}
		catch Any as exception {
			logError(exception)

			return []
		}
	}

	setPlayerLevel(level) {
		global kNirCmd

		local pid := this.iSoundPlayer

		this.iSoundPlayerLevel := level

		if (pid && kNirCmd) {
			if ProcessExist(pid) {
				try {
					Run("`"" . kNirCmd . "`" setappvolume /" . pid . A_Space . level)
				}
				catch Any as exception {
					logError(exception, true)

					kNirCmd := false

					if !kSilentMode
						showMessage(substituteVariables(translate("Cannot start NirCmd (%kNirCmd%) - please check the configuration..."))
								  , translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
				}
			}
		}
	}

	mute() {
		this.setPlayerLevel(0.4)
	}

	unmute() {
		this.setPlayerLevel(1.0)
	}

	updateSpeechStatus(pid) {
		local callback

		if ProcessExist(pid) {
			Task.CurrentTask.Sleep := 50

			return Task.CurrentTask
		}
		else {
			this.iSoundPlayer := false
			this.iPlaysCacheFile := false

			callback := this.SpeechStatusCallback

			callback.Call("Stop")

			return false
		}
	}

	playSound(soundFile, wait := true) {
		global kNirCmd

		local callback, pid, level

		callback := this.SpeechStatusCallback

		if kSox { ; && (this.Synthesizer != "OpenAI")) {
			pid := playSound(wait ? "SoundPlayerSync" : "SoundPlayerAsync", soundFile, this.AudioSettings)

			if callback
				callback.Call("Start")

			Sleep(500)

			this.iSoundPlayer := pid

			if kNirCmd
				try {
					level := this.iSoundPlayerLevel

					Run("`"" . kNirCmd . "`" setappvolume /" . pid . A_Space . level)
				}
				catch Any as exception {
					logError(exception, true)

					kNirCmd := false

					if !kSilentMode
						showMessage(substituteVariables(translate("Cannot start NirCmd (%kNirCmd%) - please check the configuration..."))
													  , translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)
				}

			if wait {
				loop {
					if ProcessExist(pid)
						Sleep(50)
					else
						break
				}

				this.iSoundPlayer := false

				if callback
					callback.Call("Stop")
			}
			else if callback
				Task.startTask(ObjBindMethod(this, "updateSpeechStatus", pid), 500, kHighPriority)
		}
		else {
			if wait {
				if callback
					callback.Call("Start")

				playSound("SystemPlayer", soundFile, false, "Wait")

				if callback
					callback.Call("Stop")
			}
			else {
				if callback
					callback.Call("Play")

				playSound("SystemPlayer", soundFile)
			}
		}
	}

	clearCache(*) {
		local directory := this.iCacheDirectory

		if directory
			deleteFile(directory . "Unnamed*.*")

		return false
	}

	cacheFileName(cacheKey, fileName := false) {
		if this.iCache.Has(cacheKey)
			return this.iCache[cacheKey]
		else {
			fileName := (this.iCacheDirectory . (fileName ? fileName : cacheKey) . ".wav")

			this.iCache[cacheKey] := fileName

			return fileName
		}
	}

	speak(text, wait := true, cache := false, options := false) {
		global kSox

		local cacheFileName, tempName, temp1Name, temp2Name, callback, volume, translator, noSpeak
		local overdriveGain, overdriveColor, filterHighpass, filterLowpass, noiseVolume, clickVolume

		static sOverdriveGain, sOverdriveColor, sFilterHighpass, sFilterLowpass, sNoiseVolume, sClickVolume

		static counter := 1

		if SpeechSynthesizer.sInitializePostProcessing {
			SpeechSynthesizer.sInitializePostProcessing := false

			SpeechSynthesizer.initializePostProcessing()
		}

		if (options && !isInstance(options, Map))
			options := toMap(options)

		noSpeak := (options && options.Has("File") && options["File"])

		if (Trim(Text) = "")
			return

		if (cache && (cache == true))
			cache := text

		if cache {
			if (cache == true)
				cacheFileName := this.cacheFileName(text, "Unnamed_" . counter++)
			else
				cacheFileName := this.cacheFileName(cache)

			if FileExist(cacheFileName) {
				if noSpeak
					return cacheFileName

				this.wait()

				if (wait || !this.Awaitable)
					this.playSound(cacheFileName, true)
				else {
					this.playSound(cacheFileName, false)

					this.iPlaysCacheFile := true
				}

				return
			}
		}
		else
			cacheFileName := false

		translator := this.Translator

		if translator
			text := translator.translate(text)
		else
			text := this.correctGrammar(text)

		if kSoX {
			temp1Name := temporaryFileName("temp1", "wav")

			if cacheFileName
				temp2Name := cacheFileName
			else
				temp2Name := temporaryFileName("temp2", "wav")

			this.speakToFile(temp1Name, text)

			if !FileExist(temp1Name) {
				callback := this.SpeechStatusCallback

				if (this.Synthesizer = "Windows") {
					if callback
						callback.Call(wait ? "Start" : "Play")

					this.iSpeechSynthesizer.Speak(text, (wait ? 0x0 : 0x1))

					if (callback && wait)
						callback.Call("Stop")
				}

				return
			}

			if (!options || !options.Has("Distort") || options["Distort"]) {
				overdriveGain := SpeechSynthesizer.sOverDriveGain
				overdriveColor := SpeechSynthesizer.sOverdriveColor
				filterHighpass := SpeechSynthesizer.sFilterHighpass
				filterLowpass := SpeechSynthesizer.sFilterLowpass
			}
			else {
				overdriveGain := 0
				overdriveColor := 0
				filterHighpass := 50
				filterLowpass := 10800
			}

			if (!options || !options.Has("Noise") || options["Noise"])
				noiseVolume := SpeechSynthesizer.sNoiseVolume
			else
				noiseVolume := 0

			if (!options || !options.Has("Click") || options["Click"])
				clickVolume := SpeechSynthesizer.sClickVolume
			else
				clickVolume := 0

			try {
				try {
					RunWait("`"" . kSoX . "`" `"" . temp1Name . "`" `"" . temp2Name . "`" rate 16k channels 1 overdrive " . overdriveGain . A_Space . overdriveColor
																					. " highpass " . filterHighpass . " lowpass " . filterLowpass . " Norm", , "Hide")

					if !FileExist(temp2Name)
						temp2Name := temp1Name

					if (noiseVolume > 0)
						RunWait("`"" . kSoX . "`" -m -v " . noiseVolume . " `"" . kResourcesDirectory . "Sounds\Noise.wav`" `""
														  . temp2Name . "`" `"" . temp1Name . "`" channels 1 reverse vad -p 1 reverse", , "Hide")
					else
						RunWait("`"" . kSoX . "`" `"" . temp2Name . "`" `"" . temp1Name . "`" channels 1 reverse vad -p 1 reverse", , "Hide")

					volume := Round(this.iVolume / 100, 2)

					if (clickVolume > 0)
						RunWait("`"" . kSoX . "`" -v " . clickVolume . " `"" . kResourcesDirectory . "Sounds\Click.wav`" `"" . temp1Name . "`" `"" . temp2Name . "`" norm vol " . volume, , "Hide")
					else
						RunWait("`"" . kSoX . "`" `"" . temp1Name . "`" `"" . temp2Name . "`" norm vol " . volume, , "Hide")
				}
				catch Any as exception {
					logError(exception, true)

					kSox := false

					if !kSilentMode
						showMessage(substituteVariables(translate("Cannot start SoX (%kSoX%) - please check the configuration..."))
								  , translate("Modular Simulator Controller System"), "Alert.png", 5000, "Center", "Bottom", 800)

					if (this.Synthesizer = "Windows")
						this.iSpeechSynthesizer.Speak(text, (wait ? 0x0 : 0x1))
				}

				if (cache && noSpeak)
					return temp2Name

				this.wait()

				if (wait || !this.Awaitable)
					this.playSound(temp2Name, true)
				else {
					this.playSound(temp2Name, false)

					this.iPlaysCacheFile := true
				}
			}
			finally {
				try {
					if FileExist(temp1Name)
						deleteFile(temp1Name)

					if (!cache && FileExist(temp2Name))
						deleteFile(temp2Name)
				}
				catch Any as exception {
					logError(exception)
				}
			}
		}
		else if (this.Synthesizer = "Windows")
			this.iSpeechSynthesizer.Speak(text, (wait ? 0x0 : 0x1))
		else if inList(["dotNet", "Azure", "Google", "OpenAI", "ElevenLabs", "Yandex", "Piper"], this.Synthesizer) {
			tempName := (cache ? cacheFileName : temporaryFileName("temp", "wav"))

			this.speakToFile(tempName, text)

			if !FileExist(tempName)
				return

			this.playSound(tempName, wait || !cache)

			if !cache
				deleteFile(tempName)
		}
	}

	speakToFile(fileName, text) {
		local oldStream, stream, ssml, name, model, voice, request, result, header, file, id
		local tempFileName, options, buf, preset, pcm, serverURL

		if (this.Synthesizer = "Windows") {
			oldStream := this.iSpeechSynthesizer.AudioOutputStream

			stream := ComObject("Sapi.SpFileStream")

			try {
				stream.Open(fileName, 0x3, 0)

				this.iSpeechSynthesizer.AudioOutputStream := stream

				this.iSpeechSynthesizer.Speak(text, 0x0)
			}
			finally {
				stream.Close()

				this.iSpeechSynthesizer.AudioOutputStream := oldStream
			}
		}
		else if inList(["dotNet", "Azure", "Google"], this.Synthesizer) {
			try {
				if ((this.Synthesizer = "Google") && (this.iGoogleMode = "RPC")) {
					name := string2Values(" - ", this.Voice)
					voice := string2Values("-", this.Voice)

					this.iSpeechSynthesizer.SetVoice(name[1], name[2], voice[1] . "-" . voice[2])
				}
			}
			catch Any as exception {
				logError(exception, true)
			}

			ssml := "<speak version=`"1.0`" xmlns=`"http://www.w3.org/2001/10/synthesis`" xml:lang=`"%language%`">"
		    if (this.Synthesizer != "Google")
				ssml .= " <voice name=`"%voice%`">"

			if ((this.Synthesizer = "Azure") || (this.Synthesizer = "Google")) {
				ssml .= "  <prosody pitch=`"%pitch%`" rate=`"%rate%`""

				if !kSoX
					ssml .= " volume=`"%volume%`""

				ssml .= ">"
			}
			else
				ssml .= "  <prosody pitch=`"%pitch%`">"

			ssml .= "  %text%"
			ssml .= "  </prosody>"
			if (this.Synthesizer != "Google")
				ssml .= " </voice>"
			ssml .= "</speak>"

			ssml := substituteVariables(ssml, {volume: this.iVolume, pitch: ((this.iPitch > 0) ? "+" : "-") . Abs(this.iPitch) . "st", rate: 1 + (0.05 * this.iRate)
											 , language: this.Locale, voice: this.Voice, text: StrReplace(text, "%", "|||percent|||")})

			ssml := StrReplace(ssml, "|||percent|||", "%")

			try {
				if ((this.Synthesizer = "Google") && (this.iGoogleMode = "HTTP")) {
					name := string2Values(" - ", this.Voice)
					voice := string2Values("-", this.Voice)

					request := Map("input", Map("ssml", ssml)
								 , "voice", Map("languageCode", voice[1] . "-" . voice[2], "name", name[1], "ssmlGender", name[2])
								 , "audioConfig", Map("audioEncoding", "LINEAR16"))

					result := WinHttpRequest().POST("https://texttospeech.googleapis.com/v1/text:synthesize?key=" . this.iAPIKey
												  , JSON.print(request), Map("Content-Type", "application/json"), {Object: true, Encoding: "UTF-8"})

					if ((result.Status >= 200) && (result.Status < 300))
						this.iSpeechSynthesizer.WriteAudio(result.JSON["audioContent"], fileName)
					else
						throw "Error during speech synthesis..."
				}
				else if !this.iSpeechSynthesizer.SpeakSsmlToFile(fileName, ssml)
					throw "Error during speech synthesis..."
			}
			catch Any as exception {
				logError(exception, true)

				try {
					if (this.Synthesizer = "Azure")
						SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling Azure Cognitive Services. Maybe your contingent is exhausted.")
					else if (this.Synthesizer = "Google")
						SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling Google Speech Services. Maybe your contingent is exhausted.")
				}
				catch Any {
					try
						if (this.Synthesizer = "Azure")
							SpeechSynthesizer("Windows", true, "EN").speak("Error while calling Azure Cognitive Services. Maybe your contingent is exhausted.")
						else if (this.Synthesizer = "Google")
							SpeechSynthesizer("Windows", true, "EN").speak("Error while calling Google Speech Services. Maybe your contingent is exhausted.")
				}
			}
		}
		else if (this.Synthesizer = "OpenAI") {
			try {
				model := string2Values("/", this.Voice)
				voice := model[2]
				model := model[1]

				result := WinHttpRequest().POST(this.iServerURL . "/v1/audio/speech"
											  , JSON.print(Map("model", model, "voice", voice, "input", text
															 , "response_format", "mp3"
															 , "instructions", this.iInstructions
															 , "speed", Min(4, Max(0.25, 1 + (0.05 * this.iRate)))))
											  , Map("Authorization", ("Bearer " . this.iAPIKey)
												  , "Content-Type", "application/json")
											  , {Raw: true})

				if ((result.Status >= 200) && (result.Status < 300)) {
					tempFileName := temporaryFileName("Audio", "mp3")

					file := FileOpen(tempFileName, "w")

					file.RawWrite(result.Raw)

					file.Close()

					RunWait("`"" . kBinariesDirectory . "Audio Capture\ffmpeg.exe`" -i `"" . tempFileName . "`" -acodec pcm_s16le -ac 1 -ar 16000 `"" . fileName . "`"", , "Hide")

					if !isDebug()
						deleteFile(tempFileName)
				}
				else
					throw "Error during speech synthesis..."
			}
			catch Any as exception {
				logError(exception, true)

				try {
					SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling OpenAI API. Maybe your contingent is exhausted.")
				}
				catch Any {
					try
						SpeechSynthesizer("Windows", true, "EN").speak("Error while calling OpenAI API. Maybe your contingent is exhausted.")
				}
			}
		}
		else if (this.Synthesizer = "ElevenLabs") {
			try {
				id := (InStr(this.Voice, "(") ? StrReplace(string2Values("(", this.Voice)[2], ")", "") : this.Voice)

				result := WinHttpRequest().POST("https://api.elevenlabs.io/v1/text-to-speech/" . id
											  . "?output_format=pcm_" . SpeechSynthesizer.sElevenLabsSampleFrequency
											  , JSON.print(Map("text", text))
											  , Map("xi-api-key", this.iAPIKey
												  , "Content-Type", "application/json")
											  , {Raw: true})

				if ((result.Status >= 200) && (result.Status < 300)) {
					header := SpeechSynthesizer.WAVHeader(SpeechSynthesizer.sElevenLabsSampleFrequency)

					header.setLength(result.Raw.Size)

					file := FileOpen(fileName, "w")

					file.RawWrite(ObjGetDataPtr(header), ObjGetDataSize(header))
					file.RawWrite(result.Raw)

					file.Close()
				}
				else
					throw "Error during speech synthesis..."
			}
			catch Any as exception {
				logError(exception, true)

				try {
					SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling ElevenLabs. Maybe your contingent is exhausted.")
				}
				catch Any {
					SpeechSynthesizer("Windows", true, "EN").speak("Error while calling ElevenLabs. Maybe your contingent is exhausted.")
				}
			}
		}
		else if (this.Synthesizer = "Yandex") {
			try {
				if (this.iYandexMode = "V3") {
					preset := SpeechSynthesizer.YandexProvider.Preset(SpeechSynthesizer.YandexProvider.Tone(text))
					pcm := SpeechSynthesizer.YandexProvider.Synthesize(text, this.Voice, this.iAPIKey, this.iServerURL
																	 , SpeechSynthesizer.sYandexSampleFrequency
																	 , Min(3, Max(0.1, 1 + (0.05 * this.iRate))) * preset["Speed"]
																	 , preset["Pitch"], preset["Role"])

					SpeechSynthesizer.YandexProvider.WriteWAV(fileName, pcm, SpeechSynthesizer.sYandexSampleFrequency)
				}
				else {
					options := ("?sampleRateHertz=" . SpeechSynthesizer.sYandexSampleFrequency . "&format=mp3"
							  . "&voice=" . this.Voice . "&speed=" . Min(3, Max(0.1, 1 + (0.05 * this.iRate)))
							  . "&text=" . WinHTTPRequest._EncodeDecode(text, true, true))

					if InStr(this.iServerURL, "speech/v1/tts:synthesize")
						serverURL := this.iServerURL
					else
						serverURL := (this.iServerURL . "/speech/v1/tts:synthesize")

					result := WinHttpRequest().POST(serverURL . options
												  , , Map("Authorization", ("Api-Key " . this.iAPIKey))
												  , {Raw: true})

					if ((result.Status >= 200) && (result.Status < 300)) {
						tempFileName := temporaryFileName("Audio", "mp3")

						file := FileOpen(tempFileName, "w")

						file.RawWrite(result.Raw)

						file.Close()

						RunWait("`"" . kBinariesDirectory . "Audio Capture\ffmpeg.exe`" -i `"" . tempFileName . "`" -acodec pcm_s16le -ac 1 -ar 16000 `"" . fileName . "`"", , "Hide")

						if !isDebug()
							deleteFile(tempFileName)
					}
					else
						throw "Error during speech synthesis..."
				}
			}
			catch Any as exception {
				logError(exception, true)

				try {
					SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling Yandex API. Maybe your contingent is exhausted.")
				}
				catch Any {
					try
						SpeechSynthesizer("Windows", true, "EN").speak("Error while calling Yandex API. Maybe your contingent is exhausted.")
				}
			}
		}
		else if (this.Synthesizer = "Piper") {
			try {
				result := WinHttpRequest().POST(this.iServerURL . "/synthesize"
											  , JSON.print(Map("voice", this.Voice, "text", text
															 , "length_scale", Min(2, Max(0.5, 1 - (0.05 * this.iRate)))))
											  , Map("Content-Type", "application/json")
											  , {Raw: true})

				if ((result.Status >= 200) && (result.Status < 300)) {
					file := FileOpen(fileName, "w")

					file.RawWrite(result.Raw)

					file.Close()
				}
				else
					throw "Error during speech synthesis..."
			}
			catch Any as exception {
				logError(exception, true)

				try {
					SpeechSynthesizer("dotNET", true, "EN").speak("Error while calling Piper API.")
				}
				catch Any {
					try
						SpeechSynthesizer("Windows", true, "EN").speak("Error while calling Piper API.")
				}
			}
		}
	}

	speakTest(language := false) {
		if !language
			language := this.Language

		try	{
			switch language, false {
				case "DE":
					this.speak("Falsches Üben von Xylophonmusik quält jeden größeren Zwerg")
				case "ES":
					this.speak("Extraño pan de col y kiwi se quemó bajo fugaz vaho")
				case "FR":
					this.speak("Portez ce vieux whisky au juge blond qui fume")
				case "IT":
					this.speak("Che tempi brevi zio, quando solfeggi")
				case "PT":
					this.speak("Zebras caolhas de Java querem mandar fax para moça gigante de New York")
				case "PL":
					this.speak("Mężny bądź, chroń pułk twój i sześć flag")
				case "RU":
					this.speak("Съешь ещё этих мягких французских булок да выпей чаю")
				case "ZH":
					this.speak("潮水冲淡了他们留在沙滩上的脚印")
				case "JA":
					this.speak("素早い茶色のキツネが怠け者の犬を飛び越える")
				default:
					this.speak("The quick brown fox jumps over the lazy dog")
			}
		}
		catch Any as exception {
			logError(exception, true)
		}
	}

	static correctRUGrammar(text) {
		static units := Map(
			0, cm("ноль", "нуля", "нулю", "ноль", "нулём", "нуле"),
			1, Map("m", cm("один", "одного", "одному", "один", "одним", "одном")
				 , "f", cm("одна", "одной", "одной", "одну", "одной", "одной")
				 , "n", cm("одно", "одного", "одному", "одно", "одним", "одном")),
			2, Map("m", cm("два", "двух", "двум", "два", "двумя", "двух")
				 , "f", cm("две", "двух", "двум", "две", "двумя", "двух")
				 , "n", cm("два", "двух", "двум", "два", "двумя", "двух")),
			3, cm("три", "трёх", "трём", "три", "тремя", "трёх"),
			4, cm("четыре", "четырёх", "четырём", "четыре", "четырьмя", "четырёх"),
			5, cm("пять", "пяти", "пяти", "пять", "пятью", "пяти"),
			6, cm("шесть", "шести", "шести", "шесть", "шестью", "шести"),
			7, cm("семь", "семи", "семи", "семь", "семью", "семи"),
			8, cm("восемь", "восьми", "восьми", "восемь", "восемью", "восьми"),
			9, cm("девять", "девяти", "девяти", "девять", "девятью", "девяти")
		)
		static teens := Map(
			10, cm("десять", "десяти", "десяти", "десять", "десятью", "десяти"),
			11, cm("одиннадцать", "одиннадцати", "одиннадцати", "одиннадцать", "одиннадцатью", "одиннадцати"),
			12, cm("двенадцать", "двенадцати", "двенадцати", "двенадцать", "двенадцатью", "двенадцати"),
			13, cm("тринадцать", "тринадцати", "тринадцати", "тринадцать", "тринадцатью", "тринадцати"),
			14, cm("четырнадцать", "четырнадцати", "четырнадцати", "четырнадцать", "четырнадцатью", "четырнадцати"),
			15, cm("пятнадцать", "пятнадцати", "пятнадцати", "пятнадцать", "пятнадцатью", "пятнадцати"),
			16, cm("шестнадцать", "шестнадцати", "шестнадцати", "шестнадцать", "шестнадцатью", "шестнадцати"),
			17, cm("семнадцать", "семнадцати", "семнадцати", "семнадцать", "семнадцатью", "семнадцати"),
			18, cm("восемнадцать", "восемнадцати", "восемнадцати", "восемнадцать", "восемнадцатью", "восемнадцати"),
			19, cm("девятнадцать", "девятнадцати", "девятнадцати", "девятнадцать", "девятнадцатью", "девятнадцати")
		)
		static tens := Map(
			2, cm("двадцать", "двадцати", "двадцати", "двадцать", "двадцатью", "двадцати"),
			3, cm("тридцать", "тридцати", "тридцати", "тридцать", "тридцатью", "тридцати"),
			4, cm("сорок", "сорока", "сорока", "сорок", "сорока", "сорока"),
			5, cm("пятьдесят", "пятидесяти", "пятидесяти", "пятьдесят", "пятьюдесятью", "пятидесяти"),
			6, cm("шестьдесят", "шестидесяти", "шестидесяти", "шестьдесят", "шестьюдесятью", "шестидесяти"),
			7, cm("семьдесят", "семидесяти", "семидесяти", "семьдесят", "семьюдесятью", "семидесяти"),
			8, cm("восемьдесят", "восьмидесяти", "восьмидесяти", "восемьдесят", "восемьюдесятью", "восьмидесяти"),
			9, cm("девяносто", "девяноста", "девяноста", "девяносто", "девяноста", "девяноста")
		)
		static hundreds := Map(
			1, cm("сто", "ста", "ста", "сто", "ста", "ста"),
			2, cm("двести", "двухсот", "двумстам", "двести", "двумястами", "двухстах"),
			3, cm("триста", "трёхсот", "трёмстам", "триста", "тремястами", "трёхстах"),
			4, cm("четыреста", "четырёхсот", "четырёмстам", "четыреста", "четырьмястами", "четырёхстах"),
			5, cm("пятьсот", "пятисот", "пятистам", "пятьсот", "пятьюстами", "пятистах"),
			6, cm("шестьсот", "шестисот", "шестистам", "шестьсот", "шестьюстами", "шестистах"),
			7, cm("семьсот", "семисот", "семистам", "семьсот", "семьюстами", "семистах"),
			8, cm("восемьсот", "восьмисот", "восьмистам", "восемьсот", "восемьюстами", "восьмистах"),
			9, cm("девятьсот", "девятисот", "девятистам", "девятьсот", "девятьюстами", "девятистах")
		)
		static nouns := Map(
			"круг", nd("m", "круг", "круга", "кругу", "круг", "кругом", "круге", "круги", "кругов", "кругам", "круги", "кругами", "кругах"),
			"секунд", nd("f", "секунда", "секунды", "секунде", "секунду", "секундой", "секунде", "секунды", "секунд", "секундам", "секунды", "секундами", "секундах"),
			"минут", nd("f", "минута", "минуты", "минуте", "минуту", "минутой", "минуте", "минуты", "минут", "минутам", "минуты", "минутами", "минутах"),
			"машин", nd("f", "машина", "машины", "машине", "машину", "машиной", "машине", "машины", "машин", "машинам", "машины", "машинами", "машинах"),
			"позици", nd("f", "позиция", "позиции", "позиции", "позицию", "позицией", "позиции", "позиции", "позиций", "позициям", "позиции", "позициями", "позициях"),
			"пит-стоп", nd("m", "пит-стоп", "пит-стопа", "пит-стопу", "пит-стоп", "пит-стопом", "пит-стопе", "пит-стопы", "пит-стопов", "пит-стопам", "пит-стопы", "пит-стопами", "пит-стопах"),
			"литр", nd("m", "литр", "литра", "литру", "литр", "литром", "литре", "литры", "литров", "литрам", "литры", "литрами", "литрах"),
			"галлон", nd("m", "галлон", "галлона", "галлону", "галлон", "галлоном", "галлоне", "галлоны", "галлонов", "галлонам", "галлоны", "галлонами", "галлонах"),
			"метр", nd("m", "метр", "метра", "метру", "метр", "метром", "метре", "метры", "метров", "метрам", "метры", "метрами", "метрах"),
			"процент", nd("m", "процент", "процента", "проценту", "процент", "процентом", "проценте", "проценты", "процентов", "процентам", "проценты", "процентами", "процентах"),
			"градус", nd("m", "градус", "градуса", "градусу", "градус", "градусом", "градусе", "градусы", "градусов", "градусам", "градусы", "градусами", "градусах"),
			"вариант", nd("m", "вариант", "варианта", "варианту", "вариант", "вариантом", "варианте", "варианты", "вариантов", "вариантам", "варианты", "вариантами", "вариантах"),
			"оборот", nd("m", "оборот", "оборота", "обороту", "оборот", "оборотом", "обороте", "обороты", "оборотов", "оборотам", "обороты", "оборотами", "оборотах"),
			"раз", nd("m", "раз", "раза", "разу", "раз", "разом", "разе", "разы", "раз", "разам", "разы", "разами", "разах")
		)
		static nounKeys := ["пит-стоп", "секунд", "минут", "машин", "позици", "литр", "галлон", "процент"
						  , "градус", "вариант", "оборот", "круг", "метр", "раз"]
		static zap := Map("nom", "запятая", "gen", "запятой", "dat", "запятой", "acc", "запятую"
						, "ins", "запятой", "prep", "запятой")

		cm(nom, gen, dat, acc, ins, prep) {
			return Map("nom", nom, "gen", gen, "dat", dat, "acc", acc, "ins", ins, "prep", prep)
		}

		nd(g, nom, gen, dat, acc, ins, prep, nomP, genP, datP, accP, insP, prepP) {
			return Map("g", g
					 , "nom", nom, "gen", gen, "dat", dat, "acc", acc, "ins", ins, "prep", prep
					 , "nomP", nomP, "genP", genP, "datP", datP, "accP", accP, "insP", insP, "prepP", prepP)
		}

		thousandWord(k, c) {
			local last1 := Mod(k, 10)
			local last2 := Mod(k, 100)

			if ((last1 = 1) && (last2 != 11))
				return cm("тысяча", "тысячи", "тысяче", "тысячу", "тысячей", "тысяче")[c]
			else if ((last1 >= 2) && (last1 <= 4) && !((last2 >= 12) && (last2 <= 14)))
				return cm("тысячи", "тысяч", "тысячам", "тысячи", "тысячами", "тысячах")[c]
			else
				return cm("тысяч", "тысяч", "тысячам", "тысяч", "тысячами", "тысячах")[c]
		}

		numberToWords(n, c, g) {
			local u, t, r, h, th, res

			if (n = 0)
				return units[0][c]

			if (n < 10) {
				u := units[n]

				if u.Has("m")
					return u[g][c]

				return u[c]
			}

			if (n < 20)
				return teens[n][c]

			if (n < 100) {
				t := (n // 10)
				r := Mod(n, 10)

				res := tens[t][c]

				if r
					res .= (A_Space . numberToWords(r, c, g))

				return res
			}

			if (n < 1000) {
				h := (n // 100)
				r := Mod(n, 100)

				res := hundreds[h][c]

				if r
					res .= (A_Space . numberToWords(r, c, g))

				return res
			}

			if (n < 1000000) {
				th := (n // 1000)
				r := Mod(n, 1000)

				res := (numberToWords(th, c, "f") . A_Space . thousandWord(th, c))

				if r
					res .= (A_Space . numberToWords(r, c, g))

				return res
			}

			return n
		}

		findNoun(word) {
			local key, data, name, form

			word := StrLower(word)

			for key, data in nouns
				for name, form in data
					if ((name != "g") && (word = form))
						return key

			return ""
		}

		getCase(before) {
			before := Trim(before)

			if RegExMatch(before, "i)(?<![а-яё])(на|через|за|про)\s*$")
				return "acc"

			if RegExMatch(before, "i)(?<![а-яё])в\s*$")
				return "prep"

			if RegExMatch(before, "i)(?<![а-яё])(около|до|после|для|от|с)\s*$")
				return "gen"

			if RegExMatch(before, "i)(?<![а-яё])к\s*$")
				return "dat"

			if RegExMatch(before, "i)(отыграл|отыграла|отыграли|потерял|потеряла|потеряли|уступил|уступила|уступили|смоделировал|смоделировала|проехал|проехала)\s*$")
				return "acc"

			return "nom"
		}

		getNounForm(data, n, c) {
			local last1 := Mod(n, 10)
			local last2 := Mod(n, 100)
			local one := ((last1 = 1) && (last2 != 11))
			local two := ((last1 >= 2) && (last1 <= 4) && !((last2 >= 12) && (last2 <= 14)))

			if ((c = "nom") || (c = "acc")) {
				if one
					return data[c]
				else if two
					return data["gen"]
				else
					return data["genP"]
			}
			else
				return (one ? data[c] : data[c . "P"])
		}

		correct(text) {
			local pattern := "i)(\d+)\s+(запятая|точка)\s+(\d+)\s+([а-яё-]+)|(\d+)\s+([а-яё-]+)"
			local matches := []
			local pos := 1
			local m, dec, num, frac, word, result
			local i, prefix, before, after, key, data, n, c, g, one
			local nw, nf, verb

			while RegExMatch(text, pattern, &m, pos) {
				dec := (m[2] != "")
				num := (dec ? m[1] : m[5])
				frac := (dec ? m[3] : "")
				word := (dec ? m[4] : m[6])

				matches.Push({pos: m.Pos, len: m.Len, dec: dec, n1: num, n2: frac, noun: word})
				pos := m.Pos + m.Len
			}

			result := text
			i := matches.Length

			while (i >= 1) {
				m := matches[i]
				i -= 1

				before := SubStr(text, 1, m.pos - 1)
				key := findNoun(m.noun)

				if (key = "")
					continue

				data := nouns[key]
				n := Integer(m.n1)
				c := getCase(before)
				g := data["g"]
				one := ((Mod(n, 10) = 1) && (Mod(n, 100) != 11))

				if m.dec {
					frac := Integer(m.n2)
					nw := numberToWords(n, c, g) . " " . zap[c] . " " . numberToWords(frac, c, "f")
					nf := data["gen"]
				}
				else {
					nw := numberToWords(n, c, g)
					nf := getNounForm(data, n, c)
				}

				; "два варианта пит-стопов" -> "два варианта пит-стопа"
				if (key = "вариант") {
					after := SubStr(text, m.pos + m.len, 40)

					if RegExMatch(after, "i)^\s+пит-стоп[а-яё]*", &pm) {
						nf .= " пит-стопа"
						m.len += pm.Len
					}
				}

				; "осталось 1 литр" -> "остался один литр"
				prefix := SubStr(result, 1, m.pos - 1)

				if one {
					if RegExMatch(prefix, "i)осталось(\s*)$") {
						verb := ((g = "m") ? "остался" : ((g = "f") ? "осталась" : "осталось"))
						prefix := RegExReplace(prefix, "i)осталось(\s*)$", verb . "$1")
					}
					else if ((key = "пит-стоп") && RegExMatch(prefix, "i)запланировано(\s*)$"))
						prefix := RegExReplace(prefix, "i)запланировано(\s*)$", "запланирован$1")
				}

				result := (prefix . nw . A_Space . nf . SubStr(result, m.pos + m.len))
			}

			; remaining standalone numbers: "Машина 12", "P 14", "в повороте 1"
			pos := 1

			while RegExMatch(result, "(?<![\w-])(\d+)(?![\w-])", &nm, pos) {
				n := Integer(nm[1])
				words := numberToWords(n, getCase(SubStr(result, 1, nm.Pos - 1)), "m")

				result := (SubStr(result, 1, nm.Pos - 1) . words . SubStr(result, nm.Pos + nm.Len))
				pos := nm.Pos + StrLen(words)
			}

			return result
		}

		return correct(text)
	}

	static correctENGrammar(text) {
		local word, count

		static numerals := CaseInsensitiveMap("lap", ["lap", "laps"]					; lap
										, "second", ["second", "seconds"]			; second
										, "minute", ["minute", "minutes"]			; minute
										, "position", ["position", "positions"]		; position
										, "pitstop", ["pitstop", "pitstops"]		; pitstop
										, "liter", ["liter", "liters"]				; liter
										, "meter", ["meter", "meters"]				; meter
										, "car", ["car", "cars"])					; car

		correctWord(num, word) {
			local candidate, cases

			for candidate, cases in numerals
				if (InStr(word, candidate) == 1)
					return ((num == 1) ? cases[1] : cases[2])

			return word
		}

		text := string2Values(A_Space, text)

		count := text.Length

		loop count {
			word := text[A_Index]

			if (isInteger(word) && (A_Index < count))
				text[A_Index + 1] := correctWord(word, text[A_Index + 1])
		}

		return values2String(A_Space, text*)
	}

	static correctDEGrammar(text) {
		local word, count

		static numerals := CaseInsensitiveMap("runde", ["Runde", "Runden"]					; lap
										, "sekunde", ["Sekunde", "Sekunden"]			; second
										, "minute", ["Minute", "Minuten"]				; minute
										, "position", ["Position", "Positionen"]		; position
										, "boxenstop", ["Boxenstopp", "Boxenstopps"])	; pitstop

		correctWord(num, word) {
			local candidate, cases

			for candidate, cases in numerals
				if (InStr(word, candidate) == 1)
					return ((num == 1) ? cases[1] : cases[2])

			return word
		}

		text := string2Values(A_Space, text)

		count := text.Length

		loop count {
			word := text[A_Index]

			if (isInteger(word) && (A_Index < count))
				text[A_Index + 1] := correctWord(word, text[A_Index + 1])
		}

		return values2String(A_Space, text*)
	}

	correctGrammar(text) {
		switch this.Language, false {
			case "EN":
				return SpeechSynthesizer.correctENGrammar(text)
			case "DE":
				return SpeechSynthesizer.correctDEGrammar(text)
			case "RU":
				return SpeechSynthesizer.correctRUGrammar(text)
			default:
				return text
		}
	}

	isSpeaking() {
		if this.iSoundPlayer {
			if ProcessExist(this.iSoundPlayer)
				return true
			else {
				this.iSoundPlayer := false
				this.iPlaysCacheFile := false

				return false
			}
		}
		else
			return false
	}

	pause() {
		local status

		if (this.Synthesizer = "Windows") {
			status := this.iSpeechSynthesizer.Status.RunningState

			if (status = 0)
				this.iSpeechSynthesizer.Resume
			else if (status = 2)
				this.iSpeechSynthesizer.Pause
		}
	}

	wait() {
		if this.iSoundPlayer {
			while this.isSpeaking()
				Sleep(1)
		}
		else
			this.stop()
	}

	stop() {
		local pid := this.iSoundPlayer
		local status

		if pid {
			if ProcessExist(pid) {
				ProcessClose(pid)

				this.iSoundPlayer := false
				this.iPlaysCacheFile := false
			}

			return true
		}
		else if (this.iPlaysCacheFile || inList(["dotNet", "Azure", "Google", "OpenAI"
											   , "ElevenLabs", "Yandex", "Piper"], this.Synthesizer)) {
			playSound("SystemPlayer", false)

			if this.iPlaysCacheFile {
				this.iPlaysCacheFile := false

				return true
			}
		}
		else if (this.Synthesizer = "Windows") {
			status := this.iSpeechSynthesizer.Status.RunningState

			if (status = 0)
				this.iSpeechSynthesizer.Resume

			this.iSpeechSynthesizer.Speak("", 0x1 | 0x2)
		}

		return false
	}

	setRate(rate) {
		this.iRate := rate

		if (this.Synthesizer = "Windows")
			this.iSpeechSynthesizer.Rate := rate
		else if (this.Synthesizer = "dotNET")
			this.iSpeechSynthesizer.SetProsody(rate, kSoX ? 100 : this.iVolume)
	}

	setVolume(volume) {
		this.iVolume := volume

		if (this.Synthesizer = "Windows")
			this.iSpeechSynthesizer.Volume := (kSoX ? 100 : volume)
		else if (this.Synthesizer = "dotNET")
			this.iSpeechSynthesizer.SetProsody(this.iRate, kSoX ? 100 : volume)
	}

	setPitch(pitch) {
		this.iPitch := pitch

		if (this.Synthesizer = "Windows")
			this.iSpeechSynthesizer.Speak("<pitch absmiddle = '" pitch "'/>", 0x20)
	}

	computeVoice(voice, language, randomize := true) {
		local voices := this.Voices
		local availableVoices := []
		local count, locale, ignore, candidate, id

		if inList(voices, voice)
			return voice

		if InStr(voice, "(") {
			if (this.Synthesizer != "ElevenLabs")
				id := StrReplace(string2Values("(", voice)[2], ")", "")
			else {
				locale := StrReplace(string2Values("(", voice)[2], ")", "")

				if (InStr(locale, language) != 1)
					voice := false
			}
		}

		if (this.Synthesizer = "Windows") {
			if language
				availableVoices := this.Voices[language]

			if ((voice == true) && language) {
				count := availableVoices.Length

				if (count == 0)
					voice := false
				else if randomize
					voice := availableVoices[Round(Random(1, count))]
				else
					voice := availableVoices[1]
			}
		}
		else if inList(["dotNet", "Azure", "Google"], this.Synthesizer) {
			if language {
				availableVoices := []

				for ignore, candidate in voices {
					locale := StrReplace(string2Values("(", candidate)[2], ")", "")

					if (InStr(locale, language) == 1)
						availableVoices.Push(candidate)
				}
			}

			if ((voice == true) && language) {
				count := availableVoices.Length

				if (count == 0)
					voice := false
				else if randomize
					voice := availableVoices[Round(Random(1, count))]
				else
					voice := availableVoices[1]
			}
		}
		else if ((this.Synthesizer = "OpenAI") || (this.Synthesizer = "ElevenLabs") || (this.Synthesizer = "Yandex")) {
			availableVoices := this.Voices

			if (voice == true) {
				count := availableVoices.Length

				if (count == 0)
					voice := false
				else if randomize
					voice := availableVoices[Round(Random(1, count))]
				else
					voice := availableVoices[1]
			}
			else if (voice && (this.Synthesizer = "Yandex"))
				return voice
			else if (voice && (InStr(voice, "(") || InStr(voice, "/")))
				return voice
		}
		else if (this.Synthesizer = "Piper") {
			if ((voice == true) && language) {
				availableVoices := this.Voices[language]

				count := availableVoices.Length

				if (count == 0)
					voice := false
				else if randomize
					voice := availableVoices[Round(Random(1, count))]
				else
					voice := availableVoices[1]
			}
		}

		if (availableVoices.Length > 0)
			if (voice && (voice != true) && inList(availableVoices, voice))
				return voice

		if (voices.Length > 0) {
			if (voice && (voice != true) && inList(voices, voice))
				return voice
			else
				return ((availableVoices.Length > 0) ? availableVoices[1] : voices[1])
		}
		else
			return ((availableVoices.Length > 0) ? availableVoices[1] : "")
	}

	setVoice(language, name) {
		if (Trim(name) = "")
			return false

		if (this.Synthesizer = "Windows") {
			if !inList(this.Voices, name)
				return false

			while !(this.iSpeechSynthesizer.Status.RunningState = 1)
				Sleep(200)

			this.iSpeechSynthesizer.Voice := this.iSpeechSynthesizer.GetVoices("Name=" . name).Item(0)
			this.iLanguage := language
			this.iVoice := name
		}
		else if inList(["dotNet", "Azure", "Google"], this.Synthesizer) {
			name := string2Values("(", name)

			this.iLanguage := language
			this.iVoice := name[1]
			this.iLocale := StrReplace(name[2], ")", "")
		}
		else if ((this.Synthesizer = "OpenAI") || (this.Synthesizer = "ElevenLabs")
											   || (this.Synthesizer = "Yandex")
											   || (this.Synthesizer = "Piper")) {
			this.iLanguage := language
			this.iVoice := name
		}

		return true
	}
}