import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'catalog.dart';
import 'models.dart';
import 'planner.dart';
import 'rest.dart';

const schemaVersion = 1;

enum DayKind { lift, walk, rest }

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// All app data. One versioned JSON document, used for autosave and backup.
class Store extends ChangeNotifier {
  Profile? profile;
  List<Routine> routines = [];
  List<String> week = []; // routine ids in training order
  List<int> trainDays = []; // weekdays, 1 is Monday. Empty follows the plan's size.
  Set<String> walks = {}; // days a walk or rest was ticked, as dayKey
  int cursor = 0;
  DateTime planStart = DateTime.now();
  List<Workout> history = []; // oldest first
  Workout? active;
  List<BodyEntry> body = [];
  List<Exercise> custom = [];
  String theme = 'system';
  bool showRir = false;
  bool toured = false; // has seen the introduction
  bool loadFailed = false;
  late final rest = RestTimer();

  File? _file;
  Timer? _pending;
  Future<void> _writing = Future.value();

  Future<void> load({File? file}) async {
    _file = file ?? File('${(await getApplicationDocumentsDirectory()).path}/fulcrum.json');
    for (final f in [_file!, File('${_file!.path}.bak')]) {
      if (!await f.exists()) continue;
      try {
        apply(jsonDecode(await f.readAsString()));
        return;
      } catch (_) {
        loadFailed = true;
        // Keep the unreadable copy so nothing is lost.
        try {
          await f.copy('${f.path}.damaged');
        } catch (_) {}
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'app': 'fulcrum', 'version': schemaVersion, 'profile': profile?.toJson(),
        'routines': [for (final r in routines) r.toJson()], 'week': week, 'trainDays': trainDays, 'walks': [...walks], 'cursor': cursor,
        'planStart': planStart.toIso8601String(), 'history': [for (final w in history) w.toJson()],
        'active': active?.toJson(), 'body': [for (final b in body) b.toJson()],
        'custom': [for (final e in custom) e.toJson()], 'theme': theme, 'showRir': showRir, 'toured': toured,
      };

  /// Parses everything before assigning, so a bad file changes nothing.
  void apply(Map<String, dynamic> j) {
    if (j['app'] != 'fulcrum') throw const FormatException('This is not a Fulcrum backup file.');
    if ((j['version'] as int) > schemaVersion) throw const FormatException('This backup is from a newer version of Fulcrum. Update the app first.');
    final p = j['profile'] == null ? null : Profile.from(j['profile']);
    final r = [for (final x in j['routines']) Routine.from(x)];
    final w = List<String>.from(j['week']);
    final h = [for (final x in j['history']) Workout.from(x)];
    final a = j['active'] == null ? null : Workout.from(j['active']);
    final b = [for (final x in j['body']) BodyEntry.from(x)];
    final c = [for (final x in j['custom']) Exercise.customFrom(x)];
    profile = p;
    routines = r;
    week = w;
    trainDays = [for (final d in j['trainDays'] ?? const []) if (d is int && d > 0 && d < 8) d];
    walks = {for (final d in j['walks'] ?? const []) '$d'};
    cursor = j['cursor'] ?? 0;
    planStart = DateTime.parse(j['planStart']);
    history = h;
    active = a;
    body = b;
    custom = c;
    theme = j['theme'] ?? 'system';
    showRir = j['showRir'] ?? false;
    toured = j['toured'] ?? false;
    if (j['trainDays'] == null) _restoreDays();
    _recordCache = null;
    notifyListeners();
  }

  /// Earlier versions cut 5 and 6 day plans down to 4 for newer lifters.
  void _restoreDays() {
    final p = profile;
    if (p == null || p.days < 5 || p.tier > 1) return;
    final old = generatePlan(Profile.from(p.toJson())..days = 4);
    if (week.join() != [for (final r in old) r.id].join()) return;
    final ids = [for (final n in split(p)) 'gen_${n.replaceAll(' ', '_')}'];
    final untouched = old.every((r) => jsonEncode(r.toJson()) == jsonEncode(routine(r.id)?.toJson()));
    final plan = generatePlan(p);
    if (untouched) {
      routines = [...plan, ...routines.where((r) => !r.id.startsWith('gen_'))];
    } else if (p.days == 5) {
      // Keep the user's changes and add only what is missing.
      routines = [...routines, ...plan.where((r) => routine(r.id) == null)];
    } else {
      return;
    }
    week = ids;
  }

  /// Call after any change: redraws and saves shortly after.
  void touch() {
    _recordCache = null;
    notifyListeners();
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 250), flush);
  }

  Future<void> flush() {
    _pending?.cancel();
    return _writing = _writing.then((_) => _write()).catchError((_) {});
  }

  Future<void> _write() async {
    final f = _file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(toJson()), flush: true);
    if (await f.exists()) await f.copy('${f.path}.bak');
    await tmp.rename(f.path);
  }

  /// Forgets everything and deletes every file the app wrote.
  Future<void> eraseAll() async {
    rest.stop();
    apply(Store().toJson());
    loadFailed = false;
    _pending?.cancel();
    final f = _file;
    if (f == null) return;
    await (_writing = _writing.then((_) async {
      for (final x in ['', '.tmp', '.bak', '.damaged', '.bak.damaged']) {
        final d = File('${f.path}$x');
        if (await d.exists()) await d.delete();
      }
    }));
    try {
      // Backups made for sharing, and files picked for a restore.
      await for (final x in (await getTemporaryDirectory()).list()) {
        await x.delete(recursive: true);
      }
    } catch (_) {}
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  List<Exercise> get all => [...custom.where((e) => !e.removed), ...builtIn];

  /// Adds a user's exercise, or replaces the one with the same id.
  void saveCustom(Exercise e) {
    final i = custom.indexWhere((x) => x.id == e.id);
    i < 0 ? custom.add(e) : custom[i] = e;
    touch();
  }

  List<Routine> routinesWith(String id) => routines.where((r) => r.items.any((i) => i.ex == id)).toList();

  /// Takes a user's exercise out of the library and routines. Logged sets stay.
  /// Returns a function that puts everything back.
  VoidCallback removeCustom(Exercise e) {
    final before = {for (final r in routinesWith(e.id)) r: [...r.items]};
    e.removed = true;
    for (final r in before.keys) {
      r.items.removeWhere((i) => i.ex == e.id);
    }
    touch();
    return () {
      e.removed = false;
      before.forEach((r, items) => r.items = items);
      touch();
    };
  }
  Exercise? ex(String id) => builtInById[id] ?? custom.where((e) => e.id == id).firstOrNull;
  Routine? routine(String id) => routines.where((r) => r.id == id).firstOrNull;

  void installPlan(Profile p) {
    profile = p;
    // Replace the generated plan, keep routines the user made.
    routines = [...generatePlan(p), ...routines.where((r) => !r.id.startsWith('gen_'))];
    week = [for (final n in split(p)) 'gen_${n.replaceAll(' ', '_')}'];
    if (trainDays.length != week.length) trainDays = [];
    cursor = 0;
    planStart = DateTime.now();
    if (body.isEmpty) body.add(BodyEntry(DateTime.now(), p.kg, waist: p.waist));
    touch();
  }

  Routine? get next {
    final ids = week.where((w) => routine(w) != null).toList();
    return ids.isEmpty ? routines.firstOrNull : routine(ids[cursor % ids.length]);
  }

  /// Weekdays to train on.
  List<int> get weekdays => trainDays.isNotEmpty
      ? ([...trainDays]..sort())
      : switch (week.where((w) => routine(w) != null).length) {
          0 => const [],
          1 => const [1],
          2 => const [1, 4],
          3 => const [1, 3, 5],
          4 => const [1, 2, 4, 5],
          5 => const [1, 2, 3, 5, 6],
          6 => const [1, 2, 3, 4, 5, 6],
          _ => const [1, 2, 3, 4, 5, 6, 7],
        };

  /// The workout planned for a day, or null. Workouts keep their order, so a
  /// missed one moves to the next training day.
  Routine? plannedOn(DateTime day, {DateTime? now}) {
    final ids = week.where((w) => routine(w) != null).toList(), wd = weekdays;
    if (ids.isEmpty || !wd.contains(day.weekday)) return null;
    // UTC, so every day is 24 hours long.
    DateTime u(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    var from = u(today).add(Duration(days: trainedDays.contains(today) ? 1 : 0));
    if (u(planStart).isAfter(from)) from = u(planStart);
    final gap = u(day).difference(from).inDays;
    if (gap < 0) return null;
    var n = gap ~/ 7 * wd.length;
    for (var i = 0; i < gap % 7; i++) {
      if (wd.contains(from.add(Duration(days: i)).weekday)) n++;
    }
    return routine(ids[(cursor + n) % ids.length]);
  }

  /// Puts the week in a new order, given as old positions. The next workout stays next.
  void setWeek(List<int> order) {
    final ids = week.where((w) => routine(w) != null).toList();
    final at = ids.isEmpty ? 0 : cursor % ids.length;
    week = [for (final i in order) ids[i]];
    cursor = order.indexOf(at);
    touch();
  }

  /// Past logs of an exercise, newest first.
  List<ExLog> logsOf(String id) => [
        for (final w in history.reversed)
          for (final e in w.items)
            if (e.ex == id && e.work.isNotEmpty) e
      ];

  /// 1 on the day the plan starts, below 1 before it.
  int planDay(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(planStart.year, planStart.month, planStart.day)).inDays + 1;

  /// What a day is for. The last day without a workout is for rest, the others for a walk.
  DayKind kindOf(DateTime d) {
    final wd = weekdays;
    if (wd.isEmpty || wd.contains(d.weekday)) return DayKind.lift;
    return [1, 2, 3, 4, 5, 6, 7].lastWhere((x) => !wd.contains(x)) == d.weekday ? DayKind.rest : DayKind.walk;
  }

  int get planWeek => math.max(0, planDay(DateTime.now()) - 1) ~/ 7;
  bool get returning => profile?.level == 4 && planWeek < 3;
  bool get deloadDue {
    if (profile == null || returning) return false;
    final every = profile!.tier == 2 ? 6 : 9;
    return planWeek > 0 && planWeek % every == every - 1;
  }

  ExLog makeLog(PlanItem i) {
    final e = ex(i.ex);
    final past = logsOf(i.ex);
    if (e == null) return ExLog(i.ex, []);
    final (kg, _) = suggestLoad(e, profile, past, i.hi, i.lo);
    final prev = past.isEmpty ? <SetLog>[] : past.first.work.toList();
    var sets = i.sets, load = kg;
    if (returning) {
      sets = math.max(1, (sets * returnVolume(planWeek)).round());
    } else if (deloadDue) {
      sets = math.max(1, (sets / 2).round());
    }
    return ExLog(
        i.ex,
        [
          for (var n = 0; n < sets; n++)
            SetLog(load, prev.isEmpty ? i.lo : (load > prev.map((s) => s.kg).reduce(math.max) ? i.lo : prev[math.min(n, prev.length - 1)].reps))
        ],
        lo: i.lo, hi: i.hi, rest: i.rest, superset: i.superset);
  }

  Workout startWorkout(Routine? r) {
    active = Workout(newId(), r?.name ?? 'Quick workout', DateTime.now(), [for (final i in r?.items ?? <PlanItem>[]) makeLog(i)], routine: r?.id);
    touch();
    return active!;
  }

  /// Saves the active workout and returns records set in it.
  List<String> finishWorkout() {
    final w = active!;
    w.end = DateTime.now();
    for (final e in w.items) {
      e.sets.removeWhere((s) => !s.done);
    }
    w.items.removeWhere((e) => e.sets.isEmpty);
    final prs = <String>[];
    for (final e in w.items) {
      final name = ex(e.ex)?.name ?? '';
      final old = records(e.ex);
      if (old == null) continue;
      final now = _best([e]);
      if (now.$1 > old.$1) prs.add('$name: heaviest set');
      if (now.$2 > old.$2 + .01) prs.add('$name: estimated 1-rep max');
      if (now.$3 > old.$3) prs.add('$name: most volume');
      if (now.$1 == 0 && now.$4 > old.$4) prs.add('$name: most reps');
    }
    if (w.items.isNotEmpty) {
      history.add(w);
      final ids = week.where((x) => routine(x) != null).toList();
      if (ids.isNotEmpty && w.routine == ids[cursor % ids.length]) cursor++;
    }
    active = null;
    rest.stop();
    touch();
    flush();
    return prs;
  }

  (double, double, double, int) _best(List<ExLog> logs) {
    var kg = 0.0, e1 = 0.0, vol = 0.0, reps = 0;
    for (final l in logs) {
      var v = 0.0;
      for (final s in l.work) {
        kg = math.max(kg, s.kg);
        e1 = math.max(e1, s.e1rm);
        reps = math.max(reps, s.reps);
        v += s.kg * s.reps;
      }
      vol = math.max(vol, v);
    }
    return (kg, e1, vol, reps);
  }

  Map<String, (double, double, double, int)?>? _recordCache;

  /// Heaviest, estimated 1RM, best session volume, most reps.
  (double, double, double, int)? records(String id) {
    final c = _recordCache ??= {};
    if (!c.containsKey(id)) {
      final l = logsOf(id);
      c[id] = l.isEmpty ? null : _best(l);
    }
    return c[id];
  }

  Set<DateTime> get trainedDays => {for (final w in history) DateUtils.dateOnly(w.start)};

  int get weekStreak {
    DateTime monday(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));
    final weeks = {for (final w in history) monday(w.start)};
    var m = monday(DateTime.now()), n = 0;
    if (!weeks.contains(m)) m = monday(DateTime(m.year, m.month, m.day - 3));
    while (weeks.contains(m)) {
      n++;
      m = monday(DateTime(m.year, m.month, m.day - 3));
    }
    return n;
  }

  // Display units
  bool get lb => profile?.lb ?? false;
  String get unit => lb ? 'lb' : 'kg';
  double show(double kg) => lb ? kg * 2.2046226 : kg;
  double read(double v) => lb ? v / 2.2046226 : v;
  String fmt(double kg) => num1(show(kg));
}

String num1(double v) {
  final r = (v * 100).round() / 100;
  if (r == r.roundToDouble()) return r.toStringAsFixed(0);
  final s = r.toStringAsFixed(2);
  return s.endsWith('0') ? r.toStringAsFixed(1) : s;
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static Store read(BuildContext c) => c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
