import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../data/planner.dart';
import '../data/store.dart';
import 'custom_edit.dart';
import 'figure.dart';
import 'home.dart';
import 'library.dart';
import 'routine_edit.dart';
import 'theme.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});
  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late Store s;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((_) {});
    _clock = Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => StoreScope.read(context).rest.askPermission());
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((_) {});
    _clock?.cancel();
    super.dispose();
  }

  void toggle(ExLog log, SetLog set) {
    set.done = !set.done;
    if (set.done) {
      HapticFeedback.mediumImpact();
      final i = log.sets.indexOf(set);
      // Carry the numbers you actually used to the sets below.
      for (var k = i + 1; k < log.sets.length; k++) {
        final n = log.sets[k];
        if (!n.done && n.warmup == set.warmup && n.kg == 0) n.kg = set.kg;
      }
      final w = s.active!;
      final left = w.items.any((e) => e.sets.any((x) => !x.done));
      final idx = w.items.indexOf(log);
      final partner = log.superset && idx + 1 < w.items.length ? w.items[idx + 1] : null;
      final goNext = partner != null && partner.sets.where((x) => x.done).length < log.sets.where((x) => x.done).length;
      if (left && !goNext) s.rest.start(set.warmup ? 45 : log.rest);
    } else {
      s.rest.stop();
    }
    s.touch();
  }

  Future<void> finish() async {
    final w = s.active!;
    if (w.doneSets == 0) {
      if (await confirm(context, 'Discard this workout?', 'You have not ticked any sets.', 'Discard', danger: true) && mounted) {
        s.active = null;
        s.rest.stop();
        s.touch();
        Navigator.pop(context);
      }
      return;
    }
    final left = w.items.fold(0, (a, e) => a + e.sets.where((x) => !x.done).length);
    if (left > 0 && !await confirm(context, 'Finish with $left ${left == 1 ? 'set' : 'sets'} left?', 'Sets you did not tick are not saved.', 'Finish')) return;
    if (!mounted) return;
    final nav = Navigator.of(context);
    final prs = s.finishWorkout();
    nav.pushReplacement(MaterialPageRoute(builder: (_) => SummaryScreen(w, prs)));
  }

  @override
  Widget build(BuildContext context) {
    s = StoreScope.of(context);
    final w = s.active;
    if (w == null) return const Scaffold();
    final mins = DateTime.now().difference(w.start).inMinutes;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Minimise', icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => Navigator.pop(context)),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(w.name),
          Text('$mins min, ${w.doneSets} of ${w.items.fold(0, (a, e) => a + e.sets.where((x) => !x.warmup).length)} sets', style: context.t.bodySmall),
        ]),
        actions: [
          Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(80, 48)), onPressed: finish, child: const Text('Finish'))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (w.items.isEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 40, 12, 28),
                child: Column(children: [
                  Text('Nothing here yet', style: context.t.headlineSmall),
                  const SizedBox(height: 6),
                  Text('Add an exercise to start logging sets. You can remove anything you add.', textAlign: TextAlign.center, style: context.t.bodyMedium),
                ])),
          for (final log in w.items) _ExCard(key: ObjectKey(log), log: log, onToggle: toggle),
          const SizedBox(height: 4),
          OutlinedButton.icon(
              onPressed: () async {
                final id = await pickExercise(context);
                if (id == null) return;
                final e = s.ex(id)!;
                w.items.add(s.makeLog(e.mode == 't' ? PlanItem(id, lo: 20, hi: 45, rest: 60) : PlanItem(id)));
                s.touch();
              },
              icon: const Icon(Icons.add), label: const Text('Add exercise')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: context.c.red),
              onPressed: () async {
                if (await confirm(context, 'Discard this workout?', 'Its sets will not be saved.', 'Discard', danger: true) && context.mounted) {
                  s.active = null;
                  s.rest.stop();
                  s.touch();
                  Navigator.pop(context);
                }
              },
              child: const Text('Discard workout')),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(listenable: s.rest, builder: (_, _) => s.rest.running ? _RestBar(s) : const SizedBox.shrink()),
    );
  }
}

class _RestBar extends StatelessWidget {
  final Store s;
  const _RestBar(this.s);
  @override
  Widget build(BuildContext context) {
    final r = s.rest, p = context.c, left = r.left;
    final f = r.total == 0 ? 0.0 : (left / r.total).clamp(0.0, 1.0);
    return Material(
      color: p.surface,
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: f, child: Container(height: 8, color: p.glow))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
            child: Row(children: [
              Expanded(child: Semantics(
                label: 'Rest, $left seconds left',
                child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: ar(44, 800, wdth: 115, h: 1.1, tab: true, color: p.ink))),
              )),
              TextButton(onPressed: () => r.add(-15), child: const Text('−15 s')),
              TextButton(onPressed: () => r.add(15), child: const Text('+15 s')),
              FilledButton.tonal(onPressed: r.stop, style: FilledButton.styleFrom(minimumSize: const Size(64, 48)), child: const Text('Skip')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ExCard extends StatelessWidget {
  final ExLog log;
  final void Function(ExLog, SetLog) onToggle;
  const _ExCard({super.key, required this.log, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final e = s.ex(log.ex);
    if (e == null) return const SizedBox.shrink();
    final past = s.logsOf(log.ex);
    final (_, why) = suggestLoad(e, s.profile, past, log.hi, log.lo);
    final timed = e.mode == 't';
    final unitHead = timed ? 'Seconds' : 'Reps';
    var n = 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (e.animated)
            Semantics(
              button: true, label: 'See how to do ${e.name}',
              child: InkWell(onTap: () => showExercise(context, e), borderRadius: BorderRadius.circular(12), child: SizedBox(width: 64, height: 64, child: StillFigure(e))),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: context.t.titleMedium),
              Text('${log.lo} to ${log.hi} ${timed ? 'seconds' : 'reps'}${log.superset ? ', superset with the next one' : ''}', style: context.t.bodySmall),
            ]),
          ),
          _menu(context, s, e),
        ]),
        if (why != null) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Text(why, style: ar(14, 560, h: 1.3, color: p.main))),
        if (log.note.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Text(log.note, style: context.t.bodyMedium)),
        const SizedBox(height: 6),
        for (final set in log.sets)
          _SetRow(
            key: ObjectKey(set), log: log, set: set, e: e, unitHead: unitHead,
            label: set.warmup ? 'W' : '${++n}',
            prev: set.warmup || past.isEmpty || n > past.first.work.length ? null : past.first.work.elementAt(n - 1),
            onToggle: () => onToggle(log, set),
          ),
        Row(children: [
          TextButton.icon(
              onPressed: () {
                final l = log.sets.lastOrNull;
                log.sets.add(SetLog(l?.kg ?? 0, l?.reps ?? log.lo));
                s.touch();
              },
              icon: const Icon(Icons.add), label: const Text('Add set')),
          if (log.sets.isNotEmpty)
            TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: p.red),
                onPressed: () => removeSet(context, s, log, log.sets.last), icon: const Icon(Icons.remove), label: const Text('Remove set')),
        ]),
      ]),
    );
  }

  Widget _menu(BuildContext context, Store s, Exercise e) => PopupMenuButton<String>(
        tooltip: 'More for ${e.name}',
        onSelected: (v) async {
          final w = s.active!;
          switch (v) {
            case 'how':
              showExercise(context, e);
            case 'swap':
              final id = await pickExercise(context, pattern: e.pattern);
              if (id == null) return;
              final i = w.items.indexOf(log);
              final fresh = s.makeLog(PlanItem(id, sets: math.max(1, log.sets.length), lo: log.lo, hi: log.hi, rest: log.rest, superset: log.superset));
              // Keep sets already done under the old exercise.
              log.sets.removeWhere((x) => !x.done);
              if (log.sets.isEmpty) {
                w.items[i] = fresh;
              } else {
                w.items.insert(i + 1, fresh);
              }
              s.touch();
            case 'warm':
              final kg = log.sets.where((x) => !x.warmup).map((x) => x.kg).fold(0.0, math.max);
              if (kg <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your working weight first.')));
                return;
              }
              final step = e.usesBarbell ? 2.5 : 1.0, floor = e.usesBarbell ? 20.0 : 1.0;
              double r(double f) => math.max(floor, (kg * f / step).round() * step);
              log.sets.insertAll(0, [SetLog(r(.4), 8, warmup: true), SetLog(r(.6), 5, warmup: true), SetLog(r(.8), 3, warmup: true)]);
              s.touch();
            case 'plates':
              final top = log.sets.map((x) => x.kg).fold(0.0, math.max);
              if (top <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your working weight first.')));
                return;
              }
              _plates(context, s, top);
            case 'note':
              final c = TextEditingController(text: log.note);
              final t = await showDialog<String>(
                  context: context,
                  builder: (d) => AlertDialog(
                        title: Text('Note', style: d.t.titleMedium),
                        content: TextField(controller: c, autofocus: true, maxLines: 3, decoration: const InputDecoration(hintText: 'Seat height, grip, how it felt')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save note')),
                        ],
                      ));
              if (t != null) {
                log.note = t;
                s.touch();
              }
            case 'nowarm':
              log.sets.removeWhere((x) => x.warmup && !x.done);
              s.touch();
            case 'nonote':
              log.note = '';
              s.touch();
            case 'up' || 'down':
              final i = w.items.indexOf(log), k = v == 'up' ? i - 1 : i + 1;
              w.items.removeAt(i);
              w.items.insert(k, log);
              s.touch();
            case 'remove':
              final i = w.items.indexOf(log);
              w.items.removeAt(i);
              s.touch();
              undoBar(context, '${e.name} removed.', () {
                if (s.active != w) return;
                w.items.insert(math.min(i, w.items.length), log);
                s.touch();
              });
          }
        },
        itemBuilder: (_) {
          final w0 = s.active!.items.indexOf(log);
          return [
          if (e.animated) const PopupMenuItem(value: 'how', child: Text('See how')),
          const PopupMenuItem(value: 'swap', child: Text('Swap exercise')),
          if (e.mode == 'w') const PopupMenuItem(value: 'warm', child: Text('Add warm-up sets')),
          if (e.usesBarbell) const PopupMenuItem(value: 'plates', child: Text('Plates to load')),
          const PopupMenuItem(value: 'note', child: Text('Note')),
          if (log.sets.any((x) => x.warmup)) const PopupMenuItem(value: 'nowarm', child: Text('Remove warm-up sets')),
          if (log.note.isNotEmpty) const PopupMenuItem(value: 'nonote', child: Text('Remove note')),
          if (w0 > 0) const PopupMenuItem(value: 'up', child: Text('Move up')),
          if (w0 < s.active!.items.length - 1) const PopupMenuItem(value: 'down', child: Text('Move down')),
          const PopupMenuItem(value: 'remove', child: Text('Remove exercise')),
        ];
        },
      );

  void _plates(BuildContext context, Store s, double kg) {
    final total = s.show(kg), ps = plates(total, lb: s.lb);
    final colors = {25.0: const Color(0xFFC2263A), 20.0: const Color(0xFF1D46C9), 15.0: const Color(0xFFFFC933), 10.0: const Color(0xFF0B7A4B)};
    showModalBottomSheet(
        context: context,
        builder: (c) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${num1(total)} ${s.unit} on a ${s.lb ? 45 : 20} ${s.unit} bar', style: c.t.headlineSmall),
                  const SizedBox(height: 12),
                  if (ps.isEmpty)
                    const Text('Just the bar.')
                  else ...[
                    const Text('On each side:'),
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      for (final x in ps)
                        () {
                          final col = s.lb ? c.c.main : colors[x] ?? c.c.raised;
                          return Container(
                              width: 48, height: 56 + math.min(x, 25) * 2, alignment: Alignment.center,
                              decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.c.line)),
                              child: Text(num1(x), style: ar(16, 750, color: ThemeData.estimateBrightnessForColor(col) == Brightness.dark ? Colors.white : const Color(0xFF12203F))));
                        }()
                    ]),
                  ],
                ]),
              ),
            ));
  }
}

/// Removes one set and offers to put it back.
void removeSet(BuildContext context, Store s, ExLog log, SetLog set) {
  final i = log.sets.indexOf(set);
  if (i < 0) return;
  log.sets.removeAt(i);
  s.touch();
  undoBar(context, 'Set removed.', () {
    log.sets.insert(math.min(i, log.sets.length), set);
    s.touch();
  });
}

class _SetRow extends StatefulWidget {
  final ExLog log;
  final SetLog set;
  final Exercise e;
  final String label, unitHead;
  final SetLog? prev;
  final VoidCallback onToggle;
  const _SetRow({super.key, required this.log, required this.set, required this.e, required this.label, required this.unitHead, required this.prev, required this.onToggle});
  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c, set = widget.set;
    final w = widget.e.mode == 'w';
    final prev = widget.prev;
    return Dismissible(
      key: ObjectKey(set),
      direction: DismissDirection.endToStart,
      background: Container(
          alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(color: p.red, borderRadius: BorderRadius.circular(12)),
          child: Text('Remove', style: ar(15, 650, color: p.surface))),
      onDismissed: (_) => removeSet(context, s, widget.log, set),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(color: set.done ? p.greenWash : p.raised, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          SizedBox(width: 30, child: Text(widget.label, textAlign: TextAlign.center, style: ar(16, 700, tab: true, color: p.soft))),
          Expanded(
            child: InkWell(
              onTap: () => _edit(context),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(
                      TextSpan(children: [
                        if (w) ...[
                          TextSpan(text: set.kg == 0 ? 'Set weight' : s.fmt(set.kg), style: ar(set.kg == 0 ? 16 : 24, 750, wdth: 108, tab: true, color: set.kg == 0 ? p.main : p.ink)),
                          if (set.kg > 0) TextSpan(text: ' ${s.unit}', style: ar(14, 500, color: p.soft)),
                          TextSpan(text: '  ×  ', style: ar(16, 500, color: p.soft)),
                        ],
                        TextSpan(text: '${set.reps}', style: ar(24, 750, wdth: 108, tab: true, color: p.ink)),
                        TextSpan(text: widget.e.mode == 't' ? ' s' : ' reps', style: ar(14, 500, color: p.soft)),
                        if (set.rir != null) TextSpan(text: '   ${set.rir} left', style: ar(14, 500, color: p.soft)),
                      ]),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (prev != null) Text('Last time ${w && prev.kg > 0 ? '${s.fmt(prev.kg)} × ' : ''}${prev.reps}${widget.e.mode == 't' ? ' s' : ''}', style: context.t.bodySmall),
                ]),
              ),
            ),
          ),
          Semantics(
            button: true, checked: set.done, label: 'Set ${widget.label} done',
            child: InkResponse(
              onTap: widget.onToggle, radius: 32,
              child: SizedBox(
                width: 60, height: 60,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 42, height: 42,
                    decoration: BoxDecoration(
                        color: set.done ? p.green : p.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: set.done ? p.green : p.soft, width: 2)),
                    child: Icon(Icons.check, size: 26, color: set.done ? p.onGreen : p.soft),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _edit(BuildContext context) {
    final s = StoreScope.read(context), set = widget.set, e = widget.e;
    final inc = s.lb ? (e.usesBarbell ? 5.0 : 2.5) : (e.usesBarbell ? 2.5 : 1.0);
    showModalBottomSheet(
        context: context, isScrollControlled: true,
        builder: (c) => StatefulBuilder(builder: (c, set2) {
              void up(VoidCallback f) {
                HapticFeedback.selectionClick();
                f();
                set2(() {});
                s.touch();
              }

              return Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom + MediaQuery.paddingOf(c).bottom),
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${e.name}, ${set.warmup ? 'warm-up' : 'set ${widget.label}'}', style: c.t.titleMedium),
                    const SizedBox(height: 12),
                    if (e.mode != 't')
                      _BigStep(label: e.mode == 'r' ? 'Added weight (${s.unit})' : 'Weight (${s.unit})', value: s.show(set.kg), step: inc, onChanged: (v) => up(() => set.kg = s.read(v))),
                    _BigStep(label: widget.unitHead, value: set.reps.toDouble(), step: e.mode == 't' ? 5 : 1, whole: true, onChanged: (v) => up(() => set.reps = v.round())),
                    if (s.showRir) ...[
                      Text('Reps left in the tank', style: c.t.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        for (var i = 0; i <= 4; i++)
                          ChoiceChip(label: Text(i == 4 ? '4+' : '$i'), selected: set.rir == i, onSelected: (v) => up(() => set.rir = v ? i : null)),
                      ]),
                      const SizedBox(height: 16),
                    ],
                    if (widget.log.sets.where((x) => !x.done && x != set && x.warmup == set.warmup).isNotEmpty)
                      TextButton(
                          onPressed: () {
                            up(() {
                              for (final x in widget.log.sets) {
                                if (!x.done && x.warmup == set.warmup) {
                                  x.kg = set.kg;
                                  x.reps = set.reps;
                                }
                              }
                            });
                            Navigator.pop(c);
                          },
                          child: const Text('Use for all remaining sets')),
                    TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: c.c.red),
                        onPressed: () {
                          Navigator.pop(c);
                          removeSet(context, s, widget.log, set);
                        },
                        icon: const Icon(Icons.delete_outline), label: const Text('Remove this set')),
                    FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          if (!set.done) widget.onToggle();
                        },
                        child: Text(set.done ? 'Save' : 'Done, start rest')),
                  ]),
                ),
              );
            }));
  }
}

class _BigStep extends StatefulWidget {
  final String label;
  final double value, step;
  final bool whole;
  final ValueChanged<double> onChanged;
  const _BigStep({required this.label, required this.value, required this.step, required this.onChanged, this.whole = false});
  @override
  State<_BigStep> createState() => _BigStepState();
}

class _BigStepState extends State<_BigStep> {
  late final ctl = TextEditingController(text: num1(widget.value));
  void bump(double d) {
    final v = math.max(0.0, widget.value + d);
    ctl.text = num1(v);
    widget.onChanged(v);
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.label, style: context.t.titleSmall),
          const SizedBox(height: 4),
          Row(children: [
            IconButton.filledTonal(tooltip: 'Less', onPressed: () => bump(-widget.step), iconSize: 30, constraints: const BoxConstraints(minWidth: 68, minHeight: 64), icon: const Icon(Icons.remove)),
            Expanded(
              child: TextField(
                controller: ctl, textAlign: TextAlign.center, style: ar(40, 800, wdth: 112, tab: true, color: context.c.ink),
                keyboardType: TextInputType.numberWithOptions(decimal: !widget.whole),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(widget.whole ? r'[0-9]' : r'[0-9.,]'))],
                decoration: const InputDecoration(filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, isDense: true),
                onTap: () => ctl.selection = TextSelection(baseOffset: 0, extentOffset: ctl.text.length),
                onChanged: (t) {
                  final v = double.tryParse(t.replaceAll(',', '.'));
                  if (v != null && v < 2000) widget.onChanged(v);
                },
              ),
            ),
            IconButton.filledTonal(tooltip: 'More', onPressed: () => bump(widget.step), iconSize: 30, constraints: const BoxConstraints(minWidth: 68, minHeight: 64), icon: const Icon(Icons.add)),
          ]),
        ]),
      );
}

class SummaryScreen extends StatelessWidget {
  final Workout w;
  final List<String> prs;
  const SummaryScreen(this.w, this.prs, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final mins = math.max(1, w.end!.difference(w.start).inMinutes);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 14, end: -9), duration: const Duration(milliseconds: 1200), curve: Curves.elasticOut,
                    builder: (_, t, _) => SizedBox(width: 110, height: 94, child: CustomPaint(painter: LogoPainter(p.main, p.warm, tilt: t)))),
              ),
              const SizedBox(height: 20),
              Text('Workout saved', style: context.t.displaySmall),
              const SizedBox(height: 8),
              Text('${w.name}: ${plural(w.doneSets, 'set')} in ${plural(mins, 'minute')}${w.volume > 0 ? ', ${s.fmt(w.volume.roundToDouble())} ${s.unit} lifted in total' : ''}.', style: context.t.bodyLarge),
              if (prs.isNotEmpty) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: p.glow, borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(prs.length == 1 ? 'New record' : '${prs.length} new records', style: ar(20, 750, wdth: 108, color: p.onGlow)),
                    const SizedBox(height: 8),
                    for (final r in prs) Text(r, style: ar(16, 500, h: 1.4, color: p.onGlow)),
                  ]),
                ),
              ],
              const SizedBox(height: 24),
              for (final e in w.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('${s.ex(e.ex)?.name ?? ''}: ${e.work.map((x) => '${x.kg > 0 ? '${s.fmt(x.kg)} × ' : ''}${x.reps}').join(', ')}', style: context.t.bodyMedium),
                ),
            ]),
          ),
          Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Back to Today')))),
        ]),
      ),
    );
  }
}
