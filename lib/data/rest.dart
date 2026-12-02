import 'dart:typed_data';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzd;
import 'package:timezone/timezone.dart' as tz;

/// Rest timer based on an end timestamp, so it stays right through screen lock.
/// The alert itself is an Android scheduled notification.
class RestTimer extends ChangeNotifier with WidgetsBindingObserver {
  final _n = FlutterLocalNotificationsPlugin();
  DateTime? endsAt;
  int total = 0;
  Timer? _t;
  bool _ready = false, _asked = false, _observing = false;
  bool _foreground = true;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _init() async {
    if (_ready) return;
    tzd.initializeTimeZones();
    await _n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notify')));
    _ready = true;
  }

  /// Asked at the first workout, never at launch.
  Future<void> askPermission() async {
    if (_asked) return;
    _asked = true;
    try {
      await _init();
      await _android?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<bool> canBeExact() async {
    try {
      await _init();
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> askExact() async {
    try {
      await _init();
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _foreground = state == AppLifecycleState.resumed;

  int get left => endsAt == null ? 0 : math.max(0, (endsAt!.difference(DateTime.now()).inMilliseconds / 1000).ceil());
  bool get running => endsAt != null;

  void start(int seconds) {
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    total = seconds;
    endsAt = DateTime.now().add(Duration(seconds: seconds));
    _run();
  }

  void add(int s) {
    if (endsAt == null) return;
    endsAt = endsAt!.add(Duration(seconds: s));
    total = math.max(1, total + s);
    if (left <= 0) return stop();
    _run();
  }

  void _run() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (left <= 0) {
        final onTime = DateTime.now().difference(endsAt!).inSeconds < 3;
        _t?.cancel();
        endsAt = null;
        if (_foreground && onTime) {
          HapticFeedback.heavyImpact();
          Future.delayed(const Duration(milliseconds: 250), HapticFeedback.heavyImpact);
        }
      }
      notifyListeners();
    });
    _schedule();
    notifyListeners();
  }

  void stop() {
    _t?.cancel();
    endsAt = null;
    if (_ready) _n.cancel(id: 1).catchError((_) {});
    notifyListeners();
  }

  Future<void> _schedule() async {
    final end = endsAt;
    if (end == null) return;
    try {
      await _init();
      final exact = await canBeExact();
      await _n.cancel(id: 1);
      if (endsAt != end || end.isBefore(DateTime.now())) return;
      await _n.zonedSchedule(
        id: 1,
        title: 'Rest over',
        body: 'Time for your next set.',
        scheduledDate: tz.TZDateTime.from(end, tz.UTC),
        androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails('rest', 'Rest timer',
                channelDescription: 'Tells you when your rest is over',
                importance: Importance.max,
                priority: Priority.high,
                category: AndroidNotificationCategory.alarm,
                vibrationPattern: Int64List.fromList([0, 300, 150, 300]),
                timeoutAfter: 60000)),
      );
    } catch (_) {
      // The on-screen timer still works if notifications are unavailable.
    }
  }
}
