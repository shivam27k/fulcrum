import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'home.dart';
import 'onboarding.dart';
import 'theme.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String shortDate(DateTime d) => '${d.day} ${_mon[d.month - 1]}';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final since = DateTime.now().subtract(const Duration(days: 7));
    final recent = s.history.where((w) => w.start.isAfter(since));
    final sets = <String, int>{};
    for (final w in recent) {
      for (final e in w.items) {
        for (final g in s.ex(e.ex)?.groups ?? const <String>[]) {
          sets[g] = (sets[g] ?? 0) + e.work.length;
        }
      }
    }
    final lifted = <String>{for (final w in s.history.reversed) for (final e in w.items) e.ex}.take(30);
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
      Text('Progress', style: context.t.displaySmall?.copyWith(fontSize: 26)),
      const SizedBox(height: 6),
      Text(
          s.history.isEmpty
              ? 'Finish your first workout and your records show up here.'
              : '${s.history.length} ${s.history.length == 1 ? 'workout' : 'workouts'} so far. ${s.weekStreak > 1 ? '${s.weekStreak} weeks in a row.' : ''}',
          style: context.t.bodyLarge),
      const SizedBox(height: 20),
      MonthCalendar(s.trainedDays),
      const SizedBox(height: 28),
      Row(children: [
        Expanded(child: Text('Body weight', style: context.t.headlineSmall)),
        if (s.body.isNotEmpty) TextButton(onPressed: () => _entries(context, s), child: const Text('Edit')),
        TextButton.icon(onPressed: () => _weigh(context, s), icon: const Icon(Icons.add), label: const Text('Add')),
      ]),
      LineChart([for (final b in s.body) (b.date, s.show(b.kg))], s.unit),
      ..._weightAdvice(context, s),
      if (s.body.any((b) => b.waist != null)) ...[
        const SizedBox(height: 20),
        Text('Waist', style: context.t.headlineSmall),
        LineChart([for (final b in s.body) if (b.waist != null) (b.date, b.waist!)], 'cm'),
      ],
      const SizedBox(height: 28),
      Text('Hard sets, last 7 days', style: context.t.headlineSmall),
      if (s.profile != null) Text('Aim for ${volumeNote(s.profile!)} a week for each muscle.', style: context.t.bodySmall),
      const SizedBox(height: 10),
      if (sets.isEmpty) Text('No sets logged this week.', style: context.t.bodyMedium),
      for (final g in muscleGroups.where(sets.containsKey))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 100, child: Text(g, style: context.t.bodyMedium)),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(width: c.maxWidth * math.min(1, sets[g]! / 20), height: 18, decoration: BoxDecoration(color: p.main, borderRadius: BorderRadius.circular(4)))),
              ),
            ),
            SizedBox(width: 40, child: Text('${sets[g]}', textAlign: TextAlign.right, style: ar(16, 700, tab: true, color: p.ink))),
          ]),
        ),
      if (lifted.isNotEmpty) ...[
        const SizedBox(height: 28),
        Text('Records', style: context.t.headlineSmall),
        for (final id in lifted)
          if (s.ex(id) != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.ex(id)!.name, style: context.t.titleMedium),
              subtitle: Text(_record(s, id), style: context.t.bodySmall),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => Scaffold(
                          appBar: AppBar(title: Text(s.ex(id)!.name)),
                          body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [ExerciseHistory(s.ex(id)!)]))))),
            ),
        const SizedBox(height: 20),
        Text('Past workouts', style: context.t.headlineSmall),
        for (final w in s.history.reversed.take(60)) _past(context, s, w),
      ],
    ]);
  }

  Widget _past(BuildContext context, Store s, Workout w) => ExpansionTile(
        tilePadding: EdgeInsets.zero, shape: const Border(), expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(w.name, style: context.t.titleMedium),
        subtitle: Text('${shortDate(w.start)}, ${plural(w.doneSets, 'set')}', style: context.t.bodySmall),
        children: [
          for (final e in w.items)
            Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${s.ex(e.ex)?.name ?? 'Removed exercise'}: ${e.work.map((x) => '${x.kg > 0 ? '${s.fmt(x.kg)} × ' : ''}${x.reps}').join(', ')}', style: context.t.bodyMedium)),
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: context.c.red),
                  onPressed: () async {
                    if (await confirm(context, 'Delete this workout?', 'It also leaves your records and charts. This cannot be undone.', 'Delete', danger: true)) {
                      s.history.remove(w);
                      s.touch();
                    }
                  },
                  child: const Text('Delete'))),
        ],
      );

  String _record(Store s, String id) {
    final r = s.records(id);
    if (r == null) return '';
    if (r.$1 == 0) return 'Best ${r.$4} ${s.ex(id)?.mode == 't' ? 'seconds' : 'reps'}';
    return 'Heaviest ${s.fmt(r.$1)} ${s.unit}, estimated 1-rep max ${num1(s.show(r.$2).roundToDouble())} ${s.unit}';
  }

  /// Compares weekly averages and only speaks after two weeks of data.
  List<Widget> _weightAdvice(BuildContext context, Store s) {
    final p = s.profile;
    if (p == null) return [];
    final now = DateTime.now();
    List<double> span(int a, int b) =>
        [for (final e in s.body) if (now.difference(e.date).inDays >= a && now.difference(e.date).inDays < b) e.kg];
    final cur = span(0, 7), old = span(14, 21);
    String t;
    if (cur.length < 3 || old.length < 3) {
      t = 'Weigh in 3 or more mornings a week. After three weeks you get advice on calories.';
    } else {
      double avg(List<double> l) => l.reduce((a, b) => a + b) / l.length;
      final pct = (avg(cur) - avg(old)) / avg(old) / 2 * 100;
      t = 'You are changing ${pct.abs().toStringAsFixed(2)}% a week${pct.abs() < .02 ? '' : pct < 0 ? ' down' : ' up'}. ';
      if (p.goal == 'lose') {
        t += pct > -.25 ? 'Eat 150 to 200 kcal less a day, or walk 2,000 more steps.' : pct < -1 ? 'That is fast. Eat 150 to 200 kcal more a day.' : 'That is on track.';
      } else if (p.goal == 'gain') {
        t += pct < .1 ? 'Eat 100 to 150 kcal more a day.' : pct > .5 ? 'That is fast. Eat 100 to 150 kcal less a day.' : 'That is on track.';
      }
      // Never advise eating less when it would be unsafe.
      if ((p.healthFlag || p.bmi < 18.5 || p.age < 18) && t.contains('less a day')) t = 'Talk to a doctor before you change how much you eat.';
    }
    return [const SizedBox(height: 8), Text(t, style: context.t.bodyMedium)];
  }

  void _entries(BuildContext context, Store s) => showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (c) => StatefulBuilder(
            builder: (c, set) => SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                  Text('Weigh-ins', style: c.t.headlineSmall),
                  if (s.body.isEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('None left.', style: c.t.bodyMedium)),
                  for (final b in s.body.reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${s.fmt(b.kg)} ${s.unit}${b.waist == null ? '' : ', waist ${num1(b.waist!)} cm'}', style: c.t.titleMedium),
                      subtitle: Text(shortDate(b.date), style: c.t.bodySmall),
                      trailing: IconButton(
                          tooltip: 'Remove', icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            s.body.remove(b);
                            s.touch();
                            set(() {});
                          }),
                    ),
                ]),
              ),
            ),
          ));

  Future<void> _weigh(BuildContext context, Store s) async {
    var kg = s.body.lastOrNull?.kg ?? s.profile?.kg ?? 70;
    double? waist = s.body.lastOrNull?.waist;
    final ok = await showModalBottomSheet<bool>(
        context: context, isScrollControlled: true,
        builder: (c) => StatefulBuilder(
              builder: (c, set) => Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom + MediaQuery.paddingOf(c).bottom),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  NumberRow(label: 'Weight', value: s.show(kg), step: .1, min: 20, max: 700, unit: s.unit, onChanged: (v) => set(() => kg = s.read(v))),
                  NumberRow(label: 'Waist', value: waist ?? 0, step: .5, min: 0, max: 200, unit: 'cm', onChanged: (v) => set(() => waist = v < 40 ? null : v)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
                ]),
              ),
            ));
    if (ok != true) return;
    s.body.removeWhere((b) => DateUtils.isSameDay(b.date, DateTime.now()));
    s.body.add(BodyEntry(DateTime.now(), kg, waist: waist));
    s.profile?.kg = kg;
    s.touch();
  }
}

class ExerciseHistory extends StatelessWidget {
  final Exercise e;
  const ExerciseHistory(this.e, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final pts = <(DateTime, double)>[];
    var weighted = false;
    final logs = <(DateTime, ExLog)>[
      for (final w in s.history)
        for (final l in w.items)
          if (l.ex == e.id && l.work.isNotEmpty) (w.start, l)
    ];
    weighted = logs.any((l) => l.$2.work.any((x) => x.kg > 0));
    for (final (d, l) in logs) {
      pts.add((d, l.work.fold(0.0, (a, x) => math.max(a, weighted ? s.show(x.e1rm) : x.reps.toDouble()))));
    }
    if (pts.isEmpty) return Text('Log this exercise once to start a chart.', style: context.t.bodyMedium);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(weighted ? 'Estimated 1-rep max' : e.mode == 't' ? 'Longest set' : 'Most reps', style: context.t.titleSmall),
      LineChart(pts, weighted ? s.unit : e.mode == 't' ? 's' : 'reps'),
      const SizedBox(height: 12),
      for (final (d, l) in logs.reversed.take(12))
        Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('${shortDate(d)}: ${l.work.map((x) => '${x.kg > 0 ? '${s.fmt(x.kg)} × ' : ''}${x.reps}').join(', ')}${l.note.isEmpty ? '' : '. ${l.note}'}', style: context.t.bodyMedium)),
    ]);
  }
}

class MonthCalendar extends StatefulWidget {
  final Set<DateTime> days;
  const MonthCalendar(this.days, {super.key});
  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  DateTime m = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  Widget build(BuildContext context) {
    final p = context.c, n = DateUtils.getDaysInMonth(m.year, m.month), off = m.weekday - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Row(children: [
          IconButton(tooltip: 'Previous month', onPressed: () => setState(() => m = DateTime(m.year, m.month - 1)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Text('${_mon[m.month - 1]} ${m.year}', textAlign: TextAlign.center, style: context.t.titleMedium)),
          IconButton(tooltip: 'Next month', onPressed: () => setState(() => m = DateTime(m.year, m.month + 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        GridView.count(
          crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 1.2,
          children: [
            for (var i = 0; i < off; i++) const SizedBox(),
            for (var d = 1; d <= n; d++)
              () {
                final day = DateTime(m.year, m.month, d), on = widget.days.contains(day);
                return Center(
                  child: Container(
                    width: 34, height: 34, alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: on ? p.green : null,
                        border: DateUtils.isSameDay(day, DateTime.now()) ? Border.all(color: p.main, width: 2) : null),
                    child: Text('$d', style: ar(14, on ? 750 : 480, tab: true, color: on ? p.onGreen : p.ink)),
                  ),
                );
              }()
          ],
        ),
      ]),
    );
  }
}

class LineChart extends StatelessWidget {
  final List<(DateTime, double)> pts;
  final String unit;
  const LineChart(this.pts, this.unit, {super.key});
  @override
  Widget build(BuildContext context) {
    if (pts.isEmpty) return Text('Nothing here yet.', style: context.t.bodyMedium);
    final last = pts.last.$2;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(TextSpan(children: [
        TextSpan(text: num1((last * 10).round() / 10), style: ar(34, 800, wdth: 112, tab: true, color: context.c.ink)),
        TextSpan(text: ' $unit', style: ar(16, 500, color: context.c.soft)),
      ])),
      if (pts.length > 1) ...[
        Semantics(
            label: 'Chart from ${num1(pts.first.$2)} to ${num1(last)} $unit',
            child: SizedBox(height: 130, width: double.infinity, child: CustomPaint(painter: _Line(pts, context.c)))),
        Row(children: [Text(shortDate(pts.first.$1), style: context.t.bodySmall), const Spacer(), Text(shortDate(pts.last.$1), style: context.t.bodySmall)]),
      ],
    ]);
  }
}

class _Line extends CustomPainter {
  final List<(DateTime, double)> pts;
  final Palette p;
  _Line(this.pts, this.p);
  @override
  void paint(Canvas c, Size s) {
    final lo = pts.map((e) => e.$2).reduce(math.min), hi = pts.map((e) => e.$2).reduce(math.max);
    final pad = math.max((hi - lo) * .15, .5);
    final t0 = pts.first.$1.millisecondsSinceEpoch, span = math.max(1, pts.last.$1.millisecondsSinceEpoch - t0);
    Offset at((DateTime, double) e) => Offset(
        40 + (s.width - 50) * (e.$1.millisecondsSinceEpoch - t0) / span, s.height - 10 - (s.height - 20) * (e.$2 - lo + pad) / (hi - lo + 2 * pad));
    for (final v in {lo, hi}) {
      final y = at((pts.first.$1, v)).dy;
      c.drawLine(Offset(40, y), Offset(s.width, y), Paint()..color = p.line);
      (TextPainter(text: TextSpan(text: num1(hi - lo < 10 ? (v * 10).round() / 10 : v.roundToDouble()), style: ar(12.5, 550, tab: true, color: p.soft)), textDirection: TextDirection.ltr)..layout()).paint(c, Offset(0, y - 8));
    }
    final path = Path();
    for (final (i, e) in pts.indexed) {
      final o = at(e);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    c.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = p.main);
    if (pts.length <= 30) {
      for (final e in pts) {
        c.drawCircle(at(e), 4, Paint()..color = p.main);
      }
    }
  }

  @override
  bool shouldRepaint(_Line o) => true;
}
