import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../data/motions.dart';
import '../data/planner.dart';
import '../data/store.dart';
import '../rig/rig.dart';
import 'day_calendar.dart';
import 'figure.dart';
import 'home.dart';
import 'library.dart';
import 'theme.dart';

/// The carry without its weights, and with the arms free to swing.
class _Walk extends Exercise {
  _Walk() : super(id: 'walk', name: 'Walk', motionIndex: 46, mode: 't', groups: const []);
  @override
  Motion get motion => _motion;
  static final _motion = () {
    final m = motions[46];
    return Motion([
      for (final k in m.keys)
        {...k, for (final a in const ['SFL', 'SFR']) if (k[a] != null) a: (k[a]! - 2) * 5, 'E': 18},
    ], m.times, anchor: m.anchor, footIK: m.footIK, flow: m.flow, travel: m.travel, stillAt: m.stillAt);
  }();
}

final _walk = _Walk();

BoxDecoration _card(BuildContext c) => BoxDecoration(color: c.c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.c.line));

Widget _steps(BuildContext c, List<String> steps) => Column(children: [
      for (final (i, t) in steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 24, child: Text('${i + 1}.', style: c.t.bodyLarge)),
            Expanded(child: Text(t, style: c.t.bodyLarge)),
          ]),
        ),
    ]);

/// A day for walking, or for nothing.
class OffDay extends StatelessWidget {
  final DateTime day;
  final DayKind kind;
  const OffDay(this.day, this.kind, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), walk = kind == DayKind.walk, hue = hueOf(kind), k = dayKey(day), done = s.walks.contains(k);
    final late = day.isAfter(DateTime.now());
    // Same order as SessionCard, so the heading, button and figure stay put.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(walk ? 'Keep a pace where you can still talk.' : 'Muscle is built while you rest.', style: ar(15, 520, color: context.c.soft)),
      const SizedBox(height: 2),
      Text(walk ? '20-minute brisk walk' : 'Recovery day', style: sign(34, color: context.c.ink)),
      const SizedBox(height: 12),
      FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 58), backgroundColor: hue, foregroundColor: onBand),
          onPressed: late
              ? null
              : () {
                  done ? s.walks.remove(k) : s.walks.add(k);
                  s.touch();
                },
          icon: Icon(done ? Icons.check : Icons.radio_button_unchecked), label: Text(done ? 'Done' : late ? 'Mark done on the day' : 'Mark done')),
      const SizedBox(height: 14),
      Container(
        clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(16)),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: context.c.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: 270, child: FigureStage(child: FigureView(_walk, interactive: true, playing: !MediaQuery.disableAnimationsOf(context)))),
          Padding(
            padding: const EdgeInsets.all(18),
            child: _steps(
                context,
                walk
                    ? const ['Walk comfortably for the first 2 minutes.', 'Walk briskly for 15 minutes: you can still talk, but you breathe harder.', 'Slow down for the last 3 minutes.']
                    : const ['Rest completely, or take an easy walk.', 'Sleep well and reach your protein target.']),
          ),
        ]),
      ),
    ]);
  }
}

/// A workout, one exercise at a time.
class SessionCard extends StatefulWidget {
  final Routine r;
  final String title;
  final bool now;
  const SessionCard(this.r, this.title, {required this.now, super.key});
  @override
  State<SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<SessionCard> {
  int at = 0;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c, r = widget.r;
    final items = [for (final i in r.items) if (s.ex(i.ex) != null) i];
    if (at >= items.length) at = 0;
    void go(int i) => setState(() => at = i.clamp(0, items.length - 1));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.title, style: ar(15, 520, color: p.soft)),
      const SizedBox(height: 2),
      Text('${r.name}: ${plural(items.length, 'exercise')}', style: sign(34, color: p.ink)),
      const SizedBox(height: 12),
      FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 58)),
          onPressed: () => startRoutine(context, r), child: Text(widget.now ? 'Start workout' : 'Start it now')),
      const SizedBox(height: 14),
      if (items.isNotEmpty) ...[
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal, itemCount: items.length, separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ChoiceChip(label: Text('${i + 1}  ${s.ex(items[i].ex)!.name}'), selected: i == at, onSelected: (_) => go(i)),
          ),
        ),
        const SizedBox(height: 10),
        _exercise(context, s, items, go),
      ],
    ]);
  }

  Widget _exercise(BuildContext context, Store s, List<PlanItem> items, ValueChanged<int> go) {
    final p = context.c, it = items[at], e = s.ex(it.ex)!;
    final (kg, _) = suggestLoad(e, s.profile, s.logsOf(e.id), it.hi, it.lo);
    final setup = e.custom ? e.setup : plainSetup(e.setup);
    final dose = '${it.sets} × ${it.lo} to ${it.hi}${e.mode == 't' ? ' s' : ''}';
    return Container(
      clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(16)),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: context.c.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(children: [
          SizedBox(
              height: e.animated ? 270 : 70, width: double.infinity,
              child: FigureStage(
                  child: e.animated
                      ? FigureView(e, key: ValueKey(e.id), interactive: true, playing: !MediaQuery.disableAnimationsOf(context))
                      : const SizedBox())),
          Positioned(
            left: 12, top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: e.equipment.isEmpty && kg <= 0 ? p.ink : p.glow, borderRadius: BorderRadius.circular(99)),
              child: Text(kg > 0 ? '${s.fmt(kg)} ${s.unit}' : e.equipment.isEmpty ? 'No weight' : e.equipmentLabel,
                  style: ar(13.5, 700, color: e.equipment.isEmpty && kg <= 0 ? p.ground : p.onGlow)),
            ),
          ),
        ]),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 200) go(at + (v < 0 ? 1 : -1));
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconButton.outlined(tooltip: 'Previous exercise', onPressed: at == 0 ? null : () => go(at - 1), icon: const Icon(Icons.chevron_left)),
                Expanded(child: Text('${at + 1} of ${items.length}', textAlign: TextAlign.center, style: sign(22, color: p.ink))),
                IconButton.outlined(tooltip: 'Next exercise', onPressed: at == items.length - 1 ? null : () => go(at + 1), icon: const Icon(Icons.chevron_right)),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 14, runSpacing: 4, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.end, children: [
                Text(e.name, style: sign(28, color: p.ink)),
                Text(dose, style: sign(25, color: p.main)),
              ]),
              const SizedBox(height: 10),
              _steps(context, [if (setup.isNotEmpty) setup, ...e.cues]),
              if (e.easier.isNotEmpty) ...[
                const Divider(height: 18),
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'Too hard? ', style: ar(15, 700, color: p.ink)),
                  TextSpan(text: 'Try ${e.easier}.', style: ar(15, 430, h: 1.4, color: p.soft)),
                ])),
              ],
              const SizedBox(height: 4),
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => showExercise(context, e), child: const Text('Mistakes and history'))),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A finished workout.
class LoggedCard extends StatelessWidget {
  final Workout w;
  const LoggedCard(this.w, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    String sets(ExLog e) => e.work.map((x) => '${x.kg > 0 ? '${s.fmt(x.kg)} × ' : ''}${x.reps}').join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 18), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: p.greenWash, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(w.name, style: sign(30, color: p.ink))),
          Icon(Icons.check_circle, color: p.green, semanticLabel: 'Done'),
        ]),
        const SizedBox(height: 4),
        Text('${plural(w.doneSets, 'set')}${w.volume > 0 ? ', ${s.fmt(w.volume.roundToDouble())} ${s.unit} lifted' : ''}', style: context.t.bodyMedium),
        const SizedBox(height: 10),
        for (final e in w.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${s.ex(e.ex)?.name ?? 'Removed exercise'}: ', style: context.t.titleSmall),
              TextSpan(text: sets(e), style: context.t.bodyMedium),
            ])),
          ),
      ]),
    );
  }
}

/// What to eat and what to track.
class FoodAndTracking extends StatelessWidget {
  const FoodAndTracking({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c, n = nutrition(s.profile!);
    Widget box(String t, String big, String text) => Container(
          margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16), decoration: _card(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t, style: sign(24, color: p.ink)),
            if (big.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(big, style: sign(38, color: p.main))),
            const SizedBox(height: 4),
            Text(text, style: context.t.bodyMedium),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Food and tracking', style: sign(34, color: p.ink)),
      const SizedBox(height: 10),
      box('Protein', '${n.protein.round()} g', 'Every day, from foods like eggs, chicken, milk, whey, paneer, curd, dal, soya or tofu.'),
      box('Calories', '${(n.kcal / 10).round() * 10} kcal', 'A daily estimate for your goal. Don’t crash diet or skip meals.'),
      box('Track each week', '', 'Weigh in on Monday, Wednesday and Friday mornings, before eating, and use the average. Measure your waist at belly-button level on Sundays. Take photos every second Sunday in the same light.'),
      const SizedBox(height: 4),
      OutlinedButton.icon(
          onPressed: () => pickStart(context, s), icon: const Icon(Icons.event), label: Text('Plan starts ${dayDate(s.planStart)} ${s.planStart.year}')),
      const SizedBox(height: 10),
      Text('Short sessions done for months beat an ambitious plan dropped after two weeks. Aim first for 8 steady weeks. If your belly is new, keeps growing, hurts or stays bloated, see a doctor.', style: context.t.bodySmall),
    ]);
  }
}
