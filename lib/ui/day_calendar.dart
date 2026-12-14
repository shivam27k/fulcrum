import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'progress.dart';
import 'theme.dart';

const dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// Text colour on any band.
const onBand = Colors.white;
const _bandInk = Color(0xFF17181B);

Color hueOf(DayKind k) => switch (k) { DayKind.lift => const Color(0xFFC83413), DayKind.walk => const Color(0xFF0B7A48), DayKind.rest => const Color(0xFF6A54D6) };

/// Narrow signage letters, used for the day and for doses.
TextStyle sign(double size, {Color? color}) => ar(size, 800, wdth: 66, h: 1, color: color, tab: true);

String dayDate(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
String weekdayDate(DateTime d) => '${dayNames[d.weekday - 1]}, ${dayDate(d)}';

/// Workouts logged on a day, oldest first.
List<Workout> loggedOn(Store s, DateTime d) => [for (final w in s.history) if (DateUtils.isSameDay(w.start, d)) w];

/// Minutes for the sets: work plus rest, and a minute to change over.
int setMinutes(Routine r) => (r.items.fold(0, (a, i) => a + i.sets * ((i.superset ? 20 : i.rest) + 40)) / 60 + r.items.length).round();

/// The day as a wall sign: its name, what it is for, how the time is spent and the week.
class DayBand extends StatefulWidget {
  final DateTime day;
  final Routine? plan;
  final ValueChanged<DateTime> onDay;
  const DayBand(this.day, this.plan, this.onDay, {super.key});
  @override
  State<DayBand> createState() => _DayBandState();
}

class _DayBandState extends State<DayBand> {
  bool month = false;
  late DateTime at = widget.day; // any day in the page on show

  @override
  void didUpdateWidget(DayBand old) {
    super.didUpdateWidget(old);
    if (old.day != widget.day) at = widget.day;
  }

  DateTime get today => DateUtils.dateOnly(DateTime.now());

  /// A week turns the chosen day with it, so the page always matches the strip.
  void _turn(int by) {
    if (month) return setState(() => at = DateTime(at.year, at.month + by));
    final d = widget.day;
    widget.onDay(DateTime(d.year, d.month, d.day + 7 * by));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), d = widget.day, plan = widget.plan;
    final planned = s.week.isNotEmpty, n = s.planDay(d), early = planned && n < 1;
    final logged = loggedOn(s, d), kind = logged.isNotEmpty || early ? DayKind.lift : s.kindOf(d), hue = hueOf(kind);
    final name = logged.isNotEmpty
        ? logged.last.name
        : plan?.name ?? switch (kind) { DayKind.walk => 'Brisk walk', DayKind.rest => 'Recovery', _ => d.isBefore(today) ? 'No workout logged' : 'Your own training' };
    final sub = [
      if (!early || logged.isNotEmpty) name,
      if (early) logged.isEmpty ? 'Plan starts ${weekdayDate(s.planStart)}' : 'before your plan' else if (planned) 'week ${(n - 1) ~/ 7 + 1}, day $n',
    ].join(', ');
    // Every row keeps its height on every day, so changing the day moves nothing.
    double tall(double v) => MediaQuery.textScalerOf(context).scale(v);
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
      color: hue,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${d == today ? 'Today, ' : ''}${dayDate(d)} ${d.year}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ar(15, 600, color: onBand)),
        const SizedBox(height: 4),
        SizedBox(
            height: tall(70),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Semantics(header: true, child: Text(dayNames[d.weekday - 1], style: sign(68, color: onBand))))),
        const SizedBox(height: 4),
        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ar(17, 620, h: 1.3, color: onBand)),
        const SizedBox(height: 8),
        _strip(context, s),
        if (planned) ...[
          const SizedBox(height: 4),
          SizedBox(height: tall(62), child: _timeline(d, plan, kind, logged.isNotEmpty, early)),
          const SizedBox(height: 10),
          SizedBox(height: tall(26) + 22, child: _tasks(context, s, d, n)),
        ],
      ]),
    );
  }

  /// Weigh in on Monday, Wednesday and Friday. Waist on Sunday, photos every second Sunday.
  Widget _tasks(BuildContext context, Store s, DateTime d, int n) {
    final b = s.body.where((x) => DateUtils.isSameDay(x.date, d)).firstOrNull;
    final t = [
      if (n > 0 && !d.isBefore(today)) ...[
      if (const {1, 3, 5}.contains(d.weekday)) ('Weigh in', b != null, Icons.monitor_weight_outlined),
      if (d.weekday == 7) ('Measure waist', b?.waist != null, Icons.straighten),
      if (d.weekday == 7 && ((n - 1) ~/ 7).isOdd) ('Take front and side photos', false, Icons.photo_camera_outlined),
      ],
    ];
    if (t.isEmpty) return Align(alignment: Alignment.centerLeft, child: Text('No check-ins this day', style: ar(14, 520, color: onBand)));
    return ListView.separated(
      scrollDirection: Axis.horizontal, itemCount: t.length, separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final (label, done, icon) = t[i];
        return ActionChip(
          avatar: Icon(done ? Icons.check : icon, size: 18, color: _bandInk),
          label: Text(done ? '$label: done' : label),
          labelStyle: ar(14, 620, color: _bandInk), backgroundColor: onBand, side: BorderSide.none,
          // Photos are taken in the camera app. Fulcrum only reminds.
          onPressed: () => d != today
              ? _say(context, 'That one is for ${weekdayDate(d)}.')
              : icon == Icons.photo_camera_outlined
                  ? _say(context, 'Use your camera app, in the same light each time.')
                  : weighIn(context, s),
        );
      },
    );
  }

  void _say(BuildContext context, String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Widget _timeline(DateTime d, Routine? r, DayKind kind, bool logged, bool early) {
    final List<(int, String, bool)> parts;
    if (r != null) {
      final m = setMinutes(r), short = m <= 20;
      parts = [(short ? 2 : 5, 'Warm up', false), (m, plural(r.setCount, 'set'), true), (short ? 2 : 3, 'Cool down', false)];
    } else if (kind == DayKind.walk && !logged) {
      parts = const [(2, 'Easy', false), (15, 'Brisk walk', true), (3, 'Slow', false)];
    } else {
      parts = [(0, logged ? 'Workout done' : kind == DayKind.rest ? 'Rest, or an easy walk if you like' : early ? 'Your plan has not started' : d.isBefore(today) ? 'Nothing logged' : 'Nothing planned', false)];
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, (m, t, hi)) in parts.indexed) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            // The main part is longest, and every label still fits.
            flex: hi ? 48 : 26,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              color: hi ? onBand : Colors.black.withValues(alpha: .2),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (m > 0) ...[Text('$m min', maxLines: 1, style: sign(22, color: hi ? _bandInk : onBand)), const SizedBox(height: 2)],
                Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: ar(m > 0 ? 13 : 15, 560, h: 1.2, color: hi ? _bandInk : onBand)),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _strip(BuildContext context, Store s) {
    DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));
    final monday = mondayOf(at), thisWeek = monday == mondayOf(today);
    final next = DateTime(monday.year, monday.month, monday.day + 7), end = DateTime(monday.year, monday.month, monday.day + 6);
    final trained = s.trainedDays, n = trained.where((d) => !d.isBefore(monday) && d.isBefore(next)).length, goal = s.week.length;
    final title = month
        ? '${monthNames[at.month - 1]} ${at.year}'
        : thisWeek
            ? (goal > 0 ? (n >= goal ? 'Week complete' : '$n of $goal this week') : '${plural(n, 'day')} this week')
            : '${monday.day}${monday.month == end.month ? '' : ' ${monthNames[monday.month - 1].substring(0, 3)}'} to ${end.day} ${monthNames[end.month - 1].substring(0, 3)}';
    final off = DateTime(at.year, at.month).weekday - 1, count = DateUtils.getDaysInMonth(at.year, at.month);
    final away = widget.day != today || (month && (at.year != today.year || at.month != today.month));
    Widget btn(String tip, IconData i, VoidCallback f) => IconButton(tooltip: tip, onPressed: f, icon: Icon(i, color: onBand));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _turn(v < 0 ? 1 : -1);
      },
      child: Column(children: [
        Row(children: [
          btn(month ? 'Previous month' : 'Previous week', Icons.chevron_left, () => _turn(-1)),
          Expanded(child: Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: ar(16, 700, color: onBand))),
          btn(month ? 'Next month' : 'Next week', Icons.chevron_right, () => _turn(1)),
        ]),
        const SizedBox(height: 4),
        if (!month)
          Row(children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(child: _cell(context, s, DateTime(monday.year, monday.month, monday.day + i), trained)),
            ],
          ])
        else ...[
          Row(children: [
            for (final d in dayNames) Expanded(child: ExcludeSemantics(child: Text(d.substring(0, 1), textAlign: TextAlign.center, style: ar(13, 600, color: onBand)))),
          ]),
          const SizedBox(height: 4),
          for (var row = 0; row < 6; row++) // always six, so months keep one height
            Row(children: [
              for (var i = row * 7; i < row * 7 + 7; i++)
                Expanded(
                    child: i < off || i >= off + count
                        ? SizedBox(height: MediaQuery.textScalerOf(context).scale(50))
                        : Padding(padding: const EdgeInsets.all(1.5), child: _cell(context, s, DateTime(at.year, at.month, i - off + 1), trained))),
            ]),
        ],
        SizedBox(height: 52, child: Row(children: [
          btn(month ? 'Show week' : 'Show month', month ? Icons.expand_less : Icons.calendar_month_outlined, () => setState(() {
                month = !month;
                at = widget.day;
              })),
          if (s.week.isNotEmpty) btn('Choose training days', Icons.tune, () => editSchedule(context)),
          const Spacer(),
          if (away)
            TextButton(
                style: TextButton.styleFrom(foregroundColor: onBand),
                onPressed: () {
                  setState(() => at = today);
                  widget.onDay(today);
                },
                child: const Text('Back to today'))
          else if (s.weekStreak > 1)
            Padding(padding: const EdgeInsets.only(right: 10), child: Text('${s.weekStreak} weeks in a row', style: ar(14, 620, color: onBand))),
        ])),
      ]),
    );
  }

  Widget _cell(BuildContext context, Store s, DateTime d, Set<DateTime> trained) {
    final on = trained.contains(d), plan = s.plannedOn(d), kind = s.kindOf(d), sel = d == widget.day, walked = s.walks.contains(dayKey(d));
    final ink = sel ? _bandInk : onBand;
    final tag = on
        ? loggedOn(s, d).last.name
        : plan?.name ?? (s.week.isEmpty || s.planDay(d) < 1 ? '' : switch (kind) { DayKind.walk => 'Walk', DayKind.rest => 'Rest', _ => '' });
    return Semantics(
      button: true, selected: sel, excludeSemantics: true, onTap: () => widget.onDay(d),
      label: '${weekdayDate(d)}${tag.isEmpty ? '' : ', $tag'}${on || walked ? ', done' : ''}',
      child: Material(
        key: ValueKey(d),
        color: sel ? onBand : Colors.black.withValues(alpha: month && plan == null && !on ? .06 : .2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: d == today && !sel ? const BorderSide(color: onBand, width: 2) : BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onDay(d),
          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(month ? 47 : 104),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: month ? 0 : 8, horizontal: 2),
              child: Column(mainAxisAlignment: month ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
                if (!month) Text(dayNames[d.weekday - 1].substring(0, 3), style: ar(12.5, 560, color: ink)),
                Text('${d.day}', style: sign(month ? 19 : 23, color: ink)),
                if (on || walked)
                  Icon(Icons.check, size: 14, color: ink)
                else if (month && plan != null)
                  Container(margin: const EdgeInsets.only(top: 4), width: 5, height: 5, decoration: BoxDecoration(color: ink, shape: BoxShape.circle)),
                if (!month) ...[
                  const SizedBox(height: 3),
                  Text(tag, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ar(12, 600, wdth: 80, h: 1.1, color: ink)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Advice for where you are in the plan.
String? planNote(Store s, DateTime d, int n) {
  if (s.week.isEmpty) return null;
  if (n < 1) return 'Your plan starts on ${weekdayDate(s.planStart)}.';
  if (s.returning && n <= 21) return 'Week ${(n - 1) ~/ 7 + 1} back: lighter weights and fewer sets. You reach normal training in week 4.';
  if (s.deloadDue && DateUtils.isSameDay(d, DateTime.now())) return 'Deload week: half the sets, and stop with 4 or more reps left. You come back stronger.';
  if ((s.profile?.tier ?? 0) == 0 && s.plannedOn(d) != null) {
    if (n <= 14) return 'Weeks 1 and 2: don’t go to failure. Finish feeling you could easily do more.';
    if (n <= 28) return 'Weeks 3 and 4: add 1 or 2 reps when it feels easy. Never trade form for heavier weight.';
  }
  return null;
}

Future<void> pickStart(BuildContext context, Store s) async {
  final t = DateTime.now();
  final d = await showDatePicker(context: context, initialDate: s.planStart, firstDate: DateTime(t.year - 5), lastDate: DateTime(t.year + 2), helpText: 'Plan start date');
  if (d == null) return;
  s.planStart = d;
  s.touch();
}

/// Choose when the plan starts, the weekdays and the order of the workouts.
void editSchedule(BuildContext context) => showModalBottomSheet(
    context: context, isScrollControlled: true, useSafeArea: true,
    builder: (_) => Builder(builder: (c) {
          final s = StoreScope.of(c), p = c.c;
          final ids = [for (final w in s.week) if (s.routine(w) != null) w];
          final wd = s.weekdays;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(c).bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Training days', style: c.t.headlineSmall),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                      label: Text(dayNames[d - 1].substring(0, 3)), selected: wd.contains(d),
                      // At least one day stays.
                      onSelected: wd.length == 1 && wd.contains(d)
                          ? null
                          : (v) {
                              s.trainDays = [for (final x in wd) if (x != d) x, if (v) d]..sort();
                              s.touch();
                            }),
              ]),
              const SizedBox(height: 8),
              if (wd.length != ids.length)
                Text('${plural(ids.length, 'workout')} over ${plural(wd.length, 'day')} a week. ${wd.length < ids.length ? 'The rest carry on into the next week.' : 'The order starts again when you reach the end.'}', style: c.t.bodyMedium)
              else if (wd.length < 6)
                Text('The other days are for a walk, with one day of rest.', style: c.t.bodyMedium),
              const SizedBox(height: 18),
              Text('Start date', style: c.t.headlineSmall),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => pickStart(c, s), icon: const Icon(Icons.event), label: Text('${weekdayDate(s.planStart)} ${s.planStart.year}')),
              const SizedBox(height: 18),
              Text('Order', style: c.t.headlineSmall),
              const SizedBox(height: 8),
              ReorderableListView(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), buildDefaultDragHandles: false,
                onReorder: (a, b) {
                  final o = [for (var i = 0; i < ids.length; i++) i];
                  if (b > a) b--;
                  o.insert(b, o.removeAt(a));
                  s.setWeek(o);
                },
                children: [
                  for (final (i, id) in ids.indexed)
                    ListTile(
                      key: ValueKey('$i$id'), contentPadding: EdgeInsets.zero,
                      title: Text(s.routine(id)!.name, style: c.t.titleMedium),
                      subtitle: i == s.cursor % ids.length ? Text('Next', style: ar(13.5, 600, color: p.main)) : null,
                      trailing: ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(14), child: Icon(Icons.drag_handle))),
                    ),
                ],
              ),
            ]),
          );
        }));
