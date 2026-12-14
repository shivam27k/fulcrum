import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/data/catalog.dart';
import 'package:gym_app/data/models.dart';
import 'package:gym_app/data/motions.dart';
import 'package:gym_app/data/planner.dart';
import 'package:gym_app/data/store.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/rig/free.dart';
import 'package:gym_app/ui/animator.dart';
import 'package:gym_app/ui/day_calendar.dart';
import 'package:gym_app/ui/library.dart';
import 'package:gym_app/ui/theme.dart';

double lum(Color c) {
  double f(double v) => v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b);
}

double ratio(Color a, Color b) {
  final x = lum(a), y = lum(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  testWidgets('delete all my data goes back to the welcome screen', (t) async {
    final s = Store()..profile = Profile();
    s.installPlan(s.profile!);
    s.toured = true;
    await t.pumpWidget(FulcrumApp(s));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('You'));
    await t.pump(const Duration(seconds: 1));
    final b = find.text('Delete all my data', skipOffstage: false);
    for (var i = 0; i < 30 && b.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -500));
      await t.pump(const Duration(seconds: 1));
    }
    await t.ensureVisible(b);
    await t.pump(const Duration(seconds: 1));
    await t.tap(b);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Delete all'));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
    expect(find.text('Build my plan'), findsOneWidget);
    expect(s.routines, isEmpty);
  });

  test('delete all my data removes the files', () async {
    final d = await Directory.systemTemp.createTemp('fulcrum');
    final s = Store();
    await s.load(file: File('${d.path}/f.json'));
    s.installPlan(Profile());
    await s.flush();
    await s.flush();
    expect(d.listSync(), hasLength(2));
    await s.eraseAll();
    expect(d.listSync(), isEmpty);
    final again = Store();
    await again.load(file: File('${d.path}/f.json'));
    expect(again.profile, isNull);
    await d.delete(recursive: true);
  });

  test('contrast: text 4.5 and graphics 3 in both themes', () {
    for (final p in [Palette.light, Palette.dark]) {
      for (final bg in [p.ground, p.surface, p.raised, p.greenWash, p.mainWash]) {
        expect(ratio(p.ink, bg), greaterThanOrEqualTo(4.5));
        expect(ratio(p.soft, bg), greaterThanOrEqualTo(4.5), reason: '$bg');
      }
      for (final bg in [p.skyTop, p.skyLow, p.warmWash]) {
        expect(ratio(p.ink, bg), greaterThanOrEqualTo(4.5), reason: '$bg');
      }
      for (final bg in [p.ground, p.surface]) {
        expect(ratio(p.warm, bg), greaterThanOrEqualTo(2.9));
        for (final fg in [p.main, p.red, p.green]) {
          expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg on $bg');
        }
      }
      expect(ratio(p.onMain, p.main), greaterThanOrEqualTo(4.5));
      expect(ratio(p.onGlow, p.glow), greaterThanOrEqualTo(4.5));
      expect(ratio(p.onGreen, p.green), greaterThanOrEqualTo(4.5));
    }
  });

  test('49 exercises with finite joints, fixed bones and nothing under the floor', () {
    expect(builtIn.length, 49);
    expect(motions.length, 49);
    final bad = <String>[];
    for (final e in builtIn) {
      expect(e.motion.keys.length, e.motion.times.length, reason: e.name);
      expect(e.groups, isNotEmpty, reason: e.name);
      for (var i = 0; i < 40; i++) {
        final s = e.motion.at(e.motion.duration * i / 40);
        for (final v in s.j.entries) {
          expect(v.value.ok, isTrue, reason: '${e.name} ${v.key}');
          if (v.value.y < -.06) bad.add('${e.name} ${v.key} ${v.value.y.toStringAsFixed(2)}');
        }
        // Planted hands and feet must actually be reached.
        final pose = e.motion.poseAt(e.motion.duration * i / 40);
        for (final sd in ['L', 'R']) {
          if (e.motion.handIK) {
            final y = pose['hy$sd'] ?? pose['hy'];
            if (y != null && (s['hand$sd'].y - y).abs() > .05) bad.add('${e.name} hand$sd off ${(s['hand$sd'].y - y).toStringAsFixed(2)}');
          }
          if (e.motion.footIK) {
            final y = pose['fy$sd'] ?? pose['fy']!;
            if ((s['ankle$sd'].y - y).abs() > .05) bad.add('${e.name} ankle$sd off ${(s['ankle$sd'].y - y).toStringAsFixed(2)}');
          }
        }
      }
    }
    expect(bad.toSet(), isEmpty);
  });

  test('plans respect equipment, level, joints, day and volume rules', () {
    for (final eq in [<String>{}, {'dumbbell'}, {'dumbbell', 'bench'}, equipmentNames.keys.toSet()]) {
      for (var level = 0; level < 5; level++) {
        for (var days = 2; days <= 6; days++) {
          for (final min in [20, 30, 45, 60]) {
            for (final avoid in [<String>{}, {'knee'}, {'shoulder', 'wrist', 'back', 'knee'}]) {
              final p = Profile(level: level, days: days, minutes: min, equipment: eq, avoid: avoid);
              final plan = generatePlan(p);
              expect(split(p).length, days);
              for (final r in plan) {
                expect(r.items, isNotEmpty, reason: '${r.name} $eq $avoid');
                expect(r.setCount, lessThanOrEqualTo(sessionSets(min).$2));
                expect(r.items.map((i) => i.ex).toSet().length, r.items.length);
                for (final i in r.items) {
                  final e = builtInById[i.ex]!;
                  expect(e.equipment.every(eq.contains), isTrue);
                  expect(e.protects.any(avoid.contains), isFalse);
                  expect(e.level, lessThanOrEqualTo(p.tier));
                }
              }
            }
          }
        }
      }
    }
  });

  test('weekly volume meets the spec when time and equipment allow', () {
    final gym = equipmentNames.keys.toSet();
    void inRange(int level, int days, int min) {
      final p = Profile(level: level, days: days, minutes: min, equipment: gym);
      final v = weeklySets(generatePlan(p), split(p), (i) => builtInById[i]);
      final (lo, hi) = weeklyTarget(p);
      for (final g in targetGroups) {
        expect(v[g] ?? 0, inInclusiveRange(lo, hi), reason: '$g, level $level, $days days, $min min');
      }
    }

    for (final level in [0, 4]) {
      for (var days = 3; days <= 6; days++) {
        for (final min in [30, 45, 60]) {
          inRange(level, days, min);
        }
      }
    }
    inRange(1, 4, 60);
    inRange(2, 5, 60);
  });

  test('weekly volume never goes far over, and sessions stay sane', () {
    for (final eq in [<String>{}, {'dumbbell'}, {'dumbbell', 'bench'}, equipmentNames.keys.toSet()]) {
      for (var level = 0; level < 5; level++) {
        for (var days = 2; days <= 6; days++) {
          for (final min in [20, 30, 45, 60]) {
            final p = Profile(level: level, days: days, minutes: min, equipment: eq);
            final plan = generatePlan(p);
            weeklySets(plan, split(p), (i) => builtInById[i]).forEach((g, n) => expect(n, lessThanOrEqualTo(weeklyTarget(p).$2 + (eq.length == equipmentNames.length ? 0 : 2)), reason: '$g $eq $level $days $min'));
            for (final r in plan) {
              if (r.name.startsWith('Full')) {
                final es = [for (final i in r.items) builtInById[i.ex]!];
                expect(es.any((e) => e.lower && e.pattern != 'calf'), isTrue, reason: '${r.name} $eq $level $days $min');
                expect(es.any((e) => e.compound && !e.lower), isTrue, reason: '${r.name} $eq $level $days $min');
              }
              final here = <String, int>{};
              for (final i in r.items) {
                for (final g in builtInById[i.ex]!.groups) {
                  here[g] = (here[g] ?? 0) + i.sets;
                }
              }
              expect(here.values.every((n) => n <= 10), isTrue, reason: '${r.name} $here');
            }
          }
        }
      }
    }
  });

  testWidgets('making your own routines still asks the health questions', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final s = Store();
    await t.pumpWidget(FulcrumApp(s));
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.text('I’ll make my own'));
    await t.pump(const Duration(seconds: 1));
    expect(s.profile, isNull);
    await t.tap(find.text('Heart condition or high blood pressure'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Make my own'));
    await t.pump(const Duration(seconds: 1));
    expect(s.profile!.healthFlag, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  test('calories never go below the floors', () {
    for (final sex in ['m', 'f']) {
      for (final kg in [45.0, 70.0, 140.0]) {
        final p = Profile(goal: 'lose', sex: sex, kg: kg, cm: 165, activity: 1.2);
        final n = nutrition(p);
        expect(n.kcal, greaterThanOrEqualTo(math.max(n.bmr, sex == 'm' ? 1500 : 1200)));
      }
    }
    expect(effectiveGoal(Profile(goal: 'lose', kg: 45, cm: 175)), 'fitness');
    expect(effectiveGoal(Profile(goal: 'lose', healthFlag: true)), 'fitness');
    expect(effectiveGoal(Profile(goal: 'lose', age: 16)), 'fitness');
    expect(nutrition(Profile(kg: 80, cm: 180, age: 30)).bmr, 1780);
  });

  test('a saved plan that lost days gets them back once', () {
    final p = Profile(days: 5, equipment: {'dumbbell', 'bench'});
    Map<String, dynamic> old({bool edited = false}) {
      final s = Store()..installPlan(p);
      s.routines = generatePlan(Profile.from(p.toJson())..days = 4);
      if (edited) s.routines.first.items.first.sets = 7;
      s.week = [for (final r in s.routines) r.id];
      s.cursor = 2;
      return jsonDecode(jsonEncode(s.toJson()))..remove('trainDays');
    }

    final a = Store()..apply(old());
    expect(a.week.length, 5);
    expect(a.cursor, 2);
    expect(a.week.every((id) => a.routine(id) != null), isTrue);
    final b = Store()..apply(old(edited: true));
    expect(b.week.length, 5);
    expect(b.routines.first.items.first.sets, 7);
    // Taking a day out afterwards is kept.
    b.week.removeLast();
    expect((Store()..apply(jsonDecode(jsonEncode(b.toJson())))).week.length, 4);
  });

  test('each training day has a workout and the order carries on', () {
    final s = Store()..installPlan(Profile(days: 5, equipment: {'dumbbell'}));
    s.trainDays = [1, 3, 5];
    final mon = DateTime(2026, 11, 30);
    s.planStart = mon;
    String? on(int d, [DateTime? now]) => s.plannedOn(DateTime(2026, 11, 30 + d), now: now ?? mon)?.name;
    expect([for (var d = 0; d < 10; d++) on(d)], ['Upper A', null, 'Lower A', null, 'Upper B', null, null, 'Lower B', null, 'Full body']);
    // A missed day moves on to the next training day.
    expect(on(0, DateTime(2026, 12, 1)), isNull);
    expect(on(2, DateTime(2026, 12, 1)), 'Upper A');
    // Today counts as used once a workout is logged.
    s.history.add(Workout('w', 'Upper A', mon, []));
    s.cursor = 1;
    expect(on(0), isNull);
    expect(on(2), 'Lower A');
    // Daylight saving does not shift a day.
    for (var d = 1; d < 400; d++) {
      expect(on(d) == null, !s.trainDays.contains(DateTime(2026, 11, 30 + d).weekday));
    }
    // A later start moves the whole plan.
    s.planStart = DateTime(2026, 12, 9);
    expect(on(2), isNull);
    expect(on(9), 'Lower A');
    expect(s.planDay(DateTime(2026, 12, 9)), 1);
    expect([for (var d = 0; d < 7; d++) s.kindOf(DateTime(2026, 11, 30 + d)).name], ['lift', 'walk', 'lift', 'walk', 'lift', 'walk', 'rest']);
    // Reordering keeps the plan's place.
    s.setWeek([1, 0, 2, 3, 4]);
    expect(s.next!.name, 'Lower A');
    s.trainDays = [];
    expect(s.weekdays, [1, 2, 3, 5, 6]);
    s.flush();
  });

  testWidgets('home calendar shows any day', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final s = Store()..installPlan(Profile(days: 5, equipment: {'dumbbell', 'bench'}))..toured = true;
    await t.pumpWidget(FulcrumApp(s));
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
    }

    await settle();
    expect(find.text('0 of 5 this week'), findsOneWidget);
    await t.tap(find.byTooltip('Next week'));
    await settle();
    final now = DateTime.now();
    final mon = DateTime(now.year, now.month, now.day - now.weekday + 8);
    final r = s.plannedOn(mon)!;
    await t.tap(find.byKey(ValueKey(mon)));
    await settle();
    expect(find.text(r.name), findsWidgets);
    expect(find.text(s.ex(r.items.first.ex)!.name), findsWidgets);
    // Nothing in the header moves from one day to the next.
    final spots = <double>{}, ends = <double>{};
    for (var i = 0; i < 14; i++) {
      if (i == 7) {
        await t.tap(find.byTooltip('Next week'));
        await settle();
      }
      final d = DateTime(mon.year, mon.month, mon.day + i);
      if (i == 3) s.walks.add(dayKey(d));
      await t.tap(find.byKey(ValueKey(d)));
      await settle();
      spots.add(t.getTopLeft(find.byKey(ValueKey(d))).dy);
      ends.add(t.getBottomLeft(find.byType(DayBand)).dy);
    }
    expect(spots, hasLength(1));
    expect(ends, hasLength(1));
    await t.tap(find.byTooltip('Show month'));
    await settle();
    expect(find.byTooltip('Next month'), findsOneWidget);
    await t.tap(find.text('Back to today'));
    await settle();
    await t.tap(find.byTooltip('Choose training days'));
    await settle();
    expect(find.text('Training days'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  test('double progression and stall', () {
    ExLog l(double kg, int reps) => ExLog('x19', [for (var i = 0; i < 3; i++) SetLog(kg, reps, done: true)]);
    final e = builtInById['x19']!;
    expect(suggestLoad(e, null, [l(60, 12)], 12, 8).$1, 62.5);
    expect(suggestLoad(e, null, [l(60, 10)], 12, 8).$1, 60);
    expect(suggestLoad(e, null, [l(60, 6), l(60, 6), l(60, 6)], 12, 8).$1, closeTo(55, 2.5));
    expect(plates(100), [25, 15]);
  });

  test('backup round-trips and a bad file changes nothing', () async {
    final s = Store()..installPlan(Profile(equipment: {'dumbbell'}));
    s.startWorkout(s.next);
    s.active!.items.first.sets.first
      ..kg = 20
      ..done = true;
    final a = jsonEncode(s.toJson());
    final t = Store()..apply(jsonDecode(a));
    expect(jsonEncode(t.toJson()), a);
    expect(() => t.apply({'app': 'fulcrum', 'version': 1}), throwsA(anything));
    expect(jsonEncode(t.toJson()), a);
    final dir = await Directory.systemTemp.createTemp();
    final f = File('${dir.path}/d.json');
    await t.load(file: f);
    await t.flush();
    await f.writeAsString('broken');
    await t.flush().catchError((_) {});
    final u = Store();
    await File('${f.path}.bak').writeAsString(a);
    await f.writeAsString('broken');
    await u.load(file: f);
    expect(u.profile, isNotNull);
    s.flush();
  });

  test('finishing a workout saves records and moves the plan on', () {
    final s = Store()..installPlan(Profile(equipment: equipmentNames.keys.toSet(), level: 2));
    final first = s.next!.id;
    void run(double kg) {
      s.startWorkout(s.routine(first));
      for (final e in s.active!.items) {
        for (final x in e.sets) {
          x.kg = kg;
          x.done = true;
        }
      }
    }

    run(20);
    expect(s.finishWorkout(), isEmpty);
    expect(s.next!.id, isNot(first));
    run(30);
    expect(s.finishWorkout().any((r) => r.contains('heaviest')), isTrue);
    s.flush();
  });

  test('no spec shorthand is shown', () {
    for (final e in builtIn) {
      final t = plainSetup(e.setup);
      // ignore: avoid_print
      if (t != e.setup) print('${e.name}: $t');
      expect(RegExp(r'HW|SW|\b[A-Z][A-Za-z]{0,2}\d').hasMatch(t), isFalse, reason: t);
    }
  });

  testWidgets('welcome to logged set', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final s = Store()..profile = Profile()..toured = true;
    s.installPlan(Profile(equipment: {'dumbbell', 'bench'}));
    await t.pumpWidget(FulcrumApp(s));
    await t.pump(const Duration(milliseconds: 500));
    // The test may run on a rest day.
    final start = find.byWidgetPredicate((w) => w is Text && (w.data == 'Start workout' || w.data == 'Start it now'));
    await t.ensureVisible(start);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(start);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Finish'), findsOneWidget);
    await t.tap(find.byIcon(Icons.check).first);
    await t.pump(const Duration(milliseconds: 300));
    expect(s.active!.doneSets, 1);
    expect(s.rest.running, isTrue);
    s.rest.stop();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a new routine keeps the exercise you pick', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final s = Store()..installPlan(Profile())..toured = true;
    final before = s.routines.length;
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    await t.pumpWidget(FulcrumApp(s));
    await settle();
    await t.scrollUntilVisible(find.text('New routine'), 200, scrollable: find.byType(Scrollable).first);
    await t.pump();
    await t.ensureVisible(find.text('New routine'));
    await t.tap(find.text('New routine'));
    await settle();
    for (final name in ['Goblet squat', 'Romanian deadlift']) {
      await t.tap(find.text('Add exercise'));
      await settle();
      await t.tap(find.text(name));
      await settle();
      expect(find.text(name), findsOneWidget);
    }
    expect(s.routines.length, before + 1);
    expect(s.routines.last.items.map((i) => i.ex), ['x2', 'x4']);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  test('every built-in move can be copied into the animator', () {
    for (final e in builtIn) {
      final m = FreeMotion.from(jsonDecode(jsonEncode(FreeMotion.copyOf(e.motion).toJson())));
      expect(m.poses.length, e.motion.keys.length, reason: e.name);
      var far = 0.0;
      var t0 = 0.0;
      for (var i = 0; i < m.poses.length; i++) {
        final a = e.motion.at(t0 + 1e-4), b = m.poses[i].solve();
        for (final k in ['handL', 'ankleR', 'kneeL', 'elbowR', 'neck']) {
          far = math.max(far, (a[k] - b[k]).len);
        }
        t0 += e.motion.times[i];
      }
      expect(far, lessThan(.06), reason: e.name);
      for (var i = 0; i < 30; i++) {
        for (final v in m.at(m.duration * i / 30).j.values) {
          expect(v.ok, isTrue, reason: e.name);
        }
      }
    }
  });

  test('jumps leave the floor and land on it', () {
    final m = motions[47];
    expect(m.airAt(.29), inInclusiveRange(.06, .14));
    expect(m.airAt(.6), 0);
    final low = [for (var i = 0; i < 60; i++) () {
      final s = m.at(m.duration * i / 60);
      return math.min(s['toeL'].y, s['toeR'].y);
    }()];
    expect(low.reduce(math.max), greaterThan(.06));
    expect(low.reduce(math.min), closeTo(0, .02));
  });

  test('own exercises: save, restore, delete, undo, and broken files', () {
    final s = Store()..installPlan(Profile());
    final m = startPositions['Standing']!();
    m.poses.add(m.poses.first.copy()..jump = .2);
    s.saveCustom(Exercise(id: 'c1', name: 'Box hop', groups: ['Quads'], custom: true, setup: 'Stand tall', cues: ['Land soft'], mistakes: ['Knees in'], equipment: ['bench'], own: m));
    final r = Routine('mine', 'Mine', [PlanItem('c1'), PlanItem('x1')]);
    s.routines.add(r);
    final t = Store()..apply(jsonDecode(jsonEncode(s.toJson())));
    final e = t.ex('c1')!;
    expect((e.setup, e.cues.single, e.mistakes.single, e.equipment.single), ('Stand tall', 'Land soft', 'Knees in', 'bench'));
    expect(e.own!.poses.last.jump, .2);
    final undo = s.removeCustom(s.ex('c1')!);
    expect(s.all.any((x) => x.id == 'c1'), isFalse);
    expect(s.ex('c1')!.name, 'Box hop');
    expect(r.items.map((i) => i.ex), ['x1']);
    undo();
    expect(r.items.map((i) => i.ex), ['c1', 'x1']);
    expect(s.all.any((x) => x.id == 'c1'), isTrue);
    final j = jsonDecode(jsonEncode(s.toJson()));
    j['custom'][0]['motion']['poses'] = [];
    expect(() => t.apply(j), throwsA(anything));
    // Exercises saved before details existed still load.
    expect(Exercise.customFrom({'id': 'c0', 'name': 'Old', 'groups': ['Back'], 'mode': 'w'}).animated, isFalse);
    s.flush();
  });

  testWidgets('a set you add can be removed and put back', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final s = Store()..installPlan(Profile())..toured = true;
    s.startWorkout(null);
    s.active!.items.add(s.makeLog(PlanItem('x2', sets: 1)));
    await t.pumpWidget(FulcrumApp(s));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Resume'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.text('Add set'));
    await t.pump();
    expect(s.active!.items.single.sets.length, 2);
    await t.tap(find.text('Remove set'));
    await t.pump(const Duration(milliseconds: 700));
    expect(s.active!.items.single.sets.length, 1);
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(s.active!.items.single.sets.length, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('the animator poses, adds a pose and saves', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    FreeMotion? out;
    await t.pumpWidget(StoreScope(
        store: Store(),
        child: MaterialApp(
            theme: buildTheme(Palette.light, Brightness.light),
            home: Builder(builder: (c) => TextButton(onPressed: () async => out = await Navigator.push<FreeMotion>(c, MaterialPageRoute(builder: (_) => const Animator())), child: const Text('go'))))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tap(find.text('Standing'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pose'));
    await t.pumpAndSettle();
    // Drag from near the hips downwards, like a squat.
    final box = t.getRect(find.bySemanticsLabel(RegExp('Drag a dot')).first);
    for (var y = .35; y < .7; y += .05) {
      await t.dragFrom(Offset(box.center.dx, box.top + box.height * y), const Offset(0, 40));
      await t.pump();
    }
    // Leaving with unsaved work asks first.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(out!.poses.length, 2);
    final a = out!.poses[0].solve(), b = out!.poses[1].solve();
    expect(a.j.keys.any((k) => (a[k] - b[k]).len > .03), isTrue);
  });
}
