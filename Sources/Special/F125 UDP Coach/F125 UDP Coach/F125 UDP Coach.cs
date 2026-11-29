using F125UDPProtocol;
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using static System.Windows.Forms.VisualStyles.VisualStyleElement.TextBox;

namespace F125UDPCoach {
    public class UDPCoach
    {
        private F125UDPReceiver.F125UDPReceiver receiver;
		
        bool connected = false;
        string host;
        int port;
        bool useMultiCast;

        public UDPCoach(string host = "127.0.0.1", int port = 20777, bool useMultiCast = false) {
            this.host = host;
            this.port = port;
            this.useMultiCast = useMultiCast;

            if (!this.connected)
                this.Connect();
        }

        private bool HasData()
        {
            if (receiver == null || receiver.GetSessionData() == null
                                 || receiver.GetLapData() == null
                                 || receiver.GetMotionData() == null
                                 || receiver.GetMotionExData() == null)
                return false;
				
            return true;
        }

        private void Connect() {
            if (!this.connected) {
                try {
                    if (receiver != null)
                        receiver.Stop();

                    receiver = new F125UDPReceiver.F125UDPReceiver(port, host, useMultiCast);

                    bool started = receiver.Start();

                    if (started)
                    {
                        started = false;

                        for (int i = 0; i <= 3 && !started; i++)
                            if (receiver.HasReceivedData())
                                started = true;
                            else
                                Thread.Sleep(200);

						/*	
						if (started)
							for (int i = 0; i < 15; i++)
								if (HasData())
									break;
								else
									Thread.Sleep(100);
                        */
					}

                    if (!started)
                        receiver = null;
                    else
                        this.connected = true;
                }
                catch (Exception) {
                    this.Disconnect();
                }
            }
        }

        private void Disconnect() {
            receiver?.Stop();
            receiver = null;

            this.connected = false;
        }

        const int WM_COPYDATA = 0x004A;

        public struct COPYDATASTRUCT
        {
            public IntPtr dwData;
            public int cbData;
            [MarshalAs(UnmanagedType.LPStr)]
            public string lpData;
        }

        [DllImport("user32.dll")]
        public static extern int FindWindowEx(int hwndParent, int hwndChildAfter, string lpszClass, string lpszWindow);

        [DllImport("user32.dll")]
        public static extern int SendMessage(int hWnd, int uMsg, int wParam, ref COPYDATASTRUCT lParam);

        public int SendStringMessage(int hWnd, int wParam, string msg)
        {
            int result = 0;

            if (hWnd > 0)
            {
                byte[] sarr = System.Text.Encoding.Default.GetBytes(msg);
                int len = sarr.Length;
                COPYDATASTRUCT cds;

                cds.dwData = (IntPtr)(256 * 'D' + 'C');
                cds.lpData = msg;
                cds.cbData = len + 1;

                result = SendMessage(hWnd, WM_COPYDATA, wParam, ref cds);
            }

            return result;
        }

        void SendTriggerMessage(string message)
        {
            int winHandle = FindWindowEx(0, 0, null, "Driving Coach.exe");

            if (winHandle == 0)
                winHandle = FindWindowEx(0, 0, null, "Driving Coach.ahk");

            if (winHandle != 0)
                SendStringMessage(winHandle, 0, "Driving Coach:" + message);
        }

        void SendAnalyzerMessage(string message)
        {
            int winHandle = FindWindowEx(0, 0, null, "Setup Workbench.exe");

            if (winHandle == 0)
                winHandle = FindWindowEx(0, 0, null, "Setup Workbench.ahk");

            if (winHandle != 0)
                SendStringMessage(winHandle, 0, "Analyzer:" + message);
        }

        double vectorLength(double x, double y)
        {
            return Math.Sqrt((x * x) + (y * y));
        }

        void playSound(string wavFile, bool wait = true) {
			string device = (audioDevice != "") ? ("\"" + audioDevice + "\"") : "";
			
            try
            {
                ProcessStartInfo startInfo = new ProcessStartInfo
                {
                    FileName = player,
                    WorkingDirectory = workingDirectory,
                    Arguments = $"\"{wavFile}\" -t waveaudio {device} vol {volume}",
                    UseShellExecute = false,
                    RedirectStandardOutput = false,
                    RedirectStandardError = false,
                    CreateNoWindow = true
                };

                using (Process process = new Process())
                {
                    process.StartInfo = startInfo;

                    process.Start();

                    if (wait)
                        process.WaitForExit();
                }
            }
            catch (Exception ex)
            {
                return;
            }
        }

        public class MovingAverage
        {
            private readonly double[] Window;
            private int Head;
            private int Count;
            private double Sum;

            public MovingAverage(int period)
            {
                if (period <= 0)
                    throw new ArgumentException("Period must be greater than zero.", nameof(period));

                Window = new double[period];

                Head = 0;
                Count = 0;
                Sum = 0;
            }

            public double Add(double newValue)
            {
                if (Count == Window.Length)
                    Sum -= Window[Head];

                Window[Head] = newValue;

                Sum += newValue;
                Head = (Head + 1) % Window.Length;

                if (Count < Window.Length)
                    Count++;

                return Sum / Count;
            }
        }

        class SuspensionDeflections
        {
            public readonly int CompletedLaps;
            public readonly long TimeMS;

            public readonly double FrontLeft;
            public readonly double FrontRight;
            public readonly double RearLeft;
            public readonly double RearRight;

            public SuspensionDeflections(int completedLaps, double suspensionDeflectionFL, double suspensionDeflectionFR,
                                                            double suspensionDeflectionRL, double suspensionDeflectionRR)
            {
                TimeMS = Environment.TickCount;

                CompletedLaps = completedLaps;

                FrontLeft = suspensionDeflectionFL * 1000;
                FrontRight = suspensionDeflectionFR * 1000;
                RearLeft = suspensionDeflectionRL * 1000;
                RearRight = suspensionDeflectionRR * 1000;
            }
        }

        class SuspensionBottomOuts
        {
            public int CompletedLaps;

            public string Severity
            {
                get { return GetSeverity(PeakAcceleration); }
            }

            public string Axle;

            /// <summary>
            /// Start time of the event (milliseconds from data start)
            /// </summary>
            public long StartTimeMs { get; set; }

            /// <summary>
            /// End time of the event (milliseconds from data start)
            /// </summary>
            public long EndTimeMs { get; set; }

            /// <summary>
            /// Duration of the event in milliseconds
            /// </summary>
            public long DurationMs => EndTimeMs - StartTimeMs;

            /// <summary>
            /// Peak acceleration during the event
            /// </summary>
            public double PeakAcceleration { get; set; }

            /// <summary>
            /// Average acceleration during the event
            /// </summary>
            public double AvgAcceleration { get; set; }

            /// <summary>
            /// Impulse (integral of acceleration over time)
            /// </summary>
            public double Impulse { get; set; }

            public SuspensionBottomOuts(int completedLaps, double acceleration, string axle)
            {
                CompletedLaps = completedLaps;
                PeakAcceleration = acceleration;
                Axle = axle;
            }

            string GetSeverity(double acceleration)
            {
                double gForce = Math.Abs(acceleration);

                if (gForce > UDPCoach.heavyBottomOutThreshold)
                    return "Heavy";
                else if (gForce > UDPCoach.mediumBottomOutThreshold)
                    return "Medium";
                else
                    return "Light";
            }
        }

        class CornerDynamics
        {
            public double Speed;
            public double Usos;
            public int CompletedLaps;
            public int Phase;

            public CornerDynamics(double speed, double usos, int completedLaps, int phase)
            {
                Speed = speed;
                Usos = usos;
                CompletedLaps = completedLaps;
                Phase = phase;
            }
        }

        double vehicleSpeed(PacketMotionData motion, int carIndex)
        {
            var cm = motion.CarMotion[carIndex];

            return Math.Sqrt(cm.WorldVelocityX * cm.WorldVelocityX +
                             cm.WorldVelocityY * cm.WorldVelocityY +
                             cm.WorldVelocityZ * cm.WorldVelocityZ) * 3.6;
        }

        const int MAXVALUES = 6;
        const double PI = 3.14159265;

        // F1 car wheelbase approximately 3.6 metres
        const double F1WheelbaseMeter = 3.6;

        List<float> recentFrontWheelAngles = new List<float>();
        List<float> recentGLongs = new List<float>();
        List<float> recentIdealAngVels = new List<float>();
        List<float> recentRealAngVels = new List<float>();

        void pushValue(List<float> values, float value)
        {
            values.Add(value);

            if ((int)values.Count > MAXVALUES)
                values.RemoveAt(0);
        }

        float averageValue(List<float> values, ref int num)
        {
            float sum = 0.0f;

            foreach (float value in values)
                sum += value;

            num = values.Count;

            return (num > 0) ? sum / num : 0.0f;
        }

        float smoothValue(List<float> values, float value)
        {
            int ignore = 0;

            if (false) {
                pushValue(values, value);

                return averageValue(values, ref ignore);
            }
            else
                return value;
        }

        List<CornerDynamics> cornerDynamicsList = new List<CornerDynamics>();
        List<SuspensionDeflections> suspensionDeflectionsList = new List<SuspensionDeflections>();

        string dataFile = "";
        int understeerLightThreshold = 12;
        int understeerMediumThreshold = 20;
        int understeerHeavyThreshold = 35;
        int oversteerLightThreshold = 2;
        int oversteerMediumThreshold = -6;
        int oversteerHeavyThreshold = -10;
        int lowspeedThreshold = 100;

		static int lightBottomOutThreshold = 5;
		static int mediumBottomOutThreshold = 10;
		static int heavyBottomOutThreshold = 15;
        float releaseThreshold = 0.2f;
		int bottomOutDuration = 30;
		int bottomOutGap = 100;
		int samplerMinSamples = 2;
		int deflectionMovingAverage = 5;
		int accelerationMovingAverage = 2;

        int lastCompletedLaps = 0;
        float lastSpeed = 0.0f;

        bool calibrate = false;
        long lastSound = 0;

        bool triggerUSOSBeep(string soundsDirectory, string audioDevice, double usos)
        {
            string wavFile;

            if (usos < oversteerHeavyThreshold)
                wavFile = soundsDirectory + "\\Oversteer Heavy.wav";
            else if (usos < oversteerMediumThreshold)
                wavFile = soundsDirectory + "\\Oversteer Medium.wav";
            else if (usos < oversteerLightThreshold)
                wavFile = soundsDirectory + "\\Oversteer Light.wav";
            else if (usos > understeerHeavyThreshold)
                wavFile = soundsDirectory + "\\Understeer Heavy.wav";
            else if (usos > understeerMediumThreshold)
                wavFile = soundsDirectory + "\\Understeer Medium.wav";
            else if (usos > understeerLightThreshold)
                wavFile = soundsDirectory + "\\Understeer Light.wav";
            else
                return false;

            if ((wavFile != "") && (!string.Equals(audioDevice, "null", StringComparison.OrdinalIgnoreCase)))
				if ((audioDevice != "") || (volume != 1.0f))
                {
                    if (player != "")
                        playSound(wavFile, false);
                    else
                        SendAnalyzerMessage("acousticFeedback:" + wavFile);
                }
                else
                {
                    if (lastPlayer != null) {
                        lastPlayer.Stop();

                        lastPlayer.Dispose();
                    }

                    lastPlayer = new System.Media.SoundPlayer(wavFile);

                    lastPlayer.Play();
                }

            return true;
        }

        bool collectTelemetry(PacketMotionData motion, PacketMotionExData motionEx,
                              PacketLapData lapData, int playerIdx,
                              string soundsDirectory, string audioDevice)
        {
            if (motion == null || motionEx == null || lapData == null)
                return true;

            var playerLap = lapData.LapDataArr[playerIdx];

            // Skip while in pits
            if (playerLap.PitStatus != 0)
                return true;

            int completedLaps = Math.Max(0, playerLap.CurrentLapNum - 1);
            // F1 25 provides the front wheel angle directly in radians (MotionExData)
            float frontWheelAngle = smoothValue(recentFrontWheelAngles, motionEx.FrontWheelsAngle);
            float speed = (float)vehicleSpeed(motion, playerIdx);
            float acceleration = (float)speed - lastSpeed;

            if (speed > 60)
                suspensionDeflectionsList.Add(new SuspensionDeflections(completedLaps,
                                                                        motionEx.SuspensionPosition[2] * 0.00025,
                                                                        motionEx.SuspensionPosition[3] * 0.00025,
                                                                        motionEx.SuspensionPosition[0] * 0.00025,
                                                                        motionEx.SuspensionPosition[1] * 0.00025));

            lastSpeed = speed;

            pushValue(recentGLongs, acceleration);

            // F1 25 provides real angular velocity around Y axis (yaw) directly
            double angularVelocity = smoothValue(recentRealAngVels, motionEx.AngularVelocityY);

            // Compute ideal angular velocity using bicycle model:
            //   idealAngVel = v / R = v * frontWheelAngle / wheelbase  (small-angle approx)
            // Full computation via radius/perimeter for consistency with PMR approach:
            double steerAngleRadians = (double)frontWheelAngle;
            double radius = F1WheelbaseMeter / steerAngleRadians;
            double perimeter = radius * PI * 2;
            double perimeterSpeed = lastSpeed / 3.6;
            double idealAngularVelocity = smoothValue(recentIdealAngVels, (float)(perimeterSpeed / perimeter * 2 * PI));

            // FrontWheelsAngle: positive = left turn, negative = right turn
            // AngularVelocityY: positive = CCW (left), negative = CW (right)
            // Minimum steering threshold: ~0.01 rad ≈ 0.6 degrees
            if (Math.Abs(frontWheelAngle) > 0.1 && lastSpeed > 60)
            {
                // Get the average recent GLong
                int numGLong = 0;
                float glongAverage = averageValue(recentGLongs, ref numGLong);

                int phase = 0;
                if (numGLong > 0)
                    if (glongAverage < -0.2)
                    {
                        // Braking
                        phase = -1;
                    }
                    else if (glongAverage > 0.1)
                    {
                        // Accelerating
                        phase = 1;
                    }

                CornerDynamics cd = new CornerDynamics(speed, 0, completedLaps, phase);

                if (Math.Abs(angularVelocity * 57.2958) > 0.1)
                {
                    double slip = Math.Abs(idealAngularVelocity - angularVelocity);

                    // Sign logic: FrontWheelsAngle < 0 = right turn (negative)
                    //   In a right turn, expected angularVelocity < 0 (clockwise)
                    //   If angularVelocity > 0 → car rotating opposite → oversteer
                    //   If angularVelocity < idealAngVel → more rotation than ideal → oversteer
                    // FrontWheelsAngle > 0 = left turn (positive)
                    //   In a left turn, expected angularVelocity > 0 (counter-clockwise)
                    //   If angularVelocity < 0 → car rotating opposite → oversteer
                    //   If angularVelocity > idealAngVel → more rotation than ideal → oversteer
                    if (frontWheelAngle < 0) {
                        // Right turn
                        if (angularVelocity > 0)
                        {
							if (calibrate)
								slip *= -1;
							else
								slip = (oversteerHeavyThreshold - 1) / 57.2989;
                        }
                        else if (angularVelocity < idealAngularVelocity)
                            slip *= -1;
                    }
                    else {
                        // Left turn
                        if (angularVelocity < 0)
                        {
                            if (calibrate)
								slip *= -1;
                            else
								slip = (oversteerHeavyThreshold - 1) / 57.2989;
                        }
                        else if (angularVelocity > idealAngularVelocity)
                            slip *= -1;
                    }

                    if (slip != 0)
                    {
                        cd.Usos = slip * 57.2989 * 1;

                        if ((soundsDirectory != "") && Environment.TickCount > (lastSound + 300))
                            if (triggerUSOSBeep(soundsDirectory, audioDevice, cd.Usos))
                                lastSound = Environment.TickCount;

                        if (false)
                        {
                            StreamWriter output = new StreamWriter(dataFile + ".trace", true);

                            output.Write(frontWheelAngle + "  ");
                            output.Write((frontWheelAngle * 57.2958) + "  ");
                            output.Write(steerAngleRadians + "  ");
                            output.Write(lastSpeed + "  ");
                            output.Write(idealAngularVelocity + "  ");
                            output.Write(angularVelocity + "  ");
                            output.Write(slip + "  ");
                            output.WriteLine(cd.Usos);

                            output.Close();

                            Thread.Sleep(200);
                        }
                    }
                    else
                        cd = null;
                }

                if (cd != null)
                    cornerDynamicsList.Add(cd);

                if (lastCompletedLaps != completedLaps) {
                    lastCompletedLaps = completedLaps;

                    while (cornerDynamicsList.Count > 0)
                        if (cornerDynamicsList[0].CompletedLaps < completedLaps - 1)
                            cornerDynamicsList.RemoveAt(0);
                        else
                            break;

                    while (suspensionDeflectionsList.Count > 0)
                        if (suspensionDeflectionsList[0].CompletedLaps < completedLaps - 1)
                            suspensionDeflectionsList.RemoveAt(0);
                        else
                            break;
                }
            }

            return true;
        }

        delegate double Deflection(SuspensionDeflections deflectsions);

        IEnumerable<SuspensionBottomOuts> createSuspensionIssues()
        {
            List<(double, double)> CalculateAccelerations(List<(long TimeMS, double Deflection)> deflections)
            {
                List<(double, double)> accelerations = new List<(double, double)>();
                MovingAverage Acceleration = new MovingAverage(accelerationMovingAverage);

                double CalculateAcceleration(long lastTime, double lastDeflection,
                                             long time, double deflection,
                                             long nextTime, double nextDeflection)
                {
                    long dt1 = (time - lastTime);
                    long dt2 = (nextTime - time);

                    if (dt1 <= 0 || dt2 <= 0)
                        return 0;

                    double term1 = (nextDeflection - deflection) / dt2;
                    double term2 = (deflection - lastDeflection) / dt1;

                    return 2.0 * (term1 - term2) / ((double)(dt1 + dt2) / 1000.0);
                }

                for (int i = 1; i < deflections.Count - 1; i++)
                    accelerations.Add((Acceleration.Add(CalculateAcceleration(deflections[i - 1].TimeMS,
                                                                              deflections[i - 1].Deflection,
                                                                              deflections[i].TimeMS,
                                                                              deflections[i].Deflection,
                                                                              deflections[i + 1].TimeMS,
                                                                              deflections[i + 1].Deflection)),
                                       deflections[i].Deflection));

                try
                {
                    accelerations.Add(accelerations[accelerations.Count - 1]);
                }
                catch { }

                try
                {
                    accelerations.Insert(0, accelerations[0]);
                }
                catch { }

                return accelerations;
            }

            List<(long TimeMS, double Deflection)> ExtractDeflections(List<SuspensionDeflections> deflections,
                                                                      Deflection Getter)
            {
                List<(long TimeMS, double Deflection)> smoothedDeflections = new List<(long TimeMS, double Deflection)>();
                MovingAverage Deflection = new MovingAverage(deflectionMovingAverage);

                foreach (var deflection in suspensionDeflectionsList)
                    smoothedDeflections.Add((deflection.TimeMS, Deflection.Add(Getter(deflection))));

                return smoothedDeflections;
            }

            List<SuspensionBottomOuts> CreateBottomOuts(string axle, List<(double, double)> leftAccelerations,
                                                                     List<(double, double)> rightAccelerations)
            {
				var events = new List<SuspensionBottomOuts>();

                // Use magnitude (absolute value) of acceleration for detection
                var combinedAccel = new double[leftAccelerations.Count];
                var leftDeflection = new double[leftAccelerations.Count];
                var rightDeflection = new double[rightAccelerations.Count];
                var leftAboveThreshold = new bool[leftAccelerations.Count];
                var rightAboveThreshold = new bool[rightAccelerations.Count];

                /// <summary>
                /// Calculates impulse (integral of acceleration) for an event
                /// </summary>
                double CalculateImpulse(long duration, List<double> accelerationValues)
                {
                    if (accelerationValues.Count == 0)
                        return 0f;

                    // Impulse = integral of acceleration over time
                    // Using trapezoidal rule for numerical integration
                    double impulse = 0f;

                    for (int i = 0; i < accelerationValues.Count - 1; i++)
                        // Trapezoidal rule: (a[i] + a[i+1]) / 2 * dt
                        impulse += (accelerationValues[i] + accelerationValues[i + 1]) / 2f * ((double)duration / 1000);

                    return impulse;
                }

                /// <summary>
                /// Merges bottoming out events that are too close together or part of the same peak
                /// </summary>
                List<SuspensionBottomOuts> MergeCloseEvents(List<SuspensionBottomOuts> allEvents)
                {
                    if (allEvents.Count <= 1)
                        return allEvents;

                    var merged = new List<SuspensionBottomOuts>();
                    var currentEvent = new SuspensionBottomOuts(allEvents[0].CompletedLaps, allEvents[0].PeakAcceleration, allEvents[0].Axle)
                    {
                        StartTimeMs = allEvents[0].StartTimeMs,
                        EndTimeMs = allEvents[0].EndTimeMs,
                        AvgAcceleration = allEvents[0].AvgAcceleration,
                        Impulse = allEvents[0].Impulse
                    };

                    for (int i = 1; i < allEvents.Count; i++)
                    {
                        long gap = allEvents[i].StartTimeMs - currentEvent.EndTimeMs;

                        if (gap < bottomOutGap)
                        {
                            // Merge events that are close together
                            currentEvent.EndTimeMs = allEvents[i].EndTimeMs;
                            currentEvent.PeakAcceleration = Math.Max(currentEvent.PeakAcceleration,
                                                                     allEvents[i].PeakAcceleration);
                            currentEvent.Impulse += allEvents[i].Impulse;

                            // Recalculate average (approximate)
                            currentEvent.AvgAcceleration =
                                (currentEvent.AvgAcceleration + allEvents[i].AvgAcceleration) / 2f;
                        }
                        else
                        {
                            // Add current event and start new one
                            merged.Add(currentEvent);

                            currentEvent = new SuspensionBottomOuts(allEvents[i].CompletedLaps,
                                                                    allEvents[i].PeakAcceleration,
                                                                    allEvents[i].Axle)
                            {
                                StartTimeMs = allEvents[i].StartTimeMs,
                                EndTimeMs = allEvents[i].EndTimeMs,
                                AvgAcceleration = allEvents[i].AvgAcceleration,
                                Impulse = allEvents[i].Impulse
                            };
                        }
                    }

                    merged.Add(currentEvent);

                    return merged;
                }

                for (int i = 0; i < leftAccelerations.Count; i++)
                {
                    double leftMagnitude = leftAccelerations[i].Item1;
                    double rightMagnitude = rightAccelerations[i].Item2;

                    leftDeflection[i] = leftAccelerations[i].Item2;
                    rightDeflection[i] = rightAccelerations[i].Item2;

                    if (leftMagnitude < 0 && rightMagnitude < 0)
                    {
                        leftMagnitude = Math.Abs(leftMagnitude);
                        rightMagnitude = Math.Abs(rightMagnitude);

                        // Use maximum magnitude (most severe)
                        combinedAccel[i] = Math.Max(leftMagnitude, rightMagnitude);

                        leftAboveThreshold[i] = leftMagnitude >= lightBottomOutThreshold;
                        rightAboveThreshold[i] = rightMagnitude >= lightBottomOutThreshold;
                    }
                }

                bool inEvent = false;
                int eventStartIndex = 0;
                double leftStartDeflection = 0;
                double rightStartDeflection = 0;
                double peakAccelInEvent = 0;
                var accelValuesInEvent = new List<double>();

                for (int i = 0; i < combinedAccel.Length; i++)
                    if (leftAboveThreshold[i] || rightAboveThreshold[i] ||
                        (inEvent && (Math.Abs(leftDeflection[i] - leftStartDeflection) < releaseThreshold ||
                                     Math.Abs(rightDeflection[i] - rightStartDeflection) < releaseThreshold)))
                    {
                        if (!inEvent)
                        {
                            // Start new event
                            inEvent = true;
                            eventStartIndex = i;
                            leftStartDeflection = leftDeflection[i];
                            rightStartDeflection = rightDeflection[i];
                            peakAccelInEvent = 0f;
                            accelValuesInEvent.Clear();
                        }

                        // Track data for this event
                        peakAccelInEvent = Math.Max(peakAccelInEvent, combinedAccel[i]);
                        accelValuesInEvent.Add(combinedAccel[i]);
                    }
                    else
                    {
                        if (inEvent)
                        {
                            // Only create event if it meets minimum duration
                            if (i - eventStartIndex >= samplerMinSamples)
                            {
                                var startTime = suspensionDeflectionsList[eventStartIndex].TimeMS;
                                var endTime = suspensionDeflectionsList[i].TimeMS;
								
								if (endTime - startTime > bottomOutDuration) {
									var bottomOutEvent = new SuspensionBottomOuts(suspensionDeflectionsList[eventStartIndex].CompletedLaps,
																				  peakAccelInEvent, axle)
									{
										StartTimeMs = startTime,
										EndTimeMs = endTime,
										AvgAcceleration = accelValuesInEvent.Average(),
										Impulse = CalculateImpulse(endTime - startTime, accelValuesInEvent)
									};

									events.Add(bottomOutEvent);
								}
                            }

                            inEvent = false;
                        }
                    }

                // Handle event that extends to end of data
                if (inEvent)
                {
                    int eventDurationSamples = combinedAccel.Length - eventStartIndex;
                    if (eventDurationSamples >= samplerMinSamples)
                    {
                        var startTime = suspensionDeflectionsList[eventStartIndex].TimeMS;
                        var endTime = suspensionDeflectionsList[suspensionDeflectionsList.Count - 1].TimeMS;
                        var bottomOutEvent = new SuspensionBottomOuts(suspensionDeflectionsList[eventStartIndex].CompletedLaps,
                                                                      peakAccelInEvent, axle)
                        {
                            StartTimeMs = startTime,
                            EndTimeMs = endTime,
                            AvgAcceleration = accelValuesInEvent.Average(),
                            Impulse = CalculateImpulse(endTime - startTime, accelValuesInEvent)
                        };

                        events.Add(bottomOutEvent);
                    }
                }

                // Merge events that are too close together
                return MergeCloseEvents(events);
            }

            List<(double, double)> frontLeftAccels = CalculateAccelerations(ExtractDeflections(suspensionDeflectionsList, d => d.FrontLeft));
            List<(double, double)> frontRightAccels = CalculateAccelerations(ExtractDeflections(suspensionDeflectionsList, d => d.FrontRight));
            List<(double, double)> rearLeftAccels = CalculateAccelerations(ExtractDeflections(suspensionDeflectionsList, d => d.RearLeft));
            List<(double, double)> rearRightAccels = CalculateAccelerations(ExtractDeflections(suspensionDeflectionsList, d => d.RearRight));

            if (false)
            {
                StreamWriter output = new StreamWriter(dataFile + ".deflections", false);

                foreach (var deflections in suspensionDeflectionsList)
                    output.WriteLine(deflections.FrontLeft + "," + deflections.FrontRight + "," +
                                     deflections.RearLeft + "," + deflections.RearRight);

                output.Close();

                output = new StreamWriter(dataFile + ".accelerations", false);

                for (int i = 0; i < frontLeftAccels.Count; i++)
                    output.WriteLine(frontLeftAccels[i].Item1 + "," + frontRightAccels[i].Item1 + "," +
                                     rearLeftAccels[i].Item1 + "," + rearRightAccels[i].Item1);

                output.Close();
            }

            return CreateBottomOuts("Front",
                                    frontLeftAccels,
                                    frontRightAccels).Concat(CreateBottomOuts("Rear",
                                                                              rearLeftAccels,
                                                                              rearRightAccels));
        }

        void writeTelemetry()
        {
            StreamWriter output = new StreamWriter(dataFile + ".tmp", false);

            void writeBottomOut(IEnumerable<SuspensionBottomOuts> suspensionIssues, string severity)
            {
                int count = 0;
                int front = 0;
                int rear = 0;

                foreach (var bottomOut in suspensionIssues)
                    if (bottomOut.Severity == severity)
                    {
                        count += 1;

                        if (bottomOut.Axle == "Front")
                            front += 1;
                        else if (bottomOut.Axle == "Rear")
                            rear += 1;
                    }

                if (count > 0)
                {
                    output.WriteLine("[Suspension.Bottom.Out." + severity + "]");

                    if (front > 0)
                        output.WriteLine("Front=" + front);

                    if (rear > 0)
                        output.WriteLine("Rear=" + rear);
                }
            }

            try
            {
                int[] slowLightUSNum = { 0, 0, 0 };
                int[] slowMediumUSNum = { 0, 0, 0 };
                int[] slowHeavyUSNum = { 0, 0, 0 };
                int[] slowLightOSNum = { 0, 0, 0 };
                int[] slowMediumOSNum = { 0, 0, 0 };
                int[] slowHeavyOSNum = { 0, 0, 0 };
                int slowTotalNum = 0;
                int[] fastLightUSNum = { 0, 0, 0 };
                int[] fastMediumUSNum = { 0, 0, 0 };
                int[] fastHeavyUSNum = { 0, 0, 0 };
                int[] fastLightOSNum = { 0, 0, 0 };
                int[] fastMediumOSNum = { 0, 0, 0 };
                int[] fastHeavyOSNum = { 0, 0, 0 };
                int fastTotalNum = 0;

                int[] slowOSMin = { 0, 0, 0 };
                int[] fastOSMin = { 0, 0, 0 };
                int[] slowUSMax = { 0, 0, 0 };
                int[] fastUSMax = { 0, 0, 0 };

                foreach (CornerDynamics corner in cornerDynamicsList)
                {
                    int phase = corner.Phase + 1;

                    if (calibrate) {
                        if (corner.Speed < lowspeedThreshold) {
                            slowOSMin[phase] = Math.Min(slowOSMin[phase], (int)corner.Usos);
                            slowUSMax[phase] = Math.Max(slowUSMax[phase], (int)corner.Usos);
                        }
                        else {
                            fastOSMin[phase] = Math.Min(fastOSMin[phase], (int)corner.Usos);
                            fastUSMax[phase] = Math.Max(fastUSMax[phase], (int)corner.Usos);
                        }
                    }
                    else {
                        if (corner.Speed < lowspeedThreshold)
                        {
                            slowTotalNum++;
                            if (corner.Usos < oversteerHeavyThreshold)
                            {
                                slowHeavyOSNum[phase]++;
                            }
                            else if (corner.Usos < oversteerMediumThreshold)
                            {
                                slowMediumOSNum[phase]++;
                            }
                            else if (corner.Usos < oversteerLightThreshold)
                            {
                                slowLightOSNum[phase]++;
                            }
                            else if (corner.Usos > understeerHeavyThreshold)
                            {
                                slowHeavyUSNum[phase]++;
                            }
                            else if (corner.Usos > understeerMediumThreshold)
                            {
                                slowMediumUSNum[phase]++;
                            }
                            else if (corner.Usos > understeerLightThreshold)
                            {
                                slowLightUSNum[phase]++;
                            }
                        }
                        else
                        {
                            fastTotalNum++;
                            if (corner.Usos < oversteerHeavyThreshold)
                            {
                                fastHeavyOSNum[phase]++;
                            }
                            else if (corner.Usos < oversteerMediumThreshold)
                            {
                                fastMediumOSNum[phase]++;
                            }
                            else if (corner.Usos < oversteerLightThreshold)
                            {
                                fastLightOSNum[phase]++;
                            }
                            else if (corner.Usos > understeerHeavyThreshold)
                            {
                                fastHeavyUSNum[phase]++;
                            }
                            else if (corner.Usos > understeerMediumThreshold)
                            {
                                fastMediumUSNum[phase]++;
                            }
                            else if (corner.Usos > understeerLightThreshold)
                            {
                                fastLightUSNum[phase]++;
                            }
                        }
                    }
                }

                if (calibrate) {
                    output.WriteLine("[Understeer.Slow]");

                    output.WriteLine("Entry=" + slowUSMax[0]);
                    output.WriteLine("Apex=" + slowUSMax[1]);
                    output.WriteLine("Exit=" + slowUSMax[2]);

                    output.WriteLine("[Understeer.Fast]");

                    output.WriteLine("Entry=" + fastUSMax[0]);
                    output.WriteLine("Apex=" + fastUSMax[1]);
                    output.WriteLine("Exit=" + fastUSMax[2]);

                    output.WriteLine("[Oversteer.Slow]");

                    output.WriteLine("Entry=" + slowOSMin[0]);
                    output.WriteLine("Apex=" + slowOSMin[1]);
                    output.WriteLine("Exit=" + slowOSMin[2]);

                    output.WriteLine("[Oversteer.Fast]");

                    output.WriteLine("Entry=" + fastOSMin[0]);
                    output.WriteLine("Apex=" + fastOSMin[1]);
                    output.WriteLine("Exit=" + fastOSMin[2]);
                }
                else {
                    Task<IEnumerable<SuspensionBottomOuts>> suspensionIssues = Task.Run(createSuspensionIssues);

                    output.WriteLine("[Understeer.Slow.Light]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowLightUSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowLightUSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowLightUSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Understeer.Slow.Medium]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowMediumUSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowMediumUSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowMediumUSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Understeer.Slow.Heavy]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowHeavyUSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowHeavyUSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowHeavyUSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Understeer.Fast.Light]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastLightUSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastLightUSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastLightUSNum[2] / fastTotalNum));
                    }

                    output.WriteLine("[Understeer.Fast.Medium]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastMediumUSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastMediumUSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastMediumUSNum[2] / fastTotalNum));
                    }

                    output.WriteLine("[Understeer.Fast.Heavy]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastHeavyUSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastHeavyUSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastHeavyUSNum[2] / fastTotalNum));
                    }

                    output.WriteLine("[Oversteer.Slow.Light]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowLightOSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowLightOSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowLightOSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Oversteer.Slow.Medium]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowMediumOSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowMediumOSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowMediumOSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Oversteer.Slow.Heavy]");

                    if (slowTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * slowHeavyOSNum[0] / slowTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * slowHeavyOSNum[1] / slowTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * slowHeavyOSNum[2] / slowTotalNum));
                    }

                    output.WriteLine("[Oversteer.Fast.Light]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastLightOSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastLightOSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastLightOSNum[2] / fastTotalNum));
                    }

                    output.WriteLine("[Oversteer.Fast.Medium]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastMediumOSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastMediumOSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastMediumOSNum[2] / fastTotalNum));
                    }

                    output.WriteLine("[Oversteer.Fast.Heavy]");

                    if (fastTotalNum > 0)
                    {
                        output.WriteLine("Entry=" + (int)(100.0f * fastHeavyOSNum[0] / fastTotalNum));
                        output.WriteLine("Apex=" + (int)(100.0f * fastHeavyOSNum[1] / fastTotalNum));
                        output.WriteLine("Exit=" + (int)(100.0f * fastHeavyOSNum[2] / fastTotalNum));
                    }

                    IEnumerable<SuspensionBottomOuts> suspensionBottomOuts = suspensionIssues.Result;

                    writeBottomOut(suspensionBottomOuts, "Heavy");
                    writeBottomOut(suspensionBottomOuts, "Medium");
                    writeBottomOut(suspensionBottomOuts, "Light");
                }

                output.Close();

                FileInfo info = new FileInfo(dataFile);

                info.Delete();

                info = new FileInfo(dataFile + ".tmp");

                info.MoveTo(dataFile);
            }
            catch (Exception)
            {
                try
                {
                    output.Close();
                }
                catch (Exception)
                {
                }

                // retry next round...
            }
        }

        const int Start = 0;
        const int Intro = 1;
        const int Ready = 2;
        const int Set = 3;
        const int Brake = 4;
        const int Release = 5;

        int[] tIndices = new int[256];
        float[] xCoordinates = new float[256];
        float[] yCoordinates = new float[256];
        int numCoordinates = 0;
        long nextUpdate = 0;
        string triggerType = "Trigger";
        int lastLap = 0;
        int lastHint = -1;
        int lastGroup = 0;
        int lastPhase = Start;

        System.Media.SoundPlayer lastPlayer = null;

        void checkCoordinates(PacketMotionData motion, PacketLapData lapData, int playerIdx)
        {
            if (DateTimeOffset.Now.ToUnixTimeMilliseconds() > nextUpdate)
            {
                var cm = motion.CarMotion[playerIdx];

                double velocityX = cm.WorldVelocityX;
                double velocityY = cm.WorldVelocityY;
                double velocityZ = cm.WorldVelocityZ;

                if ((velocityX != 0) || (velocityY != 0) || (velocityZ != 0))
                {
                    // F1 25: X/Z form the horizontal plane
                    double coordinateX = cm.WorldPositionX;
                    double coordinateY = cm.WorldPositionZ;

                    if (triggerType == "Trigger") {
                        for (int i = 0; i < numCoordinates; i += 1)
                        {
                            if (Math.Abs(xCoordinates[i] - coordinateX) < 20 && Math.Abs(yCoordinates[i] - coordinateY) < 20)
                            {
                                SendTriggerMessage("positionTrigger:" + tIndices[i] + ";" + xCoordinates[i] + ";" + yCoordinates[i]);

                                nextUpdate = DateTimeOffset.Now.ToUnixTimeMilliseconds() + 2000;

                                break;
                            }
                        }
                    }
                    else {
                        var playerLap = lapData.LapDataArr[playerIdx];
                        int completedLaps = Math.Max(0, playerLap.CurrentLapNum - 1);

                        if (lastLap != completedLaps)
                        {
                            lastLap = completedLaps;

                            lastHint = -1;
                        }

                        int bestHint = -1;
                        float bestDistance = 99999;

                        for (int i = lastHint + 1; i < numCoordinates; i += 1)
                        {
                            float curDistance = (float)vectorLength(xCoordinates[i] - coordinateX, yCoordinates[i] - coordinateY);

                            if ((curDistance < hintDistances[i]) && (curDistance < bestDistance))
                            {
                                bestHint = i;
                                bestDistance = curDistance;
                            }
                        }

                        if ((bestHint > lastHint) && ((lastPhase != Start) || (hintPhases[bestHint] == Intro))) {
                            if ((lastGroup != hintGroups[bestHint]) && (hintPhases[bestHint] != Intro))
                                return;
                            else if ((hintPhases[bestHint] <= lastPhase) && (hintPhases[bestHint] != Intro))
                                return;

                            lastHint = bestHint;
                            lastGroup = hintGroups[bestHint];
                            lastPhase = hintPhases[bestHint];

                            if (!string.Equals(audioDevice, "null", StringComparison.OrdinalIgnoreCase))
								if ((audioDevice != "") || (volume != 1.0f))
								{
									if (player != "")
										playSound(hintSounds[bestHint], false);
									else
										SendTriggerMessage("acousticFeedback:" + hintSounds[bestHint]);
								}
								else
								{
									if (lastPlayer != null)
									{
										lastPlayer.Stop();

										lastPlayer.Dispose();
									}

									lastPlayer = new System.Media.SoundPlayer(hintSounds[bestHint]);

									lastPlayer.Play();
								}
                        }
                    }
                }
            }
        }
		
		string[] leftSounds;
        string[] rightSounds;
        string[] idealSounds;
        float[] distances;
		
		const int LEFT = 1;
		const int RIGHT = 2;
		const int IDEAL = 3;
		int lastLineHint = IDEAL;
		
		double lateralThreshold = 0.5;
        double distanceThreshold = 20;

        int nextLeftSound = 0;
		int nextRightSound = 0;
		int nextIdealSound = 0;
		
		long nextLineUpdate = 0;
		
		int checkPosition(PacketMotionData motion, PacketLapData lapData, int playerIdx)
		{
			double vectorLength(double x, double y)
			{
				return Math.Sqrt((x * x) + (y * y));
			}

			double vectorAngle(double x, double y)
			{
				double scalar = (x * 0) + (y * 1);
				double length = vectorLength(x, y);

				double angle = (length > 0) ? Math.Acos(scalar / length) * 180 / PI : 0;

				if (x < 0)
					angle = 360 - angle;

				return angle;
			}
			
			void rotateBy(ref double x, ref double y, double angle)
			{
				double sinus = Math.Sin(angle * PI / 180);
				double cosinus = Math.Cos(angle * PI / 180);

				double newX = (x * cosinus) - (y * sinus);
				double newY = (x * sinus) + (y * cosinus);

				x = newX;
				y = newY;
			}
			
			bool findIdealPosition(double distance, ref double idealX, ref double idealY) {
				double bestDistance = int.MaxValue;
				int bestDistanceIndex = 0;

				for (int i = 0; i < numCoordinates; i++)
				{
					double curDistance = Math.Abs(distance - distances[i]);

					if (curDistance < distanceThreshold)
						if (curDistance < bestDistance)
						{
							bestDistance = curDistance;
							bestDistanceIndex = i;
						}
						else
						{
							idealX = xCoordinates[bestDistanceIndex];
							idealY = yCoordinates[bestDistanceIndex];

							return true;
						}
				}

				return false;
			}

			int checkCarPosition(double distance, double angle, double carX, double carY, ref double gap)
			{
				double idealX = 0;
				double idealY = 0;
				
				if (findIdealPosition(distance, ref idealX, ref idealY)) {
					double transX = (idealX - carX);
					double transY = (idealY - carY);

					rotateBy(ref transX, ref transY, angle);
					
					gap = Math.Abs(transX);

					if (gap > lateralThreshold)
						return (transX < 0) ? RIGHT : LEFT;
					else
						return IDEAL;
				}
				else
					return 0;
			}
			
			if (motion == null || lapData == null)
				return 0;

			var playerMotion = motion.CarMotion[playerIdx];
			double velocityX = playerMotion.WorldVelocityX;
			double velocityY = playerMotion.WorldVelocityY;
            double velocityZ = playerMotion.WorldVelocityZ;

			if ((velocityX != 0) || (velocityY != 0) || (velocityZ != 0))
			{
				double gap = 0;
				
				return checkCarPosition(lapData.LapDataArr[playerIdx].LapDistance,
										vectorAngle(velocityX, velocityZ),
										playerMotion.WorldPositionX, playerMotion.WorldPositionZ, ref gap);
			}
			else
				return 0;
        }
		
		void checkLine(PacketMotionData motion, PacketLapData lapData, int playerIdx)
		{
			void playHint(string sound) {
				if (!string.Equals(audioDevice, "null", StringComparison.OrdinalIgnoreCase))
					if ((audioDevice != "") || (volume != 1.0f))
					{
						if (player != "")
							playSound(sound, true);
						else
							SendTriggerMessage("acousticFeedback:" + sound);
					}
					else
					{
						if (lastPlayer != null)
						{
							lastPlayer.Stop();

							lastPlayer.Dispose();
						}

						lastPlayer = new System.Media.SoundPlayer(sound);

						lastPlayer.PlaySync();
					}
			}
			
			string chooseSound(int type) {
				string sound;
				
				switch (type) {
					case LEFT:
						sound = leftSounds[nextLeftSound];
						
						if (++nextLeftSound >= leftSounds.Length)
							nextLeftSound = 0;
						
						break;
					case RIGHT:
						sound = rightSounds[nextRightSound];
						
						if (++nextRightSound >= rightSounds.Length)
							nextRightSound = 0;
						
						break;
					default:
						sound = idealSounds[nextIdealSound];
						
						if (++nextIdealSound >= idealSounds.Length)
							nextIdealSound = 0;
						
						break;
				}
				
				return sound;
			}
			
			int hint = checkPosition(motion, lapData, playerIdx);
			
			if (hint != 0) {
				if (hint == IDEAL) {
					if (lastLineHint == IDEAL)
						return;
				}
				else if ((lastLineHint != IDEAL) && (Environment.TickCount < nextLineUpdate))
					return;
				
				lastLineHint = hint;
				
				playHint(chooseSound(hint));

				if (hint == IDEAL)
					Thread.Sleep(2000);
				else
					nextLineUpdate = Environment.TickCount + 1000;
			}
        }

        int[] hintGroups = new int[256];
        int[] hintPhases = new int[256];
        float[] hintDistances = new float[256];
        string[] hintSounds = new string[256];
        DateTime lastHintsUpdate = DateTime.Now;

        public void loadTrackHints()
        {
            if ((hintFile != "") && System.IO.File.Exists(hintFile))
            {
                if (numCoordinates == 0 || (System.IO.File.GetLastWriteTime(hintFile) > lastHintsUpdate))
                {
                    numCoordinates = 0;
                    lastHintsUpdate = System.IO.File.GetLastWriteTime(hintFile);

                    foreach (var line in System.IO.File.ReadAllLines(hintFile))
                    {
                        var parts = line.Split(new char[] { ' ' }, 6);

                        hintGroups[numCoordinates] = int.Parse(parts[0]);
                        switch (parts[1].ToLower())
                        {
                            case "intro":
                                hintPhases[numCoordinates] = Intro;

                                break;
                            case "ready":
                                hintPhases[numCoordinates] = Ready;

                                break;
                            case "set":
                                hintPhases[numCoordinates] = Set;

                                break;
                            case "brake":
                                hintPhases[numCoordinates] = Brake;

                                break;
                            case "release":
                                hintPhases[numCoordinates] = Release;

                                break;
                        }
                        xCoordinates[numCoordinates] = float.Parse(parts[2]);
                        yCoordinates[numCoordinates] = float.Parse(parts[3]);
                        hintDistances[numCoordinates] = float.Parse(parts[4]);
                        hintSounds[numCoordinates] = parts[5];

                        if (++numCoordinates > 255)
                            break;
                    }

                    lastHint = -1;
                    lastGroup = 0;
                    lastPhase = Start;
                }
            }
        }
		
        public void loadSounds(string soundsDirectory)
		{
			leftSounds = Directory.GetFiles(Path.Combine(soundsDirectory, "Left"));
			rightSounds = Directory.GetFiles(Path.Combine(soundsDirectory, "Right"));
			idealSounds = Directory.GetFiles(Path.Combine(soundsDirectory, "Ideal"));
		}
		
        public void loadLineHints()
		{
			if ((hintFile != "") && System.IO.File.Exists(hintFile))
			{
				if (numCoordinates == 0 || (System.IO.File.GetLastWriteTime(hintFile) > lastHintsUpdate))
				{
                    numCoordinates = 0;
                    lastHintsUpdate = System.IO.File.GetLastWriteTime(hintFile);
					
					bool first = true;
					int index = 0;

                    foreach (var line in System.IO.File.ReadAllLines(hintFile))
                    	if (first) {
							numCoordinates = int.Parse(line);
						
							distances = new float[numCoordinates];
							xCoordinates = new float[numCoordinates];
							yCoordinates = new float[numCoordinates];
							
							first = false;
						}
						else {
							var parts = line.Split(new char[] { ';' }, 3);

							distances[index] = float.Parse(parts[0]);
							xCoordinates[index] = float.Parse(parts[1]);
							yCoordinates[index++] = float.Parse(parts[2]);
						}
                }
			} 
		}

        public void initializeTrigger(string type, string[] args, int index)
        {
            triggerType = type;

            for (int i = index; i < (args.Length - 1); i += 3)
            {
                tIndices[numCoordinates] = int.Parse(args[i]);
                xCoordinates[numCoordinates] = float.Parse(args[i + 1]);
                yCoordinates[numCoordinates] = float.Parse(args[i + 2]);

                if (++numCoordinates > 255)
                    break;
            }

            Thread.Sleep(10000);
        }

        string soundsDirectory = string.Empty;
        string audioDevice = string.Empty;
        string player = string.Empty;
        string workingDirectory = string.Empty;
        float volume = 1.0f;
        string hintFile = string.Empty;

        public void initializeTrackHints(string type, string[] args, int index)
        {
            triggerType = type;

            hintFile = args[index++];

            if (args.Length > index)
                audioDevice = args[index++];

            if (args.Length > index)
                volume = float.Parse(args[index++]);

            if (args.Length > index)
                player = args[index++];

            if (args.Length > index)
                workingDirectory = args[index++];

            Thread.Sleep(10000);
        }

        public void initializeLineHints(string type, string[] args, int index)
        {
            triggerType = type;

            hintFile = args[index++];
			
			loadSounds(args[index++]);
			
			lateralThreshold = float.Parse(args[index++]);

            if (args.Length > index)
                audioDevice = args[index++];

            if (args.Length > index)
                volume = float.Parse(args[index++]);

            if (args.Length > index)
                player = args[index++];

            if (args.Length > index)
                workingDirectory = args[index++];

            Thread.Sleep(10000);
        }

        public void initializeAnalyzer(bool calibrateTelemetry, string[] args, int index)
        {
            dataFile = args[index++];

            calibrate = calibrateTelemetry;

            if (calibrate) {
                // F1 25 uses FrontWheelsAngle directly — no steerLock/steerRatio needed.
                // Calibrate mode only needs lowspeedThreshold.
                lowspeedThreshold = int.Parse(args[index++]);
            }
            else {
                understeerLightThreshold = int.Parse(args[index++]);
                understeerMediumThreshold = int.Parse(args[index++]);
                understeerHeavyThreshold = int.Parse(args[index++]);
                oversteerLightThreshold = int.Parse(args[index++]);
                oversteerMediumThreshold = int.Parse(args[index++]);
                oversteerHeavyThreshold = int.Parse(args[index++]);
                lowspeedThreshold = int.Parse(args[index++]);

				lightBottomOutThreshold = int.Parse(args[index++]);
				mediumBottomOutThreshold = int.Parse(args[index++]);
				heavyBottomOutThreshold = int.Parse(args[index++]);
                releaseThreshold = float.Parse(args[index++]);
                bottomOutDuration = int.Parse(args[index++]);
                bottomOutGap = int.Parse(args[index++]);
				samplerMinSamples = int.Parse(args[index++]);
				deflectionMovingAverage = int.Parse(args[index++]);
				accelerationMovingAverage = int.Parse(args[index++]);

                if (args.Length > index) {
                    soundsDirectory = args[index++];

                    if (args.Length > index)
                        audioDevice = args[index++];

                    if (args.Length > index)
                        volume = float.Parse(args[index++]);

                    if (args.Length > index)
                        player = args[index++];

                    if (args.Length > index)
                        workingDirectory = args[index++];
                }
            }
        }

        public bool active()
        {
            if (receiver != null && HasData() && receiver.IsPaused())
                return true;
            else
                return false;
        }

        public void Run(bool positionTrigger, bool trackHints, bool lineHints, bool handlingAnalyzer) {
            long counter = 0;

            while (true) {
                counter += 1;

                if (!connected)
                    Connect();

                if (connected)
                {
                    if (active()) {
                        byte playerIdx = receiver.GetPlayerCarIndex();
                        var motion = receiver.GetMotionData();
                        var motionEx = receiver.GetMotionExData();
                        var lapData = receiver.GetLapData();

                        if (receiver.IsPaused())
							Thread.Sleep(50);
						else if (positionTrigger)
                        {
                            if (motion != null && lapData != null)
                                checkCoordinates(motion, lapData, playerIdx);

                            Thread.Sleep(10);
                        }
                        else if (handlingAnalyzer)
                        {
                            if (collectTelemetry(motion, motionEx, lapData, playerIdx,
                                                soundsDirectory, audioDevice))
                            {
                                if (counter % 200 == 0)
                                    writeTelemetry();

                                Thread.Sleep(10);
                            }
                            else
                                break;
                        }
                        else if (trackHints)
                        {
                            loadTrackHints();

                            if (motion != null && lapData != null)
                                checkCoordinates(motion, lapData, playerIdx);

                            Thread.Sleep(10);
                        }
                        else if (lineHints)
						{
							loadLineHints();

                            if (motion != null && lapData != null)
                                checkLine(motion, lapData, playerIdx);

                            Thread.Sleep(10);
                        }
                    }
                    else
                        Thread.Sleep(1000);
                }
                else
                    Thread.Sleep(1000);
            }
        }
    }
}
