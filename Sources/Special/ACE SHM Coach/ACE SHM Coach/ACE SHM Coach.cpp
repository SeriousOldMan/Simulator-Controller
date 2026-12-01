#include "stdafx.h"
#include <stdio.h>
#include <fstream>
#include <string.h>
#include <windows.h>
#include <tchar.h>
#include <comdef.h>
#include <iostream>
#include "SharedFileOut.h"
#include <codecvt>
#include <vector>
#include <string>
#include <thread>
#include <unordered_map>
#include <future>
#include <functional>
#include <algorithm>
#include <numeric>
#include <chrono>
#include <stdexcept>
#include <filesystem>

#pragma comment( lib, "winmm.lib" )

#pragma optimize("",off)
using namespace std;
template <typename T, unsigned S> inline unsigned arraysize(const T(&v)[S]) {
	return S;
}
struct SMElement {
	HANDLE hMapFile;
	unsigned char* mapFileBuffer;
};
SMElement m_graphics;
SMElement m_physics;
SMElement m_static;
static void initPhysics() {
	TCHAR szName[] = TEXT("Local\\acevo_pmf_physics");
	m_physics.hMapFile = CreateFileMapping(INVALID_HANDLE_VALUE, NULL, PAGE_READWRITE, 0, sizeof(SPageFilePhysics), szName);
	if (!m_physics.hMapFile) {
		MessageBoxA(GetActiveWindow(), "CreateFileMapping failed", "ACS", MB_OK);
	}
	m_physics.mapFileBuffer = (unsigned char*)MapViewOfFile(m_physics.hMapFile, FILE_MAP_READ, 0, 0, sizeof(SPageFilePhysics));
	if (!m_physics.mapFileBuffer) {
		MessageBoxA(GetActiveWindow(), "MapViewOfFile failed", "ACS", MB_OK);
	}
}
static void initGraphics() {
	TCHAR szName[] = TEXT("Local\\acevo_pmf_graphics");
	m_graphics.hMapFile = CreateFileMapping(INVALID_HANDLE_VALUE, NULL, PAGE_READWRITE, 0, sizeof(SPageFileGraphicEvo), szName);
	if (!m_graphics.hMapFile) {
		MessageBoxA(GetActiveWindow(), "CreateFileMapping failed", "ACS", MB_OK);
	}
	m_graphics.mapFileBuffer = (unsigned char*)MapViewOfFile(m_graphics.hMapFile, FILE_MAP_READ, 0, 0, sizeof(SPageFileGraphicEvo));
	if (!m_graphics.mapFileBuffer) {
		MessageBoxA(GetActiveWindow(), "MapViewOfFile failed", "ACS", MB_OK);
	}
}
static void initStatic() {
	TCHAR szName[] = TEXT("Local\\acevo_pmf_static");
	m_static.hMapFile = CreateFileMapping(INVALID_HANDLE_VALUE, NULL, PAGE_READWRITE, 0, sizeof(SPageFileStaticEvo), szName);
	if (!m_static.hMapFile) {
		MessageBoxA(GetActiveWindow(), "CreateFileMapping failed", "ACS", MB_OK);
	}
	m_static.mapFileBuffer = (unsigned char*)MapViewOfFile(m_static.hMapFile, FILE_MAP_READ, 0, 0, sizeof(SPageFileStaticEvo));
	if (!m_static.mapFileBuffer) {
		MessageBoxA(GetActiveWindow(), "MapViewOfFile failed", "ACS", MB_OK);
	}
}
static void dismiss(SMElement element) {
	UnmapViewOfFile(element.mapFileBuffer);
	CloseHandle(element.hMapFile);
}

int sendStringMessage(HWND hWnd, int wParam, string msg) {
	int result = 0;

	if (hWnd) {
		COPYDATASTRUCT cds;
		cds.dwData = (256 * 'D' + 'C');
		cds.cbData = sizeof(char) * (msg.length() + 1);
		cds.lpData = (char *)msg.c_str();

		result = SendMessage(hWnd, WM_COPYDATA, wParam, (LPARAM)(LPVOID)&cds);
	}

	return result;
}

void sendTriggerMessage(string message) {
	HWND winHandle = FindWindowEx(0, 0, 0, L"Driving Coach.exe");

	if (winHandle == 0)
		winHandle = FindWindowEx(0, 0, 0, L"Driving Coach.ahk");

	if (winHandle != 0)
		sendStringMessage(winHandle, 0, "Driving Coach:" + message);
}

void sendAnalyzerMessage(string message) {
	HWND winHandle = FindWindowEx(0, 0, 0, L"Setup Workbench.exe");

	if (winHandle == 0)
		winHandle = FindWindowEx(0, 0, 0, L"Setup Workbench.ahk");

	if (winHandle != 0)
		sendStringMessage(winHandle, 0, "Analyzer:" + message);
}

bool fileExists(std::string name) {
	FILE* file;

	if (!fopen_s(&file, name.c_str(), "r")) {
		fclose(file);

		return true;
	}
	else
		return false;
}

std::vector<std::string> splitString(const std::string& s, const std::string& delimiter, int count = 0) {
	std::vector<std::string> parts;
	size_t pos = 0;
	size_t offset = 0;
	int numParts = 0;

	while ((pos = s.find(delimiter, offset)) != std::string::npos) {
		if (count != 0 && ++numParts >= count)
			break;
		
		int length = pos - offset;

		parts.push_back(s.substr(offset, length));

		offset += length + delimiter.length();
	}

	parts.push_back(s.substr(offset));

	return parts;
}

inline float vectorLength(float x, float y) {
	return sqrt((x * x) + (y * y));
}

#define PI 3.14159265

float vectorAngle(float x, float y) {
	float scalar = (x * 0) + (y * 1);
	float length = vectorLength(x, y);

	float angle = (length > 0) ? acos(scalar / length) * 180 / PI : 0;

	if (x < 0)
		angle = 360 - angle;

	return angle;
}

void rotateBy(float* x, float* y, float angle) {
	float sinus = sin(angle * PI / 180);
	float cosinus = cos(angle * PI / 180);

	float newX = (*x * cosinus) - (*y * sinus);
	float newY = (*x * sinus) + (*y * cosinus);

	*x = newX;
	*y = newY;
}

long getTickCount() {
	// Get current time in milliseconds since epoch
	auto now = std::chrono::high_resolution_clock::now();
	auto duration = now.time_since_epoch();

	return std::chrono::duration_cast<std::chrono::milliseconds>(duration).count();
}

string player = "";
string workingDirectory = "";
string audioDevice = "";
float volume = 1;
STARTUPINFOA si = { sizeof(si) };

void playSound(string wavFile, bool wait = true) {
	PROCESS_INFORMATION pi;

	if (CreateProcessA(
		NULL,               // Application name
		(char*)("\"" + player + "\" \"" + wavFile + "\" -t waveaudio " +
								          ((audioDevice != "") ? ("\"" + audioDevice + "\" ") : "") +
								          "vol " + std::to_string(volume)).c_str(),         // Command line
		NULL,               // Process handle not inheritable
		NULL,               // Thread handle not inheritable
		FALSE,              // Set handle inheritance to FALSE
		0,                  // No creation flags
		NULL,               // Use parent's environment block
		workingDirectory.c_str(),
		&si,                // Pointer to STARTUPINFO structure
		&pi)                // Pointer to PROCESS_INFORMATION structure
		)
	{
		if (wait)
			// Wait until process exits
			WaitForSingleObject(pi.hProcess, INFINITE);

		// Close process and thread handles
		CloseHandle(pi.hProcess);
		CloseHandle(pi.hThread);
	}
}

template <typename T> int sgn(T val) {
	return (T(0) < val) - (val < T(0));
}

int lightBottomOutThreshold = 5;
int mediumBottomOutThreshold = 10;
int heavyBottomOutThreshold = 15;
float releaseThreshold = 0.2;
int bottomOutDuration = 30;
int bottomOutGap = 100;
int samplerMinSamples = 2;
int deflectionMovingAverage = 5;
int accelerationMovingAverage = 2;

class MovingAverage
{
private:
	std::vector<double> Window;
	int Head;
	int Count;
	double Sum;

public:
	MovingAverage(int period)
		: Head(0), Count(0), Sum(0.0)
	{
		if (period <= 0)
			throw std::invalid_argument("Period must be greater than zero.");

		Window.resize(period, 0.0);
	}

	double Add(double newValue)
	{
		if (Count == static_cast<int>(Window.size()))
			Sum -= Window[Head];

		Window[Head] = newValue;
		Sum += newValue;
		Head = (Head + 1) % Window.size();

		if (Count < static_cast<int>(Window.size()))
			Count++;

		return Sum / Count;
	}
};

struct SuspensionDeflections
{
	int CompletedLaps;
	long TimeMS;

	double FrontLeft;
	double FrontRight;
	double RearLeft;
	double RearRight;

	SuspensionDeflections(int completedLaps, double suspensionDeflectionFL,
		double suspensionDeflectionFR,
		double suspensionDeflectionRL, double suspensionDeflectionRR)
		: CompletedLaps(completedLaps),
		FrontLeft(suspensionDeflectionFL * 1000.0),
		FrontRight(suspensionDeflectionFR * 1000.0),
		RearLeft(suspensionDeflectionRL * 1000.0),
		RearRight(suspensionDeflectionRR * 1000.0)
	{
		// Get current time in milliseconds since epoch
		auto now = std::chrono::high_resolution_clock::now();
		auto duration = now.time_since_epoch();
		TimeMS = std::chrono::duration_cast<std::chrono::milliseconds>(duration).count();
	}
};

struct SuspensionBottomOuts
{
	int CompletedLaps;
	std::string Axle;

	long StartTimeMs;
	long EndTimeMs;
	double PeakAcceleration;
	double AvgAcceleration;
	double Impulse;

	long GetDurationMs() const
	{
		return EndTimeMs - StartTimeMs;
	}

	SuspensionBottomOuts(int completedLaps, const double acceleration, const std::string& axle)
		: CompletedLaps(completedLaps),
		Axle(axle),
		PeakAcceleration(acceleration),
		StartTimeMs(0),
		EndTimeMs(0),
		AvgAcceleration(0.0),
		Impulse(0.0)
	{
	}

public:
	const std::string GetSeverity()
	{
		double gForce = std::abs(PeakAcceleration);

		if (gForce > heavyBottomOutThreshold)
			return "Heavy";
		else if (gForce > mediumBottomOutThreshold)
			return "Medium";
		else
			return "Light";
	}
};

class CornerDynamics {
public:
	float speed;
	float usos;
	int completedLaps;
	int phase;
public:
	CornerDynamics(float speed, float usos, int completedLaps, int phase) :
		speed(speed),
		usos(usos),
		completedLaps(completedLaps),
		phase(phase) {
	}
};

const int MAXVALUES = 6;
#define PI 3.14159265

std::vector<float> recentSteerAngles;
std::vector<float> recentGLongs;
std::vector<float> recentIdealAngVels;
std::vector<float> recentRealAngVels;

void pushValue(std::vector<float>& values, float value) {
	values.push_back(value);

	if ((int)values.size() > MAXVALUES)
		values.erase(values.begin());
}

float averageValue(std::vector<float>& values, int& num) {
	vector <float>::iterator iter;
	float sum = 0.0;

	num = 0;

	for (iter = values.begin(); iter != values.end(); iter++) {
		sum += *iter;
		num++;
	}

	return (num > 0) ? sum / num : 0.0;
}

float smoothValue(std::vector<float>& values, float value) {
	int ignore;

	if (false) {
		pushValue(values, value);

		return averageValue(values, ignore);
	}
	else
		return value;
}

std::vector<CornerDynamics> cornerDynamicsList;
std::vector<SuspensionDeflections> suspensionDeflectionsList;

string dataFile = "";
int understeerLightThreshold = 12;
int understeerMediumThreshold = 20;
int understeerHeavyThreshold = 35;
int oversteerLightThreshold = 2;
int oversteerMediumThreshold = -6;
int oversteerHeavyThreshold = -10;
int lowspeedThreshold = 100;
int steerLock = 480;
int steerRatio = 12;
int wheelbase = 267;
int trackWidth = 150;

int lastCompletedLaps = 0;
float lastSpeed = 0.0;
long lastSound = 0;

bool triggerUSOSBeep(string soundsDirectory, string audioDevice, float usos) {
	string wavFile = "";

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

	if ((wavFile != "") && (audioDevice != "null")) {
		if ((audioDevice != "") || (volume != 1)) {
			if (player != "")
				playSound(wavFile, false);
			else
				sendAnalyzerMessage("acousticFeedback:" + wavFile);
		}
		else
			PlaySoundA(wavFile.c_str(), NULL, SND_FILENAME | SND_ASYNC);

		return true;
	}
	else
		return false;
}

using DeflectionGetter = std::function<double(const SuspensionDeflections&)>;

std::vector <std::pair<double, double>> CalculateAccelerations(
	const std::vector<std::pair<long, double>>& deflections)
{
	std::vector<std::pair<double, double >> accelerations;

	auto CalculateAcceleration = [](long lastTime, double lastDeflection,
		long time, double deflection,
		long nextTime, double nextDeflection) -> double
		{
			long dt1 = (time - lastTime);
			long dt2 = (nextTime - time);

			if (dt1 <= 0 || dt2 <= 0)
				return 0.0;

			double term1 = (nextDeflection - deflection) / dt2;
			double term2 = (deflection - lastDeflection) / dt1;

			return 2.0 * (term1 - term2) / ((dt1 + dt2) / 1000.0);
		};

	int size = deflections.size();
	MovingAverage accelerationMA(accelerationMovingAverage);

	if (size > 3)
		for (size_t i = 1; i < (size - 1); i++)
		{
			accelerations.push_back(std::make_pair(
				accelerationMA.Add(CalculateAcceleration(
					deflections[i - 1].first, deflections[i - 1].second,
					deflections[i].first, deflections[i].second,
					deflections[i + 1].first, deflections[i + 1].second)),
				deflections[i].second));
		}

	if (!accelerations.empty())
	{
		accelerations.push_back(accelerations.back());
		accelerations.insert(accelerations.begin(), accelerations[0]);
	}

	return accelerations;
}

std::vector<std::pair<long, double>> ExtractDeflections(
	const DeflectionGetter& getter)
{
	std::vector<std::pair<long, double>> smoothedDeflections;
	MovingAverage deflectionMA(deflectionMovingAverage);

	for (const auto& deflection : suspensionDeflectionsList)
		smoothedDeflections.emplace_back(
			deflection.TimeMS,
			deflectionMA.Add(getter(deflection)));

	return smoothedDeflections;
}

std::vector<SuspensionBottomOuts> CreateBottomOuts(
	const std::string& axle,
	const std::vector<std::pair<double, double>>& leftAccelerations,
	const std::vector<std::pair<double, double>>& rightAccelerations)
{
	std::vector<SuspensionBottomOuts> events;

	auto CalculateImpulse = [](long duration, const std::vector<double>& accelerationValues) -> double
		{
			if (accelerationValues.empty())
				return 0.0;

			double impulse = 0.0;

			for (size_t i = 0; i < accelerationValues.size() - 1; ++i)
				impulse += (accelerationValues[i] + accelerationValues[i + 1]) / 2.0 *
				(static_cast<double>(duration) / 1000.0);

			return impulse;
		};

	auto MergeCloseEvents = [](std::vector<SuspensionBottomOuts>& allEvents)
		-> std::vector<SuspensionBottomOuts>
		{
			if (allEvents.size() <= 1)
				return allEvents;

			std::vector<SuspensionBottomOuts> merged;
			SuspensionBottomOuts currentEvent(allEvents[0].CompletedLaps,
				allEvents[0].PeakAcceleration,
				allEvents[0].Axle);
			currentEvent.StartTimeMs = allEvents[0].StartTimeMs;
			currentEvent.EndTimeMs = allEvents[0].EndTimeMs;
			currentEvent.AvgAcceleration = allEvents[0].AvgAcceleration;
			currentEvent.Impulse = allEvents[0].Impulse;

			for (size_t i = 1; i < allEvents.size(); ++i)
			{
				long gap = allEvents[i].StartTimeMs - currentEvent.EndTimeMs;

				if (gap < bottomOutGap)
				{
					currentEvent.EndTimeMs = allEvents[i].EndTimeMs;
					currentEvent.PeakAcceleration = max(currentEvent.PeakAcceleration,
						allEvents[i].PeakAcceleration);
					currentEvent.Impulse += allEvents[i].Impulse;
					currentEvent.AvgAcceleration =
						(currentEvent.AvgAcceleration + allEvents[i].AvgAcceleration) / 2.0;
				}
				else
				{
					merged.push_back(currentEvent);

					currentEvent = SuspensionBottomOuts(allEvents[i].CompletedLaps,
						allEvents[i].PeakAcceleration,
						allEvents[i].Axle);
					currentEvent.StartTimeMs = allEvents[i].StartTimeMs;
					currentEvent.EndTimeMs = allEvents[i].EndTimeMs;
					currentEvent.AvgAcceleration = allEvents[i].AvgAcceleration;
					currentEvent.Impulse = allEvents[i].Impulse;
				}
			}

			merged.push_back(currentEvent);

			return merged;
		};

	// Process acceleration data
	std::vector<double> combinedAccel(leftAccelerations.size(), 0.0);
	std::vector<bool> leftDeflection(leftAccelerations.size(), false);
	std::vector<bool> rightDeflection(rightAccelerations.size(), false);
	std::vector<bool> leftAboveThreshold(leftAccelerations.size(), false);
	std::vector<bool> rightAboveThreshold(rightAccelerations.size(), false);

	if (leftAccelerations.size() > 0) {
		for (size_t i = 0; i < leftAccelerations.size(); ++i)
		{
			double leftMagnitude = leftAccelerations[i].first;
			double rightMagnitude = rightAccelerations[i].first;

			leftDeflection[i] = leftAccelerations[i].second;
			rightDeflection[i] = rightAccelerations[i].second;

			if (leftMagnitude < 0 && rightMagnitude < 0)
			{
				leftMagnitude = std::abs(leftMagnitude);
				rightMagnitude = std::abs(rightMagnitude);

				combinedAccel[i] = max(leftMagnitude, rightMagnitude);

				leftAboveThreshold[i] = leftMagnitude >= lightBottomOutThreshold;
				rightAboveThreshold[i] = rightMagnitude >= lightBottomOutThreshold;
			}
		}

		bool inEvent = false;
		size_t eventStartIndex = 0;
		double leftStartDeflection = 0;
		double rightStartDeflection = 0;
		double peakAccelInEvent = 0.0;
		std::vector<double> accelValuesInEvent;

		for (size_t i = 0; i < combinedAccel.size(); ++i)
		{
			if (leftAboveThreshold[i] || rightAboveThreshold[i] ||
				(inEvent && (abs(leftDeflection[i] - leftStartDeflection) < releaseThreshold ||
					abs(rightDeflection[i] - rightStartDeflection) < releaseThreshold)))
			{
				if (!inEvent)
				{
					inEvent = true;
					eventStartIndex = i;
					leftStartDeflection = leftDeflection[i];
					rightStartDeflection = rightDeflection[i];
					peakAccelInEvent = 0.0;
					accelValuesInEvent.clear();
				}

				peakAccelInEvent = max(peakAccelInEvent, combinedAccel[i]);
				accelValuesInEvent.push_back(combinedAccel[i]);
			}
			else
			{
				if (inEvent)
				{
					if (static_cast<int>(i - eventStartIndex) >= samplerMinSamples)
					{
						long startTime = suspensionDeflectionsList[eventStartIndex].TimeMS;
						long endTime = suspensionDeflectionsList[i].TimeMS;

						SuspensionBottomOuts bottomOutEvent(
							suspensionDeflectionsList[eventStartIndex].CompletedLaps,
							peakAccelInEvent,
							axle);

						bottomOutEvent.StartTimeMs = startTime;
						bottomOutEvent.EndTimeMs = endTime;
						bottomOutEvent.AvgAcceleration =
							std::accumulate(accelValuesInEvent.begin(), accelValuesInEvent.end(), 0.0) / accelValuesInEvent.size();
						bottomOutEvent.Impulse = CalculateImpulse(endTime - startTime, accelValuesInEvent);

						events.push_back(bottomOutEvent);
					}

					inEvent = false;
				}
			}
		}

		// Handle event extending to end of data
		if (inEvent)
		{
			int eventDurationSamples = static_cast<int>(combinedAccel.size() - eventStartIndex);
			if (eventDurationSamples >= samplerMinSamples)
			{
				long startTime = suspensionDeflectionsList[eventStartIndex].TimeMS;
				long endTime = suspensionDeflectionsList[suspensionDeflectionsList.size() - 1].TimeMS;

				if (endTime - startTime > bottomOutDuration) {
					SuspensionBottomOuts bottomOutEvent(
						suspensionDeflectionsList[eventStartIndex].CompletedLaps,
						peakAccelInEvent,
						axle);

					bottomOutEvent.StartTimeMs = startTime;
					bottomOutEvent.EndTimeMs = endTime;
					bottomOutEvent.AvgAcceleration =
						std::accumulate(accelValuesInEvent.begin(), accelValuesInEvent.end(), 0.0)
						/ accelValuesInEvent.size();
					bottomOutEvent.Impulse = CalculateImpulse(endTime - startTime, accelValuesInEvent);

					events.push_back(bottomOutEvent);
				}
			}
		}

		return MergeCloseEvents(events);
	}
	else
		return std::vector<SuspensionBottomOuts>();
}

std::vector<SuspensionBottomOuts> CreateSuspensionIssues()
{
	std::vector<std::pair<double, double>> frontLeftAccels = CalculateAccelerations(
		ExtractDeflections([](const SuspensionDeflections& d) { return d.FrontLeft; }));
	std::vector<std::pair<double, double>> frontRightAccels = CalculateAccelerations(
		ExtractDeflections([](const SuspensionDeflections& d) { return d.FrontRight; }));
	std::vector<std::pair<double, double>> rearLeftAccels = CalculateAccelerations(
		ExtractDeflections([](const SuspensionDeflections& d) { return d.RearLeft; }));
	std::vector<std::pair<double, double>> rearRightAccels = CalculateAccelerations(
		ExtractDeflections([](const SuspensionDeflections& d) { return d.RearRight; }));

	if (false) {
		{
			std::ofstream output;

			output.open(dataFile + ".deflections", std::ios::out);

			for (const auto& deflections : suspensionDeflectionsList)
				output << deflections.FrontLeft << "," << deflections.FrontRight << "," <<
				deflections.RearLeft << "," << deflections.RearRight << std::endl;

			output.close();
		}

		{
			std::ofstream output;

			output.open(dataFile + ".accelerations", std::ios::out);

			if (frontLeftAccels.size() > 0)
				for (int i = 0; i < frontLeftAccels.size(); i++)
					output << frontLeftAccels[i].first << "," << frontRightAccels[i].first << "," <<
							  rearLeftAccels[i].first << "," << rearRightAccels[i].first << std::endl;

			output.close();
		}

		Sleep(200);
	}

	std::vector<SuspensionBottomOuts> result;

	auto frontEvents = CreateBottomOuts("Front", frontLeftAccels, frontRightAccels);
	auto rearEvents = CreateBottomOuts("Rear", rearLeftAccels, rearRightAccels);

	result.insert(result.end(), frontEvents.begin(), frontEvents.end());
	result.insert(result.end(), rearEvents.begin(), rearEvents.end());

	return result;
}

bool collectTelemetry(string soundsDirectory, string audioDevice, bool calibrate) {
	SPageFilePhysics* pf = (SPageFilePhysics*)m_physics.mapFileBuffer;
	SPageFileGraphicEvo* gf = (SPageFileGraphicEvo*)m_graphics.mapFileBuffer;

	if ((gf->status != AC_LIVE) || gf->is_in_pit_box || gf->is_in_pit_lane)
		return true;

	int completedLaps = gf->total_lap_count;
	float steerAngle = smoothValue(recentSteerAngles, pf->steerAngle);
	float acceleration = pf->speedKmh - lastSpeed;

	lastSpeed = pf->speedKmh;

	if (pf->speedKmh > 60)
		suspensionDeflectionsList.push_back(SuspensionDeflections(completedLaps,
																  pf->suspensionTravel[0],
																  pf->suspensionTravel[1],
																  pf->suspensionTravel[2],
																  pf->suspensionTravel[3]));

	pushValue(recentGLongs, acceleration);

	float angularVelocity = smoothValue(recentRealAngVels, pf->localAngularVel[1]);
	float steeredAngleDegs = steerAngle * steerLock / 2.0f / steerRatio;
	double steerAngleRadians = -steeredAngleDegs / 57.2958;
	double wheelBaseMeter = (float)wheelbase / 100;
	double radius = wheelBaseMeter / steerAngleRadians;
	double perimeter = radius * PI * 2;
	double perimeterSpeed = lastSpeed / 3.6;
	float idealAngularVelocity = smoothValue(recentIdealAngVels, perimeterSpeed / perimeter * 2 * PI);

	if (fabs(steerAngle) > 0.2 && pf->speedKmh > 60) {
		// Get the average recent GLong
		int numGLong = 0;
		float glongAverage = averageValue(recentGLongs, numGLong);

		int phase = 0;
		if (numGLong > 0) {
			if (glongAverage < -0.2) {
				// Braking
				phase = -1;
			}
			else if (glongAverage > 0.1) {
				// Accelerating
				phase = 1;
			}
		}

		CornerDynamics cd = CornerDynamics(pf->speedKmh, 0, gf->total_lap_count, phase);

		if (fabs(angularVelocity * 57.2958) > 0.1) {
			double slip = fabs(angularVelocity - idealAngularVelocity);

			if (steerAngle > 0) {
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

			cd.usos = slip * 57.2989 * 1;

			if ((soundsDirectory != "") && GetTickCount() > (lastSound + 300))
				if (triggerUSOSBeep(soundsDirectory, audioDevice, cd.usos))
					lastSound = GetTickCount();

			if (false) {
				std::ofstream output;

				output.open(dataFile + ".trace", std::ios::out | std::ios::app);

				output << steerAngle << "  " << steeredAngleDegs << "  " << steerAngleRadians << "  " <<
					lastSpeed << "  " << idealAngularVelocity << "  " << angularVelocity << "  " << slip << "  " <<
					cd.usos << std::endl;

				output.close();

				Sleep(200);
			}
		}

		cornerDynamicsList.push_back(cd);

		if (lastCompletedLaps != completedLaps) {
			lastCompletedLaps = completedLaps;

			// Delete all corner data nore than 2 laps old.
			if (cornerDynamicsList.size() > 0)
				cornerDynamicsList.erase(
					std::remove_if(cornerDynamicsList.begin(), cornerDynamicsList.end(),
						[completedLaps](const CornerDynamics& o) { return o.completedLaps < completedLaps - 1; }),
					cornerDynamicsList.end());

			if (suspensionDeflectionsList.size() > 0)
				suspensionDeflectionsList.erase(
					std::remove_if(suspensionDeflectionsList.begin(), suspensionDeflectionsList.end(),
						[completedLaps](const SuspensionDeflections& o) { return o.CompletedLaps < completedLaps - 1; }),
					suspensionDeflectionsList.end());
		}
	}

	return true;
}

void writeBottomOut(
	std::ostream& output,
	std::vector<SuspensionBottomOuts>& suspensionIssues,
	const std::string& severity) {
	int count = 0;
	int front = 0;
	int rear = 0;

	for (auto& bottomOut : suspensionIssues) {
		if (bottomOut.GetSeverity() == severity) {
			count += 1;

			if (bottomOut.Axle == "Front")
				front += 1;
			else if (bottomOut.Axle == "Rear")
				rear += 1;
		}
	}

	if (count > 0) {
		output << "[Suspension.Bottom.Out." << severity << "]\n";

		if (front > 0)
			output << "Front=" << front << '\n';

		if (rear > 0)
			output << "Rear=" << rear << '\n';
	}
}

void writeTelemetry(bool calibrate) {
	ofstream output;

	try {
		output.open(dataFile + ".tmp", ios::out | ios::trunc);

		int slowLightUSNum[] = { 0, 0, 0 };
		int slowMediumUSNum[] = { 0, 0, 0 };
		int slowHeavyUSNum[] = { 0, 0, 0 };
		int slowLightOSNum[] = { 0, 0, 0 };
		int slowMediumOSNum[] = { 0, 0, 0 };
		int slowHeavyOSNum[] = { 0, 0, 0 };
		int slowTotalNum = 0;
		int fastLightUSNum[] = { 0, 0, 0 };
		int fastMediumUSNum[] = { 0, 0, 0 };
		int fastHeavyUSNum[] = { 0, 0, 0 };
		int fastLightOSNum[] = { 0, 0, 0 };
		int fastMediumOSNum[] = { 0, 0, 0 };
		int fastHeavyOSNum[] = { 0, 0, 0 };
		int fastTotalNum = 0;

		int slowOSMin[] = { 0, 0, 0 };
		int fastOSMin[] = { 0, 0, 0 };
		int slowUSMax[] = { 0, 0, 0 };
		int fastUSMax[] = { 0, 0, 0 };

		vector <CornerDynamics>::iterator cornerIter;
		for (cornerIter = cornerDynamicsList.begin(); cornerIter != cornerDynamicsList.end(); cornerIter++) {
			CornerDynamics corner = *cornerIter;
			int phase = corner.phase + 1;

			if (calibrate) {
				if (corner.speed < lowspeedThreshold) {
					slowOSMin[phase] = min(slowOSMin[phase], (int)corner.usos);
					slowUSMax[phase] = max(slowUSMax[phase], (int)corner.usos);
				}
				else {
					fastOSMin[phase] = min(fastOSMin[phase], (int)corner.usos);
					fastUSMax[phase] = max(fastUSMax[phase], (int)corner.usos);
				}
			}
			else {
				if (corner.speed < lowspeedThreshold) {
					slowTotalNum++;
					if (corner.usos < oversteerHeavyThreshold) {
						slowHeavyOSNum[phase]++;
					}
					else if (corner.usos < oversteerMediumThreshold) {
						slowMediumOSNum[phase]++;
					}
					else if (corner.usos < oversteerLightThreshold) {
						slowLightOSNum[phase]++;
					}
					else if (corner.usos > understeerHeavyThreshold) {
						slowHeavyUSNum[phase]++;
					}
					else if (corner.usos > understeerMediumThreshold) {
						slowMediumUSNum[phase]++;
					}
					else if (corner.usos > understeerLightThreshold) {
						slowLightUSNum[phase]++;
					}
				}
				else {
					fastTotalNum++;
					if (corner.usos < oversteerHeavyThreshold) {
						fastHeavyOSNum[phase]++;
					}
					else if (corner.usos < oversteerMediumThreshold) {
						fastMediumOSNum[phase]++;
					}
					else if (corner.usos < oversteerLightThreshold) {
						fastLightOSNum[phase]++;
					}
					else if (corner.usos > understeerHeavyThreshold) {
						fastHeavyUSNum[phase]++;
					}
					else if (corner.usos > understeerMediumThreshold) {
						fastMediumUSNum[phase]++;
					}
					else if (corner.usos > understeerLightThreshold) {
						fastLightUSNum[phase]++;
					}
				}
			}
		}

		if (calibrate) {
			output << "[Understeer.Slow]" << endl;

			output << "Entry=" << slowUSMax[0] << endl;
			output << "Apex=" << slowUSMax[1] << endl;
			output << "Exit=" << slowUSMax[2] << endl;

			output << "[Understeer.Fast]" << endl;

			output << "Entry=" << fastUSMax[0] << endl;
			output << "Apex=" << fastUSMax[1] << endl;
			output << "Exit=" << fastUSMax[2] << endl;

			output << "[Oversteer.Slow]" << endl;

			output << "Entry=" << slowOSMin[0] << endl;
			output << "Apex=" << slowOSMin[1] << endl;
			output << "Exit=" << slowOSMin[2] << endl;

			output << "[Oversteer.Fast]" << endl;

			output << "Entry=" << fastOSMin[0] << endl;
			output << "Apex=" << fastOSMin[1] << endl;
			output << "Exit=" << fastOSMin[2] << endl;
		}
		else {
			auto suspensionBottomOutsTask = async(CreateSuspensionIssues);

			output << "[Understeer.Slow.Light]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowLightUSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowLightUSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowLightUSNum[2] / slowTotalNum) << endl;
			}

			output << "[Understeer.Slow.Medium]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowMediumUSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowMediumUSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowMediumUSNum[2] / slowTotalNum) << endl;
			}

			output << "[Understeer.Slow.Heavy]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowHeavyUSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowHeavyUSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowHeavyUSNum[2] / slowTotalNum) << endl;
			}

			output << "[Understeer.Fast.Light]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastLightUSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastLightUSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastLightUSNum[2] / fastTotalNum) << endl;
			}

			output << "[Understeer.Fast.Medium]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastMediumUSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastMediumUSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastMediumUSNum[2] / fastTotalNum) << endl;
			}

			output << "[Understeer.Fast.Heavy]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastHeavyUSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastHeavyUSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastHeavyUSNum[2] / fastTotalNum) << endl;
			}

			output << "[Oversteer.Slow.Light]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowLightOSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowLightOSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowLightOSNum[2] / slowTotalNum) << endl;
			}

			output << "[Oversteer.Slow.Medium]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowMediumOSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowMediumOSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowMediumOSNum[2] / slowTotalNum) << endl;
			}

			output << "[Oversteer.Slow.Heavy]" << endl;

			if (slowTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * slowHeavyOSNum[0] / slowTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * slowHeavyOSNum[1] / slowTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * slowHeavyOSNum[2] / slowTotalNum) << endl;
			}

			output << "[Oversteer.Fast.Light]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastLightOSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastLightOSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastLightOSNum[2] / fastTotalNum) << endl;
			}

			output << "[Oversteer.Fast.Medium]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastMediumOSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastMediumOSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastMediumOSNum[2] / fastTotalNum) << endl;
			}

			output << "[Oversteer.Fast.Heavy]" << endl;

			if (fastTotalNum > 0) {
				output << "Entry=" << (int)(100.0f * fastHeavyOSNum[0] / fastTotalNum) << endl;
				output << "Apex=" << (int)(100.0f * fastHeavyOSNum[1] / fastTotalNum) << endl;
				output << "Exit=" << (int)(100.0f * fastHeavyOSNum[2] / fastTotalNum) << endl;
			}

			std::vector<SuspensionBottomOuts> suspensionBottomOuts = suspensionBottomOutsTask.get();

			writeBottomOut(output, suspensionBottomOuts, "Heavy");
			writeBottomOut(output, suspensionBottomOuts, "Medium");
			writeBottomOut(output, suspensionBottomOuts, "Light");
		}

		output.close();

		remove(dataFile.c_str());

		rename((dataFile + ".tmp").c_str(), dataFile.c_str());
	}
	catch (...) {
		try {
			output.close();
		}
		catch (...) {
		}

		// retry next round...
	}
}

string leftSounds[16];
string rightSounds[16];
string idealSounds[16];

int numLeftSounds = 0;
int numRightSounds = 0;
int numIdealSounds = 0;

int numCoordinates = 0;
float* xCoordinates = new float[256];
float* yCoordinates = new float[256];
float* distances = new float[256];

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

bool findIdealPosition(float x, float y, float* idealX, float* idealY) {
	float bestDistance = INT_MAX;
	int bestDistanceIndex = 0;

	for (int i = 0; i < numCoordinates; i++)
	{
		float curDistance = vectorLength(xCoordinates[i] - x, yCoordinates[i] - y);

		if (curDistance < distanceThreshold)
			if (curDistance < bestDistance)
			{
				bestDistance = curDistance;
				bestDistanceIndex = i;
			}
			else
			{
				*idealX = xCoordinates[bestDistanceIndex];
				*idealY = yCoordinates[bestDistanceIndex];

				return true;
			}
	}

	return false;
}

int checkCarPosition(float angle, float carX, float carY, float* gap)
{
	float idealX = 0;
	float idealY = 0;

	if (findIdealPosition(carX, carY, &idealX, &idealY)) {
		float transX = (idealX - carX);
		float transY = (idealY - carY);

		rotateBy(&transX, &transY, angle);

		*gap = abs(transX);

		if (*gap > lateralThreshold)
			return (transX < 0) ? RIGHT : LEFT;
		else
			return IDEAL;
	}
	else
		return 0;
}

int checkPosition()
{
	SPageFilePhysics* pf = (SPageFilePhysics*)m_physics.mapFileBuffer;
	SPageFileGraphicEvo* gf = (SPageFileGraphicEvo*)m_graphics.mapFileBuffer;

	float velocityX = pf->velocity[0];
	float velocityY = pf->velocity[2];
	float velocityZ = pf->velocity[1];

	if ((velocityX != 0) || (velocityY != 0) || (velocityZ != 0)) {
		float angle = vectorAngle(velocityX, velocityY);
		int carID = 0;

		for (int i = 0; i < gf->active_cars; i++)
			if ((gf->car_ids[i][0] == gf->player_car_id_a) && (gf->car_ids[i][1] == gf->player_car_id_b)) {
				carID = i;

				break;
			}

		float gap = 0;

		return checkCarPosition(vectorAngle(velocityX, velocityZ),
								gf->car_coordinates[carID][0], gf->car_coordinates[carID][2], &gap);
	}
	else
		return 0;
}

string chooseSound(int type) {
	string sound;

	switch (type) {
	case LEFT:
		sound = leftSounds[nextLeftSound];

		if (++nextLeftSound >= numLeftSounds)
			nextLeftSound = 0;

		break;
	case RIGHT:
		sound = rightSounds[nextRightSound];

		if (++nextRightSound >= numRightSounds)
			nextRightSound = 0;

		break;
	default:
		sound = idealSounds[nextIdealSound];

		if (++nextIdealSound >= numIdealSounds)
			nextIdealSound = 0;

		break;
	}

	return sound;
}

void playHint(string sound) {
	if (audioDevice != "null")
		if ((audioDevice != "") || (volume != 1))
		{
			if (player != "")
				playSound(sound, true);
			else
				sendTriggerMessage("acousticFeedback:" + sound);
		}
		else {
			PlaySoundA(NULL, NULL, SND_FILENAME);
			PlaySoundA(sound.c_str(), NULL, SND_FILENAME);
		}
}

void checkLine()
{
	int hint = checkPosition();

	if (hint != 0) {
		if (hint == IDEAL) {
			if (lastLineHint == IDEAL)
				return;
		}
		else if ((lastLineHint != IDEAL) && (getTickCount() < nextLineUpdate))
			return;

		lastLineHint = hint;

		playHint(chooseSound(hint));

		if (hint == IDEAL)
			Sleep(2000);
		else
			nextLineUpdate = getTickCount() + 1000;
	}
}

const int Start = 0;
const int Intro = 1;
const int Ready = 2;
const int Set = 3;
const int Brake = 4;
const int Release = 5;

int tIndices[256];
time_t nextUpdate = 0;
const char* triggerType = "Trigger";

string hintFile = "";

int hintGroups[256];
int hintPhases[256];
float hintDistances[256];
string hintSounds[256];
time_t lastHintsUpdate = 0;
int lastLap = 0;
int lastHint = -1;
int lastGroup = 0;
int lastPhase = Start;

void checkCoordinates() {
	SPageFilePhysics* pf = (SPageFilePhysics*)m_physics.mapFileBuffer;
	SPageFileGraphicEvo* gf = (SPageFileGraphicEvo*)m_graphics.mapFileBuffer;

	if (time(NULL) > nextUpdate) {
		float velocityX = pf->velocity[0];
		float velocityY = pf->velocity[2];
		float velocityZ = pf->velocity[1];

		if ((velocityX != 0) || (velocityY != 0) || (velocityZ != 0)) {
			int carID = 0;

			for (int i = 0; i < gf->active_cars; i++)
				if ((gf->car_ids[i][0] == gf->player_car_id_a) && (gf->car_ids[i][1] == gf->player_car_id_b)) {
					carID = i;

					break;
				}

			float coordinateX = gf->car_coordinates[carID][0];
			float coordinateY = gf->car_coordinates[carID][2];
			
			if (strcmp(triggerType, "Trigger") == 0) {
				for (int i = 0; i < numCoordinates; i++) {
					if (abs(xCoordinates[i] - coordinateX) < 20 && abs(yCoordinates[i] - coordinateY) < 20) {
						char buffer[60] = "";
						char numBuffer[60] = "";

						strcat_s(buffer, "positionTrigger:");
						_itoa_s(tIndices[i], numBuffer, 10);
						strcat_s(buffer, numBuffer);
						strcat_s(buffer, ";");
						sprintf_s(numBuffer, "%f", xCoordinates[i]);
						strcat_s(buffer, numBuffer);
						strcat_s(buffer, ";");
						sprintf_s(numBuffer, "%f", yCoordinates[i]);
						strcat_s(buffer, numBuffer);

						sendTriggerMessage(buffer);

						nextUpdate = time(NULL) + 2;

						break;
					}
				}
			}
			else {
				if (lastLap != gf->total_lap_count) {
					lastLap = gf->total_lap_count;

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

				if (bestHint > lastHint) {
					int phase = hintPhases[bestHint];
					int group = hintGroups[bestHint];

					if ((lastPhase != Start) || (phase == Intro)) {
						if ((lastGroup != group) && (phase != Intro))
							return;
						else if ((phase <= lastPhase) && (phase != Intro))
							return;

						lastHint = bestHint;
						lastGroup = group;
						lastPhase = phase;

						if (audioDevice != "null")
							if ((audioDevice != "") || (volume != 1))
							{
								if (player != "")
									playSound(hintSounds[bestHint], false);
								else
									sendTriggerMessage("acousticFeedback:" + hintSounds[bestHint]);

								nextUpdate = time(NULL) + 1;
							}
							else {
								char* sound = (char*)hintSounds[bestHint].c_str();

								PlaySoundA(NULL, NULL, SND_FILENAME | SND_ASYNC);
								PlaySoundA(sound, NULL, SND_FILENAME | SND_ASYNC);
							}
					}
				}
			}
		}
	}
}

#ifdef WIN32
#define stat _stat
#endif

int listFiles(const char* directory, const char* subDirectory, string* fileNames, int maxFiles) {
	std::filesystem::path fullPath = string(directory);

	int index = 0;

	WIN32_FIND_DATAA ffd;
	HANDLE hFind = FindFirstFileA((fullPath / string(subDirectory) / "*").string().c_str(), &ffd);

	if (INVALID_HANDLE_VALUE != hFind) {
		do
		{
			if (!(ffd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY))
				fileNames[index++] = string((fullPath / string(subDirectory) / ffd.cFileName).string());
		} while ((FindNextFileA(hFind, &ffd) != 0) && (index < maxFiles));

		FindClose(hFind);
	}

	return index;
}

void loadSounds(char* soundsDirectory)
{
	numLeftSounds = listFiles(soundsDirectory, "Left", leftSounds, 16);
	numRightSounds = listFiles(soundsDirectory, "Right", rightSounds, 16);
	numIdealSounds = listFiles(soundsDirectory, "Ideal", idealSounds, 16);
}

void loadLineHints()
{
	if ((hintFile != "") && fileExists(hintFile))
	{
		struct stat result;
		time_t mod_time = 0;

		if (stat(hintFile.c_str(), &result) == 0)
			mod_time = result.st_mtime;

		if (numCoordinates == 0 || (mod_time > lastHintsUpdate))
		{
			numCoordinates = 0;
			lastHintsUpdate = mod_time;

			std::ifstream infile(hintFile);
			string line;
			bool first = true;
			int index = 0;

			while (std::getline(infile, line))
				if (first) {
					numCoordinates = atoi(line.c_str());

					delete[] distances;
					delete[] xCoordinates;
					delete[] yCoordinates;

					distances = new float[numCoordinates];
					xCoordinates = new float[numCoordinates];
					yCoordinates = new float[numCoordinates];

					first = false;
				}
				else {
					auto parts = splitString(line, ";", 3);

					distances[index] = (float)atof(parts[0].c_str());
					xCoordinates[index] = (float)atof(parts[1].c_str());
					yCoordinates[index++] = (float)atof(parts[2].c_str());
				}
		}
	}
}

void loadTrackHints()
{
	if ((hintFile != "") && fileExists(hintFile))
	{
		struct stat result;
		time_t mod_time = 0;

		if (stat(hintFile.c_str(), &result) == 0)
			mod_time = result.st_mtime;

		if (numCoordinates == 0 || (mod_time > lastHintsUpdate))
		{
			numCoordinates = 0;
			lastHintsUpdate = mod_time;

			std::ifstream infile(hintFile);
			string line;

			while (std::getline(infile, line)) {
				auto parts = splitString(line, " ", 6);

				hintGroups[numCoordinates] = atoi(parts[0].c_str());
				if (parts[1] == "Intro" || parts[1] == "intro")
					hintPhases[numCoordinates] = Intro;
				else if (parts[1] == "Ready" || parts[1] == "ready")
					hintPhases[numCoordinates] = Ready;
				else if (parts[1] == "Set" || parts[1] == "set")
					hintPhases[numCoordinates] = Set;
				else if (parts[1] == "Brake" || parts[1] == "brake")
					hintPhases[numCoordinates] = Brake;
				else if (parts[1] == "Release" || parts[1] == "release")
					hintPhases[numCoordinates] = Release;
				xCoordinates[numCoordinates] = (float)atof(parts[2].c_str());
				yCoordinates[numCoordinates] = (float)atof(parts[3].c_str());
				hintDistances[numCoordinates] = (float)atof(parts[4].c_str());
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

int main(int argc, char* argv[])
{
	initPhysics();
	initGraphics();
	initStatic();
	
	bool positionTrigger = false;
	bool trackHints = false;
	bool lineHints = false;
	bool handlingCalibrator = false;
	bool handlingAnalyzer = false;
	const char* soundsDirectory = "";

	if (argc > 1) {
		positionTrigger = (strcmp(argv[1], "-Trigger") == 0);
		
		if (positionTrigger) {
			triggerType = "Trigger";

			for (int i = 2; i < (argc - 1); i = i + 3) {
				tIndices[numCoordinates] = atoi(argv[i]);
				xCoordinates[numCoordinates] = (float)atof(argv[i + 1]);
				yCoordinates[numCoordinates] = (float)atof(argv[i + 2]);

				if (++numCoordinates > 255)
					break;
			}
		}

		trackHints = (strcmp(argv[1], "-TrackHints") == 0);

		if (trackHints) {
			triggerType = "TrackHints";

			hintFile = argv[2];

			if (argc > 3)
				audioDevice = argv[3];

			if (argc > 4)
				volume = atof(argv[4]);

			if (argc > 5)
				player = argv[5];

			if (argc > 6)
				workingDirectory = argv[6];
		}

		lineHints = (strcmp(argv[1], "-LineHints") == 0);

		if (lineHints) {
			triggerType = "LineHints";

			hintFile = argv[2];

			loadSounds(argv[3]);

			lateralThreshold = atof(argv[4]);

			if (argc > 5)
				audioDevice = argv[5];

			if (argc > 6)
				volume = atof(argv[6]);

			if (argc > 7)
				player = argv[7];

			if (argc > 8)
				workingDirectory = argv[8];

			Sleep(10000);
		}

		handlingCalibrator = (strcmp(argv[1], "-Calibrate") == 0);
		handlingAnalyzer =  handlingCalibrator || (strcmp(argv[1], "-Analyze") == 0);

		if (handlingAnalyzer) {
			dataFile = argv[2];

			if (handlingCalibrator) {
				lowspeedThreshold = atoi(argv[3]);
				steerLock = atoi(argv[4]);
				steerRatio = atoi(argv[5]);
				wheelbase = atoi(argv[6]);
				trackWidth = atoi(argv[7]);
			}
			else {
				understeerLightThreshold = atoi(argv[3]);
				understeerMediumThreshold = atoi(argv[4]);
				understeerHeavyThreshold = atoi(argv[5]);
				oversteerLightThreshold = atoi(argv[6]);
				oversteerMediumThreshold = atoi(argv[7]);
				oversteerHeavyThreshold = atoi(argv[8]);
				lowspeedThreshold = atoi(argv[9]);
				steerLock = atoi(argv[10]);
				steerRatio = atoi(argv[11]);
				wheelbase = atoi(argv[12]);
				trackWidth = atoi(argv[13]);

				lightBottomOutThreshold = atoi(argv[14]);
				mediumBottomOutThreshold = atoi(argv[15]);
				heavyBottomOutThreshold = atoi(argv[16]);
				releaseThreshold = atof(argv[17]);
				bottomOutDuration = atoi(argv[18]);
				bottomOutGap = atoi(argv[19]);
				samplerMinSamples = atoi(argv[20]);
				deflectionMovingAverage = atoi(argv[21]);
				accelerationMovingAverage = atoi(argv[22]);

				if (argc > 23) {
					soundsDirectory = argv[23];

					if (argc > 24)
						audioDevice = argv[24];

					if (argc > 25)
						volume = atof(argv[25]);

					if (argc > 26)
						player = argv[26];

					if (argc > 27)
						workingDirectory = argv[27];
				}
			}
		}
	}

	SPageFileStaticEvo* sf = (SPageFileStaticEvo*)m_static.mapFileBuffer;
	SPageFileGraphicEvo* gf = (SPageFileGraphicEvo*)m_graphics.mapFileBuffer;
	SPageFilePhysics* pf = (SPageFilePhysics*)m_physics.mapFileBuffer;

	long counter = 0;

	while (true) {
		counter += 1;

		if ((gf->status == AC_PAUSE) || (gf->status == AC_REPLAY))
			Sleep(50);
		else if (handlingAnalyzer) {
			if (collectTelemetry(soundsDirectory, audioDevice, handlingCalibrator)) {
				if (remainder(counter, 200) == 0)
					writeTelemetry(handlingCalibrator);

				Sleep(10);
			}
			else
				break;
		}
		else if (positionTrigger) {
			checkCoordinates();

			Sleep(10);
		}
		else if (trackHints) {
			loadTrackHints();

			checkCoordinates();

			Sleep(10);
		}
	}

	dismiss(m_graphics);
	dismiss(m_physics);
	dismiss(m_static);

	return 0;
}