import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/planner.dart';
import '../data/store.dart';
import '../data/catalog.dart';
import 'custom_edit.dart';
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
          bottom: false,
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

class Today extends StatelessWidget {
  const Today({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c, now = DateTime.now();
    final next = s.next, today = DateUtils.dateOnly(now);
    final done = s.trainedDays.contains(today);
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final hello = now.hour < 5 ? 'Up late' : now.hour < 12 ? 'Good morning' : now.hour < 17 ? 'Good afternoon' : 'Good evening';
    final last = s.history.lastOrNull;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(hello, style: context.t.displaySmall),
          Text('${days[today.weekday - 1]}, ${today.day} ${months[today.month - 1]}', style: context.t.bodyLarge?.copyWith(color: p.soft)),
        ]),
      ),
      const SizedBox(height: 16),
      if (next != null) _Hero(next, done, key: ValueKey(next.id)) else _empty(context),
      if (s.returning) _note(context, 'Week ${s.planWeek + 1} back: lighter weights and fewer sets. You reach normal training in week 4.'),
      if (s.deloadDue) _note(context, 'Deload week: half the sets, and stop with 4 or more reps left. You come back stronger.'),
      const SizedBox(height: 12),
      const _Week(),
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
      if (last != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: p.warmWash, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Last time', style: ar(14, 600, color: p.ink)),
            const SizedBox(height: 2),
            Text(last.name, style: context.t.headlineSmall),
            Text('${shortDate(last.start)}, ${plural(last.doneSets, 'set')}${last.volume > 0 ? ', ${s.fmt(last.volume.roundToDouble())} ${s.unit} lifted' : ''}', style: context.t.bodyMedium),
          ]),
        ),
      ],
      if (s.routines.isNotEmpty) ...[
        const SizedBox(height: 26),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('Your routines', style: context.t.headlineSmall)),
        const SizedBox(height: 10),
        for (final r in s.routines) _RoutineCard(r),
      ],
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

  Widget _note(BuildContext context, String t) => Container(
      margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.c.glow, borderRadius: BorderRadius.circular(18)),
      child: Text(t, style: ar(15, 520, h: 1.35, color: context.c.onGlow)));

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

/// This week at a glance.
class _Week extends StatelessWidget {
  const _Week();
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final today = DateUtils.dateOnly(DateTime.now());
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final n = s.trainedDays.where((d) => !d.isBefore(monday)).length, goal = s.week.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            Expanded(child: Text(goal > 0 ? (n >= goal ? 'Week complete' : '$n of $goal this week') : '${plural(n, 'day')} this week', style: context.t.titleMedium)),
            if (s.weekStreak > 1) Text('${s.weekStreak} weeks in a row', style: ar(14, 620, color: p.main)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: () {
                final d = DateTime(monday.year, monday.month, monday.day + i);
                final trained = s.trainedDays.contains(d), now = d == today;
                return Semantics(
                  label: '${days[i]}${trained ? ', trained' : ''}',
                  child: Column(children: [
                    Text(days[i].substring(0, 1), style: ar(13, now ? 750 : 500, color: now ? p.ink : p.soft)),
                    const SizedBox(height: 6),
                    Container(
                      width: 36, height: 36, alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: trained ? p.green : now ? p.mainWash : p.raised, border: now ? Border.all(color: p.main, width: 2) : null),
                      child: trained ? Icon(Icons.check, size: 19, color: p.onGreen) : Text('${d.day}', style: ar(13.5, 600, tab: true, color: p.ink)),
                    ),
                  ]),
                );
              }(),
            ),
        ]),
      ]),
    );
  }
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

/// The next workout on a dusk stage. Tap a move below to see it.
class _Hero extends StatefulWidget {
  final Routine r;
  final bool done;
  const _Hero(this.r, this.done, {super.key});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  String? shown;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c, r = widget.r;
    final moves = [for (final i in r.items) if (s.ex(i.ex)?.animated ?? false) s.ex(i.ex)!];
    final now = moves.where((e) => e.id == shown).firstOrNull ?? moves.firstOrNull;
    // Work plus rest for each set, and a minute to change over.
    final mins = (r.items.fold(0, (a, i) => a + i.sets * ((i.superset ? 20 : i.rest) + 40)) / 60 + r.items.length).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: FigureStage(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (now != null)
            SizedBox(
              height: 270,
              child: Stack(children: [
                Positioned.fill(
                    child: GestureDetector(
                        onTap: () => showExercise(context, now), child: FigureView(now, interactive: true, playing: !MediaQuery.disableAnimationsOf(context)))),
                Positioned(left: 22, top: 18, child: Text(now.name, style: ar(15, 620, color: p.ink))),
              ]),
            ),
          if (moves.length > 1)
            SizedBox(
              height: 70,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 18), children: [
                for (final e in moves)
                  Semantics(
                    button: true, selected: e == now, label: 'Show ${e.name}',
                    child: GestureDetector(
                      onTap: () => setState(() => shown = e.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180), width: 66, margin: const EdgeInsets.only(right: 8, bottom: 4),
                        decoration: BoxDecoration(
                            color: p.surface.withValues(alpha: e == now ? .95 : .5), borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: e == now ? p.main : Colors.transparent, width: 2)),
                        child: StillFigure(e),
                      ),
                    ),
                  ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.done ? 'Done today. Next up:' : 'Next workout', style: ar(14.5, 560, color: p.ink)),
              Text(r.name, style: context.t.displaySmall?.copyWith(fontSize: 34)),
              const SizedBox(height: 4),
              Text('${plural(r.items.length, 'exercise')}, ${plural(r.setCount, 'set')}, about $mins minutes', style: ar(15.5, 480, color: p.ink)),
              const SizedBox(height: 16),
              FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
                  onPressed: () => startRoutine(context, r), child: Text(widget.done ? 'Start it now' : 'Start workout')),
            ]),
          ),
        ]),
      ),
    );
  }
}

String volumeNote(Profile p) => switch (p.tier) { 0 => '4 to 8', 1 => '8 to 12', _ => '10 to 20' };
Map<String, int> thisWeek(Store s) => weeklySets(s.routines, [for (final id in s.week) s.routine(id)?.name ?? ''], s.ex);
