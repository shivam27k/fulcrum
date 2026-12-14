import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/models.dart';
import '../data/planner.dart';
import '../data/store.dart';
import '../data/catalog.dart';
import 'custom_edit.dart';
import 'day_calendar.dart';
import 'day_cards.dart';
import 'figure.dart';
import 'library.dart';
import 'progress.dart';
import 'routine_edit.dart';
import 'settings.dart';
import 'theme.dart';
import 'tour.dart';
import 'workout.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || StoreScope.read(context).toured) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Tour()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) setState(() => tab = 0);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false, top: tab != 0, // Today's band runs under the status bar
          child: switch (tab) { 0 => const Today(), 1 => const Library(), 2 => const ProgressScreen(), _ => const SettingsScreen() },
        ),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          if (s.active != null) const _ResumeBar(),
          NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
              NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Exercises'),
              NavigationDestination(icon: Icon(Icons.show_chart), label: 'Progress'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'You'),
            ],
          ),
        ]),
      ),
    );
  }
}

void openWorkout(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorkoutScreen()));

Future<void> startRoutine(BuildContext context, Routine? r) async {
  final s = StoreScope.read(context);
  if (s.active != null) {
    final ok = await confirm(context, 'A workout is already open', 'Finish or discard “${s.active!.name}” before you start another.', 'Open it');
    if (ok && context.mounted) openWorkout(context);
    return;
  }
  s.startWorkout(r);
  openWorkout(context);
}

Future<bool> confirm(BuildContext context, String title, String body, String yes, {bool danger = false}) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(title, style: c.t.titleMedium),
              content: Text(body),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                FilledButton(
                    style: danger ? FilledButton.styleFrom(backgroundColor: c.c.red, foregroundColor: c.c.surface) : null,
                    onPressed: () => Navigator.pop(c, true), child: Text(yes)),
              ],
            )) ??
    false;

class _ResumeBar extends StatelessWidget {
  const _ResumeBar();
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), w = s.active!;
    return Material(
      color: context.c.glow,
      child: InkWell(
        onTap: () => openWorkout(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Expanded(
                child: Text('${w.name}, ${w.doneSets} of ${w.totalSets} sets',
                    overflow: TextOverflow.ellipsis, style: ar(16, 650, color: context.c.onGlow))),
            Text('Resume', style: ar(16, 750, color: context.c.onGlow)),
          ]),
        ),
      ),
    );
  }
}

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  DateTime? picked; // null follows the clock
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), now = DateTime.now();
    final next = s.next, today = DateUtils.dateOnly(now);
    final day = picked ?? today, plan = s.plannedOn(day), logged = loggedOn(s, day), kind = s.kindOf(day);
    final off = s.week.isNotEmpty && plan == null && logged.isEmpty && s.planDay(day) > 0 && kind != DayKind.lift;
    DateTime? coming;
    for (var i = 1; i < 800 && coming == null; i++) {
      final d = DateTime(today.year, today.month, today.day + i);
      if (s.plannedOn(d) != null) coming = d;
    }
    final String title;
    if (plan != null) {
      title = 'Do these in order. Stop before your form slips.';
    } else if (coming == null) {
      title = 'Next workout';
    } else {
      title = 'Next, ${coming == DateTime(today.year, today.month, today.day + 1) ? 'tomorrow' : 'on ${weekdayDate(coming)}'}';
    }
    final hue = hueOf(logged.isNotEmpty || s.planDay(day) < 1 ? DayKind.lift : kind);
    return Column(children: [
      // Keeps the status bar readable over the scrolled page.
      AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: context.c.surface),
          child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
              height: MediaQuery.viewPaddingOf(context).top, color: hue)),
      Expanded(child: ListView(padding: EdgeInsets.zero, children: [
      DayBand(day, plan, (d) => setState(() => picked = d == today ? null : d)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final w in logged) LoggedCard(w),
      if (off) ...[OffDay(day, kind, key: ValueKey('off$day')), const SizedBox(height: 22)],
      if (plan != null)
        SessionCard(plan, title, now: day == today, key: ValueKey('${plan.id}$day'))
      else if (day == today)
        next == null ? _empty(context) : SessionCard(next, title, now: coming == null, key: ValueKey(next.id))
      else if (logged.isEmpty && !off)
        Text(
            s.week.isEmpty
                ? 'Nothing logged on this day.'
                : s.planDay(day) < 1
                    ? 'Your plan had not started on this day.'
                    : 'No workout logged. Your plan moved on to the next training day.',
            style: context.t.bodyLarge),
      if (planNote(s, day, s.planDay(day)) case final t?)
        Container(
            margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.c.warmWash, borderRadius: BorderRadius.circular(16)),
            child: Text(t, style: ar(15, 500, h: 1.35, color: context.c.ink))),
      const SizedBox(height: 12),
      Row(children: [
        _action(context, Icons.play_arrow_rounded, 'Empty workout', () => startRoutine(context, null)),
        const SizedBox(width: 10),
        _action(context, Icons.playlist_add, 'New routine', () {
          // Made here, not in the builder: Flutter re-runs builders.
          final r = Routine(s.newId(), '', []);
          Navigator.push(context, MaterialPageRoute(builder: (_) => RoutineEdit(r, isNew: true)));
        }),
        const SizedBox(width: 10),
        _action(context, Icons.accessibility_new, 'New exercise', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomEdit()))),
      ]),
      if (s.routines.isNotEmpty) ...[
        const SizedBox(height: 26),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('Your routines', style: context.t.headlineSmall)),
        const SizedBox(height: 10),
        for (final r in s.routines) _RoutineCard(r),
      ],
      if (s.week.isNotEmpty && s.profile != null) ...[const SizedBox(height: 26), const FoodAndTracking()],
        ]),
      ),
    ])),
    ]);
  }

  Widget _action(BuildContext context, IconData i, String t, VoidCallback f) => Expanded(
        child: Material(
          color: context.c.surface, borderRadius: BorderRadius.circular(20), clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
              child: Column(children: [Icon(i, color: context.c.main, size: 28), const SizedBox(height: 6), Text(t, textAlign: TextAlign.center, style: ar(13.5, 620, color: context.c.ink))]),
            ),
          ),
        ),
      );

  Widget _empty(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: FigureStage(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 230, child: FigureView(builtInById['x48']!, playing: !MediaQuery.disableAnimationsOf(context))),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ready when you are', style: context.t.displaySmall?.copyWith(fontSize: 28)),
                const SizedBox(height: 4),
                Text('Make a routine, start an empty workout, or build a full plan from the You tab.', style: context.t.bodyLarge),
              ]),
            ),
          ]),
        ),
      );
}

class _RoutineCard extends StatelessWidget {
  final Routine r;
  const _RoutineCard(this.r);
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final first = r.items.map((i) => s.ex(i.ex)).where((e) => e?.animated ?? false).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface, borderRadius: BorderRadius.circular(22), clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoutineEdit(r))),
          child: Row(children: [
            SizedBox(width: 78, height: 84, child: first == null ? Icon(Icons.fitness_center, color: p.soft) : FigureStage(child: StillFigure(first))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.name, style: context.t.titleMedium),
                Text('${plural(r.items.length, 'exercise')}, ${plural(r.setCount, 'set')}', style: context.t.bodySmall),
              ]),
            ),
            IconButton.filledTonal(tooltip: 'Start ${r.name}', onPressed: () => startRoutine(context, r), icon: const Icon(Icons.play_arrow_rounded)),
            PopupMenuButton<String>(
              tooltip: 'More for ${r.name}',
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    Navigator.push(context, MaterialPageRoute(builder: (_) => RoutineEdit(r)));
                  case 'copy':
                    s.routines.add(Routine(s.newId(), '${r.name} copy', r.copy().items));
                    s.touch();
                  case 'delete':
                    final at = s.routines.indexOf(r), week = [...s.week];
                    s.routines.remove(r);
                    s.week.removeWhere((x) => x == r.id);
                    s.touch();
                    undoBar(context, '${r.name} deleted.', () {
                      s.routines.insert(at.clamp(0, s.routines.length), r);
                      s.week = week;
                      s.touch();
                    });
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'copy', child: Text('Duplicate')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

String volumeNote(Profile p) => '${weeklyTarget(p).$1} to ${weeklyTarget(p).$2}';
Map<String, int> thisWeek(Store s) => weeklySets(s.routines, [for (final id in s.week) s.routine(id)?.name ?? ''], s.ex);
