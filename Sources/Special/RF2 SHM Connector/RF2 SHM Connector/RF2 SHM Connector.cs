/*
RF2 SHM Provider main class.

Small parts original by: The Iron Wolf (vleonavicius@hotmail.com; thecrewchief.org)
*/
using SHMConnector.rFactor2Data;
using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Collections.Generic;
using static SHMConnector.rFactor2Constants.rF2GamePhase;
using static SHMConnector.rFactor2Constants.rF2PitState;

namespace SHMConnector {
	public class SHMConnector {
		bool connected = false;

		// Read buffers:
		MappedBuffer<rF2Telemetry> telemetryBuffer = new MappedBuffer<rF2Telemetry>(rFactor2Constants.MM_TELEMETRY_FILE_NAME, true /*partial*/, true /*skipUnchanged*/);
		MappedBuffer<rF2Scoring> scoringBuffer = new MappedBuffer<rF2Scoring>(rFactor2Constants.MM_SCORING_FILE_NAME, true /*partial*/, true /*skipUnchanged*/);
		MappedBuffer<rF2Rules> rulesBuffer = new MappedBuffer<rF2Rules>(rFactor2Constants.MM_RULES_FILE_NAME, true /*partial*/, true /*skipUnchanged*/);
		MappedBuffer<rF2ForceFeedback> forceFeedbackBuffer = new MappedBuffer<rF2ForceFeedback>(rFactor2Constants.MM_FORCE_FEEDBACK_FILE_NAME, false /*partial*/, false /*skipUnchanged*/);
		MappedBuffer<rF2Graphics> graphicsBuffer = new MappedBuffer<rF2Graphics>(rFactor2Constants.MM_GRAPHICS_FILE_NAME, false /*partial*/, false /*skipUnchanged*/);
		MappedBuffer<rF2PitInfo> pitInfoBuffer = new MappedBuffer<rF2PitInfo>(rFactor2Constants.MM_PITINFO_FILE_NAME, false /*partial*/, true /*skipUnchanged*/);
		MappedBuffer<rF2Weather> weatherBuffer = new MappedBuffer<rF2Weather>(rFactor2Constants.MM_WEATHER_FILE_NAME, false /*partial*/, true /*skipUnchanged*/);
		MappedBuffer<rF2Extended> extendedBuffer = new MappedBuffer<rF2Extended>(rFactor2Constants.MM_EXTENDED_FILE_NAME, false /*partial*/, true /*skipUnchanged*/);

		// Write buffers:
		MappedBuffer<rF2HWControl> hwControlBuffer = new MappedBuffer<rF2HWControl>(rFactor2Constants.MM_HWCONTROL_FILE_NAME);
		MappedBuffer<rF2WeatherControl> weatherControlBuffer = new MappedBuffer<rF2WeatherControl>(rFactor2Constants.MM_WEATHER_CONTROL_FILE_NAME);
		MappedBuffer<rF2RulesControl> rulesControlBuffer = new MappedBuffer<rF2RulesControl>(rFactor2Constants.MM_RULES_CONTROL_FILE_NAME);
		MappedBuffer<rF2PluginControl> pluginControlBuffer = new MappedBuffer<rF2PluginControl>(rFactor2Constants.MM_PLUGIN_CONTROL_FILE_NAME);

		// Marshalled views:
		rF2Telemetry telemetry;
		rF2Scoring scoring;
		rF2Rules rules;
		rF2ForceFeedback forceFeedback;
		rF2Graphics graphics;
		rF2PitInfo pitInfo;
		rF2Weather weather;
		rF2Extended extended;

		// Marashalled output views:
		rF2HWControl hwControl;
		rF2WeatherControl weatherControl;
		rF2RulesControl rulesControl;
		rF2PluginControl pluginControl;

		public SHMConnector() {
		}

		public bool Open()
		{
			if (!this.connected)
				this.Connect();

			return connected;
		}

        public void Close()
		{
			if (this.connected)
				this.Disconnect();
			
			this.connected = false;
		}

        public string Call(string request)
        {
            Thread.CurrentThread.CurrentCulture = CultureInfo.CreateSpecificCulture("en-US");

			if (!this.connected) {
				Open();
				
				if (!this.connected)
					return "";
			}
			
            try
            {
                extendedBuffer.GetMappedData(ref extended);
                scoringBuffer.GetMappedData(ref scoring);
                telemetryBuffer.GetMappedData(ref telemetry);
                rulesBuffer.GetMappedData(ref rules);
                forceFeedbackBuffer.GetMappedDataUnsynchronized(ref forceFeedback);
                graphicsBuffer.GetMappedDataUnsynchronized(ref graphics);
                pitInfoBuffer.GetMappedData(ref pitInfo);
                weatherBuffer.GetMappedData(ref weather);
            }
            catch (Exception)
            {
                this.Disconnect();

                return "Error";
            }

            if (request.StartsWith("Pitstop"))
            {
				request = request.Split(new char[] { '=' }, 2)[1];

                string[] arguments = request.Split('=');
                string[] message = arguments[1].Split(':');

                if (arguments[0] == "Set")
                    this.ExecutePitstopSetCommand(message[0], message[1].Split(';'));
                else if ((arguments[0] == "Increase") || (arguments[0] == "Decrease"))
                    this.ExecutePitstopChangeCommand(message[0], arguments[0], message[1].Split(';'));

                StringWriter strWriter = new StringWriter();

                strWriter.WriteLine("[No Data]");
                strWriter.WriteLine("Active=false");

                return strWriter.ToString();
            }
            else if (request.StartsWith("Setup"))
                return this.ReadSetup();
            else if (request.StartsWith("Standings"))
                return this.ReadStandings();
            else
                return this.ReadData(); // + this.ReadSetup();
        }

        public string GetForname(byte[] name) {
			string forName = GetStringFromBytes(name);

			if (forName.Contains(" ")) {
				string[] names = forName.Split(' ');

				return names[0];
			}
			else
				return forName;
		}

		public string GetSurname(byte[] name) {
			string forName = GetStringFromBytes(name);

			if (forName.Contains(" "))
				return string.Join(" ", forName.Split(' ').Skip(1));
			else
				return "";
		}

		public string GetNickname(byte[] name) {
			string forName = GetStringFromBytes(name);

			if (forName.Contains(" ")) {
				string[] names = forName.Split(' ');

                return names[0].Substring(0, Math.Min(1, names[0].Length)) + names[1].Substring(0, Math.Min(1, names[1].Length));
            }
			else
				return "";
		}

		public string GetCarName(string carClass, string carName)
        {
			carName = carName.Trim();

            if (carName.Length > 0)
            {
                if (carName[0] == '#')
                {
                    char[] delims = { ' ' };
                    string[] parts = carName.Split(delims, 2);

                    if (parts.Length > 1)
                        carName = parts[1].Trim();
                }
                else if (carName.Contains("#"))
                    carName = carName.Split('#')[0].Trim();
            }
            else
                carName = carClass;

            return carName;
		}

		public string GetCarNr(int id, string carClass, string carName)
		{
            carName = carName.Trim();

			try {
				if (carName.Length > 0)
				{
					if (carName[0] == '#')
					{
						char[] delims = { ' ' };
						string[] parts = carName.Split(delims, 2);

						return parts[0].Split('#')[1].Trim();
					}
					else if (carName.Contains("#"))
						return carName.Split('#')[1].Trim().Split(' ')[0].Trim();
					else
						return (id + 1).ToString();
				}
				else
					return (id + 1).ToString();
            }
            catch (Exception)
            {
                return (id + 1).ToString();
            }
        }

		public string ReadStandings()
		{
			StringWriter strWriter = new StringWriter();
            
            strWriter.WriteLine("[Position Data]");

			if (connected)
			{
				int index = 0;

				for (int i = 1; i <= scoring.mScoringInfo.mNumVehicles; ++i)
                {
                    ref rF2VehicleScoring vehicle = ref scoring.mVehicles[i - 1];
                    double speed = VehicleSpeed(ref vehicle);

					/*
                    if ((vehicle.mInPits != 0) && (vehicle.mTotalLaps == 0))
                        if (speed < 5 || vehicle.mPitState == (byte)Stopped)
							continue;

					index += 1;
					*/
					index = i;

					ref rF2VehicleTelemetry telemetry = ref GetPlayerTelemetry(vehicle.mID, ref this.telemetry);

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".ID="); strWriter.WriteLine(vehicle.mID + 1);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Position="); strWriter.WriteLine(vehicle.mPlace);

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Laps="); strWriter.WriteLine(vehicle.mTotalLaps);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Lap.Running="); strWriter.WriteLine(vehicle.mLapDist / scoring.mScoringInfo.mLapDist);
                    strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Lap.Running.Valid="); strWriter.WriteLine(vehicle.mCountLapFlag == 2 ? "true" : "false");
                    strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Lap.Running.Time="); strWriter.WriteLine((long)((telemetry.mElapsedTime - telemetry.mLapStartET) * 1000));

                    int lapTime = (int)Math.Round(Normalize(vehicle.mLastLapTime) * 1000);

					if (lapTime == 0)
						lapTime = (int)Math.Round(Normalize(vehicle.mBestLapTime) * 1000);

					int sector1Time = (int)Math.Round(Normalize(vehicle.mLastSector1) * 1000);
					int sector2Time = (int)Math.Round(Normalize(vehicle.mLastSector2) * 1000) - sector1Time;
					int sector3Time = lapTime - sector1Time - sector2Time;

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Time="); strWriter.WriteLine(lapTime);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Time.Sectors="); strWriter.WriteLine(sector1Time + "," + sector2Time + "," + sector3Time);

					string carClass = GetStringFromBytes(vehicle.mVehicleClass);
					string carName = GetStringFromBytes(vehicle.mVehicleName);

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Nr="); strWriter.WriteLine(GetCarNr(vehicle.mID, carClass, carName));
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Class="); strWriter.WriteLine(carClass);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Car="); strWriter.WriteLine(GetCarName(carClass, carName));
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".CarRaw="); strWriter.WriteLine(carName);

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Driver.Forname="); strWriter.WriteLine(GetForname(vehicle.mDriverName));
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Driver.Surname="); strWriter.WriteLine(GetSurname(vehicle.mDriverName));
                    strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Driver.Nickname="); strWriter.WriteLine(GetNickname(vehicle.mDriverName));

                    strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".Driver.Name="); strWriter.WriteLine(GetStringFromBytes(vehicle.mDriverName));

                    strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".InPitLane="); strWriter.WriteLine(vehicle.mInPits != 0 ? "true" : "false");

					if (vehicle.mInPits != 0)
					{
						if (speed < 5 || vehicle.mPitState == (byte)Stopped)
						{
							strWriter.Write("Car."); strWriter.Write(index); strWriter.WriteLine(".InPit=true");
						}
						else
						{
							strWriter.Write("Car."); strWriter.Write(index); strWriter.WriteLine(".InPit=false");
						}
					}
					else
					{
                        strWriter.Write("Car."); strWriter.Write(index); strWriter.WriteLine(".InPit=false");
                    }

					if (vehicle.mIsPlayer == 1)
					{
						strWriter.Write("Driver.Car=");
						strWriter.WriteLine(index);
					}

					string compound = GetStringFromBytes(telemetry.mFrontTireCompoundName);

					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".TyreCompoundRaw="); strWriter.WriteLine(compound);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".TyreCompoundRawFront="); strWriter.WriteLine(compound);

					compound = GetStringFromBytes(telemetry.mRearTireCompoundName);
					strWriter.Write("Car."); strWriter.Write(index); strWriter.Write(".TyreCompoundRawRear="); strWriter.WriteLine(compound);
				}

                strWriter.Write("Car.Count="); strWriter.WriteLine(index);
            }
            else
			{
				strWriter.WriteLine("Active=false");
				strWriter.WriteLine("Car.Count=0");
				strWriter.WriteLine("Driver.Car=0");
			}

            return strWriter.ToString();
		}
		
		public void LogToTempFile(string message)
		{
			try
			{
				string tempPath = Path.GetTempPath();
				string logFile = Path.Combine(tempPath, "RF2SHMConnector.log");
				string logEntry = $"{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff} - {message}{Environment.NewLine}";
				File.AppendAllText(logFile, logEntry);
			}
			catch
			{
				// Ignore logging errors
			}
		}

		public string ReadData()
		{
			StringWriter strWriter = new StringWriter();

			ref rF2VehicleScoring playerScoring = ref GetPlayerScoring(ref scoring);
			ref rF2VehicleTelemetry playerTelemetry = ref GetPlayerTelemetry(playerScoring.mID, ref telemetry);

			string session = "";
			bool running = (connected && (extended.mSimulationThreadStarted != 0));

			strWriter.WriteLine("[Session Data]");
			strWriter.Write("Active="); strWriter.WriteLine((connected && (extended.mSessionStarted != 0)) ? "true" : "false");
			if (connected) {
				if ((playerTelemetry.mWheels == null) || (playerTelemetry.mTrackName == null))
					strWriter.WriteLine("Paused=true");
				else
				{
					strWriter.Write("Paused=");
					strWriter.WriteLine(scoring.mScoringInfo.mGamePhase <= (byte)GridWalk || scoring.mScoringInfo.mGamePhase == (byte)PausedOrHeartbeat ? "true" : "false");
				}

				/* if (scoring.mScoringInfo.mEndET <= 0.0 && (scoring.mScoringInfo.mMaxLaps - playerScoring.mTotalLaps) <= 0)
					session = "Finished";
				else */
				if (scoring.mScoringInfo.mSession >= 10 && scoring.mScoringInfo.mSession <= 13)
					session = "Race";
				else if (scoring.mScoringInfo.mSession >= 0 && scoring.mScoringInfo.mSession <= 4)
					session = "Practice";
				else if (scoring.mScoringInfo.mSession >= 5 && scoring.mScoringInfo.mSession <= 8)
					session = "Qualification";
				else
					session = "Other";

				strWriter.Write("Session="); strWriter.WriteLine(session);

				string vehicleClass = GetStringFromBytes(playerScoring.mVehicleClass);
				string vehicleName = GetStringFromBytes(playerScoring.mVehicleName);

				strWriter.Write("Car="); strWriter.WriteLine(GetCarName(vehicleClass, vehicleName));
				strWriter.Write("CarRaw="); strWriter.WriteLine(vehicleName);
				strWriter.Write("CarName="); strWriter.WriteLine(vehicleName);
				strWriter.Write("CarClass="); strWriter.WriteLine(vehicleClass);
				strWriter.Write("Track="); strWriter.WriteLine(GetStringFromBytes(playerTelemetry.mTrackName));
				strWriter.Write("SessionFormat="); strWriter.WriteLine((scoring.mScoringInfo.mEndET <= 0.0) ? "Laps" : "Time");
				strWriter.Write("FuelAmount="); strWriter.WriteLine(Math.Round(playerTelemetry.mFuelCapacity));

				long time = GetRemainingTime(ref playerScoring);

				strWriter.Write("SessionTimeRemaining="); strWriter.WriteLine(time);

				strWriter.Write("SessionLapsRemaining="); strWriter.WriteLine(GetRemainingLaps(ref playerScoring));
			}

			strWriter.WriteLine("[Stint Data]");
			if (connected) {
				strWriter.Write("DriverForname="); strWriter.WriteLine(GetForname(scoring.mScoringInfo.mPlayerName));
				strWriter.Write("DriverSurname="); strWriter.WriteLine(GetSurname(scoring.mScoringInfo.mPlayerName));
				strWriter.Write("DriverNickname="); strWriter.WriteLine(GetNickname(scoring.mScoringInfo.mPlayerName));

				strWriter.Write("DriverName="); strWriter.WriteLine(GetStringFromBytes(scoring.mScoringInfo.mPlayerName));
				
				strWriter.Write("Position="); strWriter.WriteLine(playerScoring.mPlace);

				strWriter.Write("LapValid="); strWriter.WriteLine((playerScoring.mCountLapFlag == 2) ? "true" : "false");

                int lapTime = (int)Math.Round(Normalize(playerScoring.mLastLapTime) * 1000);
                int bestLapTime = (int)Math.Round(Normalize(playerScoring.mBestLapTime) * 1000);

                if (lapTime == 0)
                    lapTime = bestLapTime;

                strWriter.Write("LapLastTime="); strWriter.WriteLine(lapTime);
                strWriter.Write("LapBestTime="); strWriter.WriteLine(bestLapTime);

                int sector1Time = (int)Math.Round(Normalize(playerScoring.mLastSector1) * 1000);
                int sector2Time = (int)Math.Round(Normalize(playerScoring.mLastSector2) * 1000) - sector1Time;
                int sector3Time = lapTime - sector1Time - sector2Time;

                strWriter.Write("LapLastSectorTimes="); strWriter.WriteLine(sector1Time + "," + sector2Time + "," + sector3Time);

                if (playerScoring.mNumPenalties > 0)
					strWriter.WriteLine("Penalty=true");

				strWriter.Write("Sector="); strWriter.WriteLine(playerScoring.mSector == 0 ? 3 : playerScoring.mSector);

				strWriter.Write("Running="); strWriter.WriteLine(playerScoring.mLapDist / scoring.mScoringInfo.mLapDist);
                    
				strWriter.Write("Laps="); strWriter.WriteLine(playerScoring.mTotalLaps);

				long time = GetRemainingTime(ref playerScoring);

				strWriter.Write("StintTimeRemaining="); strWriter.WriteLine(time);
				strWriter.Write("DriverTimeRemaining="); strWriter.WriteLine(time);

				strWriter.Write("InPitLane="); strWriter.WriteLine(playerScoring.mInPits != 0 ? "true" : "false");

                if (playerScoring.mInPits != 0) {
					double speed = VehicleSpeed(ref playerScoring);

					if (speed < 5 || playerScoring.mPitState == (byte)Stopped)
						strWriter.WriteLine("InPit=true");
					else
						strWriter.WriteLine("InPit=false");
				}
			}

			strWriter.WriteLine("[Car Data]");
			if (connected && (playerTelemetry.mWheels != null)) {
				strWriter.WriteLine("MAP=n/a");
				strWriter.Write("TC="); strWriter.WriteLine(extended.mPhysics.mTractionControl);
				strWriter.Write("ABS="); strWriter.WriteLine(extended.mPhysics.mAntiLockBrakes);
				strWriter.Write("BB="); strWriter.WriteLine(Math.Round(1 - playerTelemetry.mRearBrakeBias, 4) * 100);

				strWriter.Write("FuelRemaining="); strWriter.WriteLine(playerTelemetry.mFuel);
				strWriter.Write("TyreTemperature=");
				strWriter.WriteLine(GetCelcius(playerTelemetry.mWheels[0].mTireCarcassTemperature) + "," +
									GetCelcius(playerTelemetry.mWheels[1].mTireCarcassTemperature) + "," +
									GetCelcius(playerTelemetry.mWheels[2].mTireCarcassTemperature) + "," +
									GetCelcius(playerTelemetry.mWheels[3].mTireCarcassTemperature));
				strWriter.Write("TyrePressure=");
				strWriter.WriteLine(GetPsi(playerTelemetry.mWheels[0].mPressure) + "," +
									GetPsi(playerTelemetry.mWheels[1].mPressure) + "," +
									GetPsi(playerTelemetry.mWheels[2].mPressure) + "," +
									GetPsi(playerTelemetry.mWheels[3].mPressure));
				strWriter.Write("TyreWear=");
				if (extended.mPhysics.mTireMult > 0)
					strWriter.WriteLine((100 - Math.Round(playerTelemetry.mWheels[0].mWear * 100)) + "," +
										(100 - Math.Round(playerTelemetry.mWheels[1].mWear * 100)) + "," +
										(100 - Math.Round(playerTelemetry.mWheels[2].mWear * 100)) + "," +
										(100 - Math.Round(playerTelemetry.mWheels[3].mWear * 100)));
				else
					strWriter.WriteLine("0,0,0,0");
				strWriter.Write("BrakeTemperature=");
				strWriter.WriteLine(GetCelcius(playerTelemetry.mWheels[0].mBrakeTemp) + "," +
									GetCelcius(playerTelemetry.mWheels[1].mBrakeTemp) + "," +
									GetCelcius(playerTelemetry.mWheels[2].mBrakeTemp) + "," +
									GetCelcius(playerTelemetry.mWheels[3].mBrakeTemp));

				string compound = GetStringFromBytes(playerTelemetry.mFrontTireCompoundName);

				strWriter.Write("TyreCompoundRaw="); strWriter.WriteLine(compound);
				strWriter.Write("TyreCompoundRawFront="); strWriter.WriteLine(compound);

				compound = GetStringFromBytes(playerTelemetry.mRearTireCompoundName);
				strWriter.Write("TyreCompoundRawRear="); strWriter.WriteLine(compound);

				strWriter.Write("BodyworkDamage=0, 0, 0, 0, "); strWriter.WriteLine(extended.mTrackedDamages[playerTelemetry.mID].mAccumulatedImpactMagnitude / 1000);
				strWriter.WriteLine("SuspensionDamage=0, 0, 0, 0");
				strWriter.WriteLine("EngineDamage=0");

				if (playerTelemetry.mEngineWaterTemp > 0)
					strWriter.WriteLine("WaterTemperature=" + playerTelemetry.mEngineWaterTemp);

				if (playerTelemetry.mEngineOilTemp > 0)
					strWriter.WriteLine("OilTemperature=" + playerTelemetry.mEngineOilTemp);
			}

			strWriter.WriteLine("[Track Data]");
			if (connected)
			{
				strWriter.Write("Length="); strWriter.WriteLine(scoring.mScoringInfo.mLapDist);

				string grip = "Optimum";

				if (scoring.mScoringInfo.mAvgPathWetness >= 0.7)
					grip = "Flooded";
				else if (scoring.mScoringInfo.mAvgPathWetness >= 0.15)
					grip = "Wet";
				else if (scoring.mScoringInfo.mAvgPathWetness >= 0.075)
					grip = "Damp";
				else if (scoring.mScoringInfo.mAvgPathWetness > 0.02)
					grip = "Greasy";
				else if (scoring.mScoringInfo.mAvgPathWetness > 0.0)
					grip = "Green";
				else
					grip = "Fast";

				strWriter.WriteLine("Grip=" + grip);
				strWriter.Write("Temperature="); strWriter.WriteLine(scoring.mScoringInfo.mTrackTemp);

				int index = 0;

				for (int i = 0; i < scoring.mScoringInfo.mNumVehicles; ++i)	{
					ref rF2VehicleScoring vehicle = ref scoring.mVehicles[i];

					/*
                    double speed = VehicleSpeed(ref vehicle);

                    if ((vehicle.mInPits != 0) && (vehicle.mTotalLaps == 0))
                        if (speed < 5 || vehicle.mPitState == (byte)Stopped)
                            continue;
					*/

                    index += 1;

                    strWriter.WriteLine("Car." + index + ".Position=" + vehicle.mPos.x + "," + (- vehicle.mPos.z));
				}
			}

			strWriter.WriteLine("[Weather Data]");
			if (connected) {
				strWriter.Write("Temperature="); strWriter.WriteLine(scoring.mScoringInfo.mAmbientTemp);

				string theWeather = GetWeather(scoring.mScoringInfo.mDarkCloud, scoring.mScoringInfo.mRaining);

				strWriter.Write("Weather="); strWriter.WriteLine(theWeather);
				strWriter.Write("Weather10Min="); strWriter.WriteLine(theWeather);
				strWriter.Write("Weather30Min="); strWriter.WriteLine(theWeather);
			}

			strWriter.WriteLine("[Test Data]");
			if (connected) {
				strWriter.Write("Category="); strWriter.Write(pitInfo.mPitMenu.mCategoryIndex);
				strWriter.Write(" -> "); strWriter.WriteLine(GetStringFromBytes(pitInfo.mPitMenu.mCategoryName));
				strWriter.Write("Choices="); strWriter.Write(pitInfo.mPitMenu.mChoiceIndex);
				strWriter.Write(" -> "); strWriter.WriteLine(GetStringFromBytes(pitInfo.mPitMenu.mChoiceString));
				strWriter.Write("NumChoices="); strWriter.WriteLine(pitInfo.mPitMenu.mNumChoices);
			}

			return strWriter.ToString();
		}

        private long Normalize(long value) {
			return (value < 0) ? 0 : value;
		}

		private double Normalize(double value) {
			return (value < 0) ? 0 : value;
		}

        double VehicleSpeed(ref rF2VehicleScoring vehicle)
        {
            rF2Vec3 localVel = vehicle.mLocalVel;

            return Math.Sqrt(localVel.x * localVel.x + localVel.y * localVel.y + localVel.z * localVel.z) * 3.6;
        }

		private long GetRemainingLaps(ref rF2VehicleScoring playerScoring) {
			if (playerScoring.mTotalLaps < 1)
				return 0;

			if (scoring.mScoringInfo.mEndET <= 0.0) {
				return scoring.mScoringInfo.mMaxLaps - playerScoring.mTotalLaps;
			}
			else {
				if (playerScoring.mLastLapTime > 0)
					return (long)Math.Round(GetRemainingTime(ref playerScoring) / (Normalize(playerScoring.mLastLapTime) * 1000)) + 1;
				else if (playerScoring.mEstimatedLapTime > 0)
                    return (long)Math.Round(GetRemainingTime(ref playerScoring) / (Normalize(playerScoring.mEstimatedLapTime) * 1000)) + 1;
                else
					return 1;
			}
		}

		private long GetRemainingTime(ref rF2VehicleScoring playerScoring) {
			if (playerScoring.mTotalLaps < 1)
				return 0;

			if (scoring.mScoringInfo.mEndET > 0.0)
			{
				/*
				long time = (long)((scoring.mScoringInfo.mEndET - (Normalize(playerScoring.mLastLapTime) * playerScoring.mTotalLaps)) * 1000);

				if (time > 0)
					return time;
				else
					return 0;
				*/

				return (long)Math.Max(0, scoring.mScoringInfo.mEndET - scoring.mScoringInfo.mCurrentET) * 1000;
			}
			else
			{
				if (playerScoring.mLastLapTime > 0)
                    return (long)(GetRemainingLaps(ref playerScoring) * playerScoring.mLastLapTime * 1000);
				else if (playerScoring.mEstimatedLapTime > 0)
                    return (long)(GetRemainingLaps(ref playerScoring) * playerScoring.mEstimatedLapTime * 1000);
                else
                    return (long)(GetRemainingLaps(ref playerScoring) * playerScoring.mBestLapTime * 1000);
            }
		}

		private static string GetWeather(double cloudLevel, double rainLevel) {
			if (rainLevel == 0.0)
				return "Dry";
			else if (rainLevel <= 0.1)
				return (cloudLevel < 0.5) ? "Drizzle" : "LightRain";
			else if (rainLevel <= 0.3)
				return (cloudLevel > 0.5) ? "MediumRain" : "LightRain";
			else if (rainLevel <= 0.8)
				return (cloudLevel > 0.8) ? "HeavyRain" : "MediumRain";
			else
				return (cloudLevel > 0.8) ? "ThunderStorm" : "HeavyRain";
		}

		private static double GetCelcius(double kelvin) {
			return kelvin - 273.15;
		}

		private static double GetPsi(double kPa) {
			return kPa / 6.895;
		}

		private static double GetKpa(double psi) {
			return psi * 6.895;
		}

		private int GetFuel(string fuelChoice)
		{
			int fuel = 0;

			// We expect the fuel choice to be in the format "+<value>" or "+<value>/<value>"
			if (!string.IsNullOrEmpty(fuelChoice) && fuelChoice[0] == '+')
			{
				var parts = fuelChoice.Substring(1).Split('/');
				int.TryParse(parts[0], out fuel);
			}

			return fuel;
		}

		private static string GetStringFromBytes(byte[] bytes) {
			if (bytes == null)
				return "";

			var nullIdx = Array.IndexOf(bytes, (byte)0);

			return nullIdx >= 0 ? Encoding.UTF8.GetString(bytes, 0, nullIdx) : Encoding.UTF8.GetString(bytes);
		}

        static rF2VehicleScoring noPlayer = new rF2VehicleScoring();

        public static ref rF2VehicleScoring GetPlayerScoring(ref rF2Scoring scoring) {
			for (int i = 0; i < scoring.mScoringInfo.mNumVehicles; ++i) {
				if (scoring.mVehicles[i].mIsPlayer == 1)
                    return ref scoring.mVehicles[i];
            }

			return ref noPlayer;
		}

        static rF2VehicleTelemetry noTelemetry = new rF2VehicleTelemetry();

        public static ref rF2VehicleTelemetry GetPlayerTelemetry(int id, ref rF2Telemetry telemetry)
        {
            for (int i = 0; i < telemetry.mNumVehicles; ++i)
            {
                if (telemetry.mVehicles[i].mID == id)
                    return ref telemetry.mVehicles[i];
            }

            return ref noTelemetry;
        }

        private void Connect() {
			if (!this.connected) {
				try {
					// Extended buffer is the last one constructed, so it is an indicator RF2SM is ready.
					this.extendedBuffer.Connect();

					this.telemetryBuffer.Connect();
					this.scoringBuffer.Connect();
					this.rulesBuffer.Connect();
					this.forceFeedbackBuffer.Connect();
					this.graphicsBuffer.Connect();
					this.pitInfoBuffer.Connect();
					this.weatherBuffer.Connect();

					this.hwControlBuffer.Connect();
					this.hwControlBuffer.GetMappedData(ref this.hwControl);
					this.hwControl.mLayoutVersion = rFactor2Constants.MM_HWCONTROL_LAYOUT_VERSION;

					this.weatherControlBuffer.Connect();
					this.weatherControlBuffer.GetMappedData(ref this.weatherControl);
					this.weatherControl.mLayoutVersion = rFactor2Constants.MM_WEATHER_CONTROL_LAYOUT_VERSION;

					this.rulesControlBuffer.Connect();
					this.rulesControlBuffer.GetMappedData(ref this.rulesControl);
					this.rulesControl.mLayoutVersion = rFactor2Constants.MM_RULES_CONTROL_LAYOUT_VERSION;

					this.pluginControlBuffer.Connect();
					this.pluginControlBuffer.GetMappedData(ref this.pluginControl);
					this.pluginControl.mLayoutVersion = rFactor2Constants.MM_PLUGIN_CONTROL_LAYOUT_VERSION;

					// Scoring cannot be enabled on demand.
					this.pluginControl.mRequestEnableBuffersMask = /*(int)SubscribedBuffer.Scoring | */(int)SubscribedBuffer.Telemetry | (int)SubscribedBuffer.Rules
					| (int)SubscribedBuffer.ForceFeedback | (int)SubscribedBuffer.Graphics | (int)SubscribedBuffer.Weather | (int)SubscribedBuffer.PitInfo;
					this.pluginControl.mRequestHWControlInput = 1;
					this.pluginControl.mRequestRulesControlInput = 1;
					this.pluginControl.mRequestWeatherControlInput = 1;
					this.pluginControl.mVersionUpdateBegin = this.pluginControl.mVersionUpdateEnd = this.pluginControl.mVersionUpdateBegin + 1;
					this.pluginControlBuffer.PutMappedData(ref this.pluginControl);

					this.connected = true;
				}
				catch (Exception) {
					this.Disconnect();
				}
			}
		}

		private void Disconnect() {
			this.extendedBuffer.Disconnect();
			this.scoringBuffer.Disconnect();
			this.rulesBuffer.Disconnect();
			this.telemetryBuffer.Disconnect();
			this.forceFeedbackBuffer.Disconnect();
			this.pitInfoBuffer.Disconnect();
			this.weatherBuffer.Disconnect();
			this.graphicsBuffer.Disconnect();

			this.hwControlBuffer.Disconnect();
			this.weatherControlBuffer.Disconnect();
			this.rulesControlBuffer.Disconnect();
			this.pluginControlBuffer.Disconnect();

			this.connected = false;
		}

		private void SendPitMenuCmd(byte[] commandStr, double fRetVal) {
			if (commandStr != null) {
				this.hwControl.mVersionUpdateBegin = this.hwControl.mVersionUpdateEnd = this.hwControl.mVersionUpdateBegin + 1;

				this.hwControl.mControlName = new byte[rFactor2Constants.MAX_HWCONTROL_NAME_LEN];
				for (int i = 0; i < commandStr.Length; ++i)
					this.hwControl.mControlName[i] = commandStr[i];

				this.hwControl.mfRetVal = fRetVal;

				this.hwControlBuffer.PutMappedData(ref this.hwControl);
			}
        }

        private void ExecuteSetRefuelCommand(string fuelArgument)
        {
            Console.Write("Adjusting Refuel: "); Console.WriteLine(fuelArgument);

            int targetFuel = Int16.Parse(fuelArgument);

            if (!SelectPitstopCategory("FUEL:"))
                return;

            int currentFuel = GetFuel(GetStringFromBytes(pitInfo.mPitMenu.mChoiceString));

            if (currentFuel < targetFuel)
            {
                while (pitInfo.mPitMenu.mChoiceIndex < pitInfo.mPitMenu.mNumChoices)
                {
                    SendPitstopCommand("+");

                    pitInfoBuffer.GetMappedData(ref pitInfo);

                    currentFuel = GetFuel(GetStringFromBytes(pitInfo.mPitMenu.mChoiceString));

                    if (currentFuel >= targetFuel)
                        break;
                }
            }
            else if (currentFuel > targetFuel)
                while (pitInfo.mPitMenu.mChoiceIndex > 0)
                {
                    SendPitstopCommand("-");

                    pitInfoBuffer.GetMappedData(ref pitInfo);

                    currentFuel = GetFuel(GetStringFromBytes(pitInfo.mPitMenu.mChoiceString));

                    if (currentFuel == targetFuel)
                        break;
                    else if (currentFuel < targetFuel)
                    {
                        SendPitstopCommand("+");

                        pitInfoBuffer.GetMappedData(ref pitInfo);
                    }
                }
        }

        private void ExecuteChangeRefuelCommand(char action, string stepsArgument) {
			if (!SelectPitstopCategory("FUEL:"))
				return;

			SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
		}

		private void ExecuteSetTyreCompoundFrontCommand(string tyreCompound)
		{
			if (tyreCompound == "None")
			{
				Console.WriteLine("Adjusting Front Tyre Compound: No Change");

				tyreCompound = "No Change";
			}
			else
			{
				Console.Write("Adjusting Front Tyre Compound: ");
				Console.WriteLine(tyreCompound);
			}

			bool selectAxleTyreCompound(string category)
			{
				if (SelectPitstopCategory(category))
				{
					SelectPitstopOption(tyreCompound, "+");

					return true;
				}
				else
					return false;
			}

			if (!selectAxleTyreCompound("F TIRES:"))
			{
				selectAxleTyreCompound("FL TIRE:");
				selectAxleTyreCompound("FR TIRE:");
			}
		}

		private void ExecuteSetTyreCompoundRearCommand(string tyreCompound) {
			if (tyreCompound == "None") {
				Console.WriteLine("Adjusting Rear Tyre Compound: No Change");

				tyreCompound = "No Change";
			}
			else {
				Console.Write("Adjusting Rear Tyre Compound: ");
				Console.WriteLine(tyreCompound);
            }

            bool selectAxleTyreCompound(string category)
            {
                if (SelectPitstopCategory(category))
                {
                    SelectPitstopOption(tyreCompound, "+");

                    return true;
                }
                else
                    return false;
            }

            if (!selectAxleTyreCompound("R TIRES:"))
            {
                selectAxleTyreCompound("RL TIRE:");
                selectAxleTyreCompound("RR TIRE:");
            }
        }

		private void ExecuteSetTyreCompoundCommand(string tyreCompound) {
			ExecuteSetTyreCompoundFrontCommand(tyreCompound);
			ExecuteSetTyreCompoundRearCommand(tyreCompound);
		}
		
		private void ExecuteChangeTyreCompoundFrontCommand(char action, string stepsArgument) {
			if (SelectPitstopCategory("F TIRES:"))
				SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
			else if (SelectPitstopCategory("FL TIRE:"))
			{
				SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));

				if (SelectPitstopCategory("FR TIRE:"))
					SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
			}
        }
		
		private void ExecuteChangeTyreCompoundRearCommand(char action, string stepsArgument) {
			if (SelectPitstopCategory("R TIRES:"))
				SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
			else if (SelectPitstopCategory("RL TIRE:"))
            {
                SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));

                if (SelectPitstopCategory("RR TIRE:"))
                    SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
            }
		}
		
		private void ExecuteChangeTyreCompoundCommand(char action, string stepsArgument) {
			ExecuteChangeTyreCompoundFrontCommand(action, stepsArgument);
			ExecuteChangeTyreCompoundRearCommand(action, stepsArgument);
		}

		private void ExecuteSetTyreSetCommand(string tyreSetArgument) {
			Console.Write("Adjusting Tyre Set: "); Console.WriteLine(tyreSetArgument[0]);
		}

		private void ExecuteChangeTyreSetCommand(char action, string stepsArgument) {
		}

		private void ExecuteSetTyrePressureCommand(string[] tyrePressureArgument) {
			void updatePressure(string category, string position, double targetPressure) {
				targetPressure = GetKpa(targetPressure);

				Console.Write("Adjusting Tyre Pressure "); Console.Write(position); Console.Write(": ");
				Console.WriteLine(targetPressure);

				if (!SelectPitstopCategory(category))
					return;

				string currentPressure = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

				if (currentPressure.Contains(" "))
					currentPressure = currentPressure.Split(' ')[0];

				int deltaPressure = (int)targetPressure - Int16.Parse(currentPressure);

				if (deltaPressure > 0)
					SendPitstopCommand(new string('+', deltaPressure));
				else
					SendPitstopCommand(new string('-', Math.Abs(deltaPressure)));
			}

			updatePressure("FL PRESS:", "FL", Double.Parse(tyrePressureArgument[0]));
			updatePressure("FR PRESS:", "FR", Double.Parse(tyrePressureArgument[1]));
			updatePressure("RL PRESS:", "RL", Double.Parse(tyrePressureArgument[2]));
			updatePressure("RR PRESS:", "RR", Double.Parse(tyrePressureArgument[3]));
		}
		
		private void ExecuteChangeTyrePressureCommand(char action, string[] stepsArgument) {
			void updatePressure(string category, double pressureIncrement) {
				if (pressureIncrement != 0.0) {
					if (!SelectPitstopCategory(category))
						return;

					SendPitstopCommand(new string(action, Math.Max(1, (int)Math.Round(GetKpa(pressureIncrement)))));
				}
			}
			
			updatePressure("FL PRESS:", Double.Parse(stepsArgument[0]));
			updatePressure("FR PRESS:", Double.Parse(stepsArgument[1]));
			updatePressure("RL PRESS:", Double.Parse(stepsArgument[2]));
			updatePressure("RR PRESS:", Double.Parse(stepsArgument[3]));
		}

		private void ExecuteSetRepairCommand(string repairType) {
			Console.Write("Adjusting Repair: ");

			string option = "Not";

			switch (repairType) {
				case "Bodywork":
					Console.WriteLine("Bodywork");

					option = "Body";
					break;
				case "Suspension":
					Console.WriteLine("Suspension");

					option = "Suspension";
					break;
				case "Both":
					Console.WriteLine("Bodywork & Suspension");

					option = "All";
					break;
				case "Nothing":
					Console.WriteLine("Nothing");

					option = "Not";
					break;
			}

			if (SelectPitstopCategory("DAMAGE:"))
				SelectPitstopOption(option, "+");
		}
		
		private void ExecuteChangeRepairCommand(char action, string stepsArgument) {
			if (!SelectPitstopCategory("DAMAGE:"))
				return;

			SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
		}
		
		private void ExecuteChangeDriverCommand(char action, string stepsArgument) {
			if (!SelectPitstopCategory("DRIVER:"))
				return;

			SendPitstopCommand(new string(action, (int)Double.Parse(stepsArgument)));
		}

		public void ExecutePitstopSetCommand(string command, string[] arguments) {
			if (!this.connected || this.extended.mHWControlInputEnabled == 0)
				return;

			switch (command) {
				case "Refuel":
					ExecuteSetRefuelCommand(arguments[0]);
					break;
				case "Tyre Compound":
					ExecuteSetTyreCompoundCommand(arguments[0]);
					break;
				case "Tyre Compound Front":
					ExecuteSetTyreCompoundFrontCommand(arguments[0]);
					break;
				case "Tyre Compound Rear":
					ExecuteSetTyreCompoundRearCommand(arguments[0]);
					break;
				case "Tyre Set":
					ExecuteSetTyreSetCommand(arguments[0]);
					break;
				case "Tyre Pressure":
					ExecuteSetTyrePressureCommand(arguments);
					break;
				case "Repair":
					ExecuteSetRepairCommand(arguments[0]);
					break;
			}
		}

		public void ExecutePitstopChangeCommand(string command, string direction, string[] arguments) {
			if (!this.connected || this.extended.mHWControlInputEnabled == 0)
				return;
			
			char action = (direction == "Increase" ? '+' : '-');
			
			switch (command) {
				case "Refuel":
					ExecuteChangeRefuelCommand(action, arguments[0]);
					break;
				case "Tyre Compound":
					ExecuteChangeTyreCompoundCommand(action, arguments[0]);
					break;
				case "Tyre Compound Front":
					ExecuteChangeTyreCompoundFrontCommand(action, arguments[0]);
					break;
				case "Tyre Compound Rear":
					ExecuteChangeTyreCompoundRearCommand(action, arguments[0]);
					break;
				case "Tyre Pressure":
					ExecuteChangeTyrePressureCommand(action, arguments);
					break;
				case "Driver":
					ExecuteChangeDriverCommand(action, arguments[0]);
					break;
				case "Repair":
					ExecuteChangeRepairCommand(action, arguments[0]);
					break;
			}
		}
		
		private bool SelectPitstopOption(string option, string direction) {
			int rounds = 40;
			int tries = 3;

			pitInfoBuffer.GetMappedData(ref pitInfo);

			string start = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);
            string name = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

			while (!option.Contains(name) && !name.Contains(option)) {
				if (--rounds <= 0)
					return false;
				
				SendPitstopCommand(direction);

				pitInfoBuffer.GetMappedData(ref pitInfo);

				name = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

                if ((name == start) && (--tries <= 0)) {
					// Console.Write("Not found: "); Console.WriteLine(category);

					return false;
				}
			}
			
			return true;
		}

		private bool SelectPitstopCategory(string category) {
			int rounds = 20;
			int tries = 3;

			pitInfoBuffer.GetMappedData(ref pitInfo);

			string start = GetStringFromBytes(pitInfo.mPitMenu.mCategoryName);
            string name = GetStringFromBytes(pitInfo.mPitMenu.mCategoryName);

            while (!category.Contains(name) && !name.Contains(category)) {
				if (--rounds <= 0)
					return false;
				
				SendPitstopCommand("D");

				pitInfoBuffer.GetMappedData(ref pitInfo);

				name = GetStringFromBytes(pitInfo.mPitMenu.mCategoryName);

                if ((name == start) && (--tries <= 0)) {
					// Console.Write("Not found: "); Console.WriteLine(category);

					return false;
				}
			}

			return true;
        }

        private DateTime nextKeyHandlingTime = DateTime.MinValue;

		private void SendPitstopCommand(string command) {
			var now = DateTime.Now;
			if (now < this.nextKeyHandlingTime)
				Thread.Sleep(200);

			for (int i = 0; i < command.Length; i++) {
				byte[] commandStr = null;
				var fRetVal = 1.0;

				if (command[i] == '+')
					commandStr = Encoding.Default.GetBytes("PitMenuIncrementValue");
				else if (command[i] == '-')
					commandStr = Encoding.Default.GetBytes("PitMenuDecrementValue");
				else if (command[i] == 'U')
					commandStr = Encoding.Default.GetBytes("PitMenuUp");
				else if (command[i] == 'D')
					commandStr = Encoding.Default.GetBytes("PitMenuDown");

				this.SendPitMenuCmd(commandStr, fRetVal);

				Thread.Sleep(100);
			}

			this.nextKeyHandlingTime = now + TimeSpan.FromMilliseconds(200);
		}

		public string ReadSetup() {
            StringWriter strWriter = new StringWriter();

            ref rF2VehicleScoring playerScoring = ref GetPlayerScoring(ref scoring);
            ref rF2VehicleTelemetry playerTelemetry = ref GetPlayerTelemetry(playerScoring.mID, ref telemetry);

            strWriter.WriteLine("[Setup Data]");

			if (connected)
			{
				if (SelectPitstopCategory("FUEL:"))
				{
					strWriter.Write("FuelAmount=");
					strWriter.WriteLine(GetFuel(GetStringFromBytes(pitInfo.mPitMenu.mChoiceString)));
				}

                strWriter.Write("FuelRemaining="); strWriter.WriteLine(playerTelemetry.mFuel);

                if (SelectPitstopCategory("F TIRES:") || SelectPitstopCategory("FL TIRE:"))
				{
					string compound = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

					if (compound != "No Change")
					{
						strWriter.WriteLine("TyreCompoundRaw=" + compound);
						strWriter.WriteLine("TyreCompoundRawFront=" + compound);
					}
					else
					{
						strWriter.WriteLine("TyreCompoundRaw=false");
						strWriter.WriteLine("TyreCompoundRawFront=false");
					}
				}

				if (SelectPitstopCategory("R TIRES:") || SelectPitstopCategory("RL TIRE:"))
				{
					string compound = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

					if (compound != "No Change")
						strWriter.WriteLine("TyreCompoundRawRear=" + compound);
					else
						strWriter.WriteLine("TyreCompoundRawRear=false");
				}

				void writePressure(string category, string key)
				{
					if (SelectPitstopCategory(category))
					{
						string currentPressure = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

						if (currentPressure.Contains(" "))
							currentPressure = currentPressure.Split(' ')[0];

						if (currentPressure != "")
						{
							strWriter.Write(key); strWriter.Write("="); strWriter.WriteLine(GetPsi(Int16.Parse(currentPressure)));
						}
					}
				}

				writePressure("FL PRESS:", "TyrePressureFL");
				writePressure("FR PRESS:", "TyrePressureFR");
				writePressure("RL PRESS:", "TyrePressureRL");
				writePressure("RR PRESS:", "TyrePressureRR");

				if (SelectPitstopCategory("DAMAGE:"))
				{
					string option = GetStringFromBytes(pitInfo.mPitMenu.mChoiceString);

					if (option.Contains("All"))
					{
						strWriter.WriteLine("RepairSupension=true");
						strWriter.WriteLine("RepairBodywork=true");
					}
					else if (option.Contains("Bodywork"))
					{
						strWriter.WriteLine("RepairSupension=false");
						strWriter.WriteLine("RepairBodywork=true");
					}
					else if (option.Contains("Suspension"))
					{
						strWriter.WriteLine("RepairSupension=true");
						strWriter.WriteLine("RepairBodywork=false");
					}
					else
					{
						strWriter.WriteLine("RepairSupension=false");
						strWriter.WriteLine("RepairBodywork=false");
					}
				}
			}

			return strWriter.ToString();
		}
    }
}
