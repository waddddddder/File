import 'package:flutter/material.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:battery_optimization_permission/battery_optimization_permission.dart';

const Color wakeOrange = Color(0xFFD96200);
const Color wakeBlack = Color(0xFF121212);
const Color wakeSurface = Color(0xFF1E1E1E);

void main() => runApp(const WakeApp());

class WakeApp extends StatelessWidget {
  const WakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Wake',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: wakeBlack,
        colorScheme:
            const ColorScheme.dark(primary: wakeOrange, surface: wakeSurface),
      ),
      home: const OnboardingGuard(),
    );
  }
}

// --- GLOBAL STATE ---
enum RepeatMode { off, daily, weekdays }

class AlarmTone {
  final String file;
  final String label;
  const AlarmTone(this.file, this.label);
}

const List<AlarmTone> alarmTones = [
  AlarmTone("alarm1.wav", "Siren"),
  AlarmTone("alarm2.mp3", "Classic"),
  AlarmTone("alarm3.mp3", "Soothing wake-up"),
  AlarmTone("alarm4.mp3", "Vintage"),
  AlarmTone("alarm5.wav", "Bounce"),
];

class AppState {
  static final AppState _instance = AppState._internal();
  factory AppState() => _instance;
  AppState._internal();

  int minutesBeforeEvent = 120;
  bool isAlarmActive = true;
  bool repeatEnabled = false;
  RepeatMode repeatMode = RepeatMode.off;
  bool skipWeekends = false;
  String selectedAlarm = 'alarm1.wav';
  DateTime? eventTime;
  String eventTitle = "Searching...";
}

final appState = AppState();

// --- 1. ENHANCED ONBOARDING GUARD ---
class OnboardingGuard extends StatefulWidget {
  const OnboardingGuard({super.key});
  @override
  State<OnboardingGuard> createState() => _OnboardingGuardState();
}

class _OnboardingGuardState extends State<OnboardingGuard> {
  bool _hasAccepted = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  _checkStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _hasAccepted = prefs.getBool('tc_accepted') ?? false;
      _isLoading = false;
    });
  }

  Future<void> _requestBatteryOptimization() async {
    // This is the new command from the 'battery_optimization_permission' package
    await BatteryOptimizationPermission.requestIgnoreBatteryOptimizations();
  }

  _accept() async {
    var status = await Permission.calendarFullAccess.request();

    // Safety check for asynchronous gaps
    if (!mounted) return;

    if (status.isGranted) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('tc_accepted', true);
      setState(() => _hasAccepted = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Calendar access is required to find your events."),
          backgroundColor: wakeOrange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator(color: wakeOrange)));
    }
    if (_hasAccepted) return const HomePage();

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text("Wake.",
                style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: wakeOrange)),
            const SizedBox(height: 30),
            const Text("CRITICAL SETUP",
                style:
                    TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _setupStep(
                      "1. Calendar Access",
                      "Allows Wake to scan your schedule and set alarms automatically.",
                      Icons.calendar_today,
                    ),
                    _setupStep(
                      "2. Battery Optimization",
                      "Android will kill this app to save power unless you set it to 'Unrestricted'.",
                      Icons.battery_alert,
                      action: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: wakeSurface),
                        onPressed: _requestBatteryOptimization,
                        child: const Text("OPEN SETTINGS",
                            style: TextStyle(color: wakeOrange)),
                      ),
                    ),
                    const Text(
                      "By proceeding, you agree that alarms may not sound if the device is powered off or battery is dead.",
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: wakeOrange, foregroundColor: Colors.white),
                onPressed: _accept,
                child: const Text("ALLOW ACCESS & START",
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _setupStep(String title, String desc, IconData icon,
      {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Column(
        children: [
          Icon(icon, color: wakeOrange, size: 30),
          const SizedBox(height: 10),
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 5),
          Text(desc,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 10), child: action),
          const Divider(color: Colors.white10, height: 30),
        ],
      ),
    );
  }
}

// --- 2. BRANDED HOME PAGE ---
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                border: Border.all(color: wakeOrange, width: 10),
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Text(
                "W",
                style: TextStyle(
                    fontSize: 100,
                    fontWeight: FontWeight.w900,
                    color: wakeOrange,
                    height: 1),
              ),
            ),
            const SizedBox(height: 30),
            const Text("Wake.",
                style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            const Text("CALENDAR-DRIVEN ALARM",
                style: TextStyle(color: Colors.white38, letterSpacing: 2)),
            const SizedBox(height: 60),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: wakeOrange,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (context) => const AlarmScreen())),
              child: const Text("VIEW ALARM",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: wakeSurface,
        child: const Icon(Icons.settings, color: Colors.white),
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (context) => const SettingsPage())),
      ),
    );
  }
}

// --- 3. ALARM SCREEN WITH WAKELOCK ---
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});
  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final DeviceCalendarPlugin _calendarPlugin = DeviceCalendarPlugin();
  DateTime? _alarmTime;
  String _status = "Initializing...";
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) => _checkAlarm());
    _loadRepeatSettings();
    _syncCalendar();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audioPlayer.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  void _checkAlarm() {
    setState(() {});
    if (_alarmTime != null && appState.isAlarmActive) {
      final now = DateTime.now();
      if (now.hour == _alarmTime!.hour && now.minute == _alarmTime!.minute) {
        _triggerAlarm();
      }
    }
  }

  void _triggerAlarm() async {
    if (_audioPlayer.state != PlayerState.playing) {
      await _audioPlayer.play(AssetSource(appState.selectedAlarm));
      setState(() {});
    }
  }

  Event? _findNextEvent(List<Event> events) {
    final validEvents = events.where((e) => e.start != null).toList();
    if (validEvents.isEmpty) return null;
    validEvents.sort((a, b) => a.start!.compareTo(b.start!));

    if (appState.repeatEnabled &&
        (appState.repeatMode == RepeatMode.weekdays || appState.skipWeekends)) {
      return validEvents.firstWhere(
          (e) => e.start!.toLocal().weekday < DateTime.saturday,
          orElse: () => validEvents.first);
    }
    return validEvents.first;
  }

  Future<void> _syncCalendar() async {
    setState(() => _status = "Scanning Calendars...");
    var status = await Permission.calendarFullAccess.status;
    if (!status.isGranted) {
      status = await Permission.calendarFullAccess.request();
    }

    if (!status.isGranted) {
      if (mounted) setState(() => _status = "Permission Denied");
      return;
    }

    final calendars = await _calendarPlugin.retrieveCalendars();
    if (calendars.isSuccess && calendars.data != null) {
      final now = DateTime.now();
      List<Event> allEvents = [];

      for (var cal in calendars.data!) {
        final events = await _calendarPlugin.retrieveEvents(
            cal.id,
            RetrieveEventsParams(
                startDate: now, endDate: now.add(const Duration(days: 2))));
        if (events.isSuccess && events.data != null) {
          allEvents.addAll(events.data!);
        }
      }

      final next = _findNextEvent(allEvents);
      if (next != null) {
        if (mounted) {
          setState(() {
            appState.eventTime = next.start?.toLocal();
            appState.eventTitle = next.title ?? "Meeting";
            _alarmTime = appState.eventTime!
                .subtract(Duration(minutes: appState.minutesBeforeEvent));
            _status = "Sync Successful";
          });
        }
      } else {
        if (mounted) setState(() => _status = "No upcoming events");
      }
    }
  }

  Future<void> _loadRepeatSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      appState.repeatEnabled = prefs.getBool('repeatEnabled') ?? false;
      appState.repeatMode = RepeatMode.values[
          prefs.getInt('repeatMode') ?? RepeatMode.off.index];
      appState.skipWeekends = prefs.getBool('skipWeekends') ?? false;
    });
  }

  Widget _buildAlarmTab(bool isRinging) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(DateFormat('HH:mm:ss').format(DateTime.now()),
              style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w100)),
          const SizedBox(height: 20),
          Text(_status.toUpperCase(),
              style:
                  const TextStyle(color: Colors.white38, letterSpacing: 1)),
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
                color: wakeSurface, borderRadius: BorderRadius.circular(30)),
            child: Column(
              children: [
                const Text("NEXT ALARM",
                    style: TextStyle(
                        color: wakeOrange, fontWeight: FontWeight.bold)),
                Text(
                    _alarmTime != null
                        ? DateFormat('HH:mm').format(_alarmTime!)
                        : "--:--",
                    style: const TextStyle(
                        fontSize: 70, fontWeight: FontWeight.bold)),
                Text(appState.eventTitle,
                    style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 10),
                Text(
                  "Reminds ${appState.minutesBeforeEvent} minutes before event",
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Text(
                  appState.repeatEnabled
                      ? 'Repeat: ${appState.repeatMode == RepeatMode.daily ? 'Daily' : 'Weekdays only'}${appState.skipWeekends ? ' (skip weekends)' : ''}'
                      : 'Repeat: Off',
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
              ],
            ),
          ),
          if (isRinging)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color.fromARGB(255, 116, 93, 91),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  _audioPlayer.stop();
                  setState(() {
                    appState.isAlarmActive = false;
                  });
                },
                child: const Text("STOP ALARM",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRepeatSettings() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ListView(
        children: [
          const Text("Repeat Settings",
              style: TextStyle(
                  color: wakeOrange,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          SwitchListTile(
            title: const Text("Repeat Alarm"),
            subtitle: const Text("Enable repeat behavior for the current alarm"),
            value: appState.repeatEnabled,
            activeThumbColor: MaterialStateColor.resolveWith((_) => wakeOrange),
            onChanged: (value) async {
              final prefs = await SharedPreferences.getInstance();
              setState(() {
                appState.repeatEnabled = value;
                if (!appState.repeatEnabled) {
                  appState.repeatMode = RepeatMode.off;
                }
              });
              await prefs.setBool('repeatEnabled', appState.repeatEnabled);
              await prefs.setInt('repeatMode', appState.repeatMode.index);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<RepeatMode>(
            initialValue: appState.repeatMode,
            decoration: const InputDecoration(
              labelText: 'Repeat pattern',
              filled: true,
              fillColor: wakeSurface,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: RepeatMode.off, child: Text('Off')),
              DropdownMenuItem(value: RepeatMode.daily, child: Text('Daily')),
              DropdownMenuItem(value: RepeatMode.weekdays, child: Text('Weekdays')),
            ],
            onChanged: appState.repeatEnabled
                ? (value) async {
                    if (value == null) return;
                    final prefs = await SharedPreferences.getInstance();
                    setState(() {
                      appState.repeatMode = value;
                    });
                    await prefs.setInt('repeatMode', appState.repeatMode.index);
                  }
                : null,
          ),
          const SizedBox(height: 20),
          SwitchListTile(
            title: const Text("Skip weekends"),
            subtitle: const Text(
                "Avoid weekend alarms when repeat is enabled."),
            value: appState.skipWeekends,
            activeThumbColor: MaterialStateColor.resolveWith((_) => wakeOrange),
            onChanged: appState.repeatEnabled
                ? (value) async {
                    final prefs = await SharedPreferences.getInstance();
                    setState(() {
                      appState.skipWeekends = value;
                    });
                    await prefs.setBool('skipWeekends', value);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isRinging = _audioPlayer.state == PlayerState.playing;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Alarm'),
          actions: [
            IconButton(
                icon: const Icon(Icons.sync, color: wakeOrange),
                onPressed: _syncCalendar)
          ],
          bottom: const TabBar(
            indicatorColor: wakeOrange,
            tabs: [
              Tab(text: 'Alarm'),
              Tab(text: 'Repeat'),
            ],
          ),
        ),
        body: TabBarView(children: [_buildAlarmTab(isRinging), _buildRepeatSettings()]),
      ),
    );
  }
}

// --- 4. SETTINGS PAGE ---
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _currentAlarm = "alarm1.wav";
  int _minutesBeforeEvent = 120;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  _load() async {
    final prefs = await SharedPreferences.getInstance();
    String saved = prefs.getString('selectedAlarm') ?? "alarm1.wav";
    int minutes = prefs.getInt('minutesBeforeEvent') ?? appState.minutesBeforeEvent;
    if (mounted) {
      setState(() {
        _currentAlarm = saved;
        _minutesBeforeEvent = minutes;
        appState.selectedAlarm = saved;
        appState.minutesBeforeEvent = minutes;
      });
    }
  }

  Future<void> _setAlarmTone(String fileName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selectedAlarm', fileName);
    setState(() {
      _currentAlarm = fileName;
      appState.selectedAlarm = fileName;
    });
  }

  Future<void> _setMinutesBeforeEvent(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('minutesBeforeEvent', minutes);
    setState(() {
      _minutesBeforeEvent = minutes;
      appState.minutesBeforeEvent = minutes;
    });
  }

  void _playPreview(String fileName) async {
    await _audioPlayer.stop();
    await _audioPlayer.play(AssetSource(fileName));
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) _audioPlayer.stop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text("Alarm Tone",
              style: TextStyle(
                  color: wakeOrange,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...alarmTones.map((tone) {
            return RadioListTile<String>(
              value: tone.file,
              groupValue: _currentAlarm,
              title: Text(tone.label),
              subtitle: Text(tone.file),
              activeColor: wakeOrange,
              secondary: IconButton(
                icon: const Icon(Icons.play_arrow, color: wakeOrange),
                onPressed: () => _playPreview(tone.file),
              ),
              onChanged: (value) {
                if (value != null) {
                  _setAlarmTone(value);
                  _playPreview(value);
                }
              },
            );
          }),
          const SizedBox(height: 20),
          ListTile(
            title: const Text("Alarm lead time"),
            subtitle: Text("Notify $_minutesBeforeEvent minutes before event"),
            trailing: DropdownButton<int>(
              value: _minutesBeforeEvent,
              onChanged: (val) {
                if (val != null) {
                  _setMinutesBeforeEvent(val);
                }
              },
              items: const [
                DropdownMenuItem(value: 5, child: Text('5 min')),
                DropdownMenuItem(value: 10, child: Text('10 min')),
                DropdownMenuItem(value: 15, child: Text('15 min')),
                DropdownMenuItem(value: 30, child: Text('30 min')),
                DropdownMenuItem(value: 60, child: Text('60 min')),
                DropdownMenuItem(value: 120, child: Text('120 min')),
                DropdownMenuItem(value: 180, child: Text('180 min')),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 40),
          ListTile(
            leading: const Icon(Icons.description, color: wakeOrange),
            title: const Text("Open source licenses"),
            subtitle:
                const Text("View third-party licenses used by Wake."),
            onTap: () {
              showLicensePage(
                context: context,
                applicationName: 'Wake',
                applicationVersion: '1.0.0',
              );
            },
          ),
        ],
      ),
    );
  }
}
