import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../data/planner.dart';
import '../data/store.dart';
import 'figure.dart';
import 'theme.dart';

class Onboarding extends StatefulWidget {
  final Profile? existing;
  const Onboarding({super.key, this.existing});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

const _health = [
  'Heart condition or high blood pressure', 'Chest pain at rest or during activity', 'Dizziness or fainting in the last year',
  'Another long-term condition', 'Medication for a long-term condition', 'Bone or joint problem that exercise could worsen',
  'Told to exercise only under supervision', 'Pregnant', 'Under 18, or over 70 and inactive', 'Diabetes or kidney disease',
  'Eating disorder, now or in the past',
];

class _OnboardingState extends State<Onboarding> {
  late Profile p = widget.existing == null ? Profile() : Profile.from(widget.existing!.toJson());
  int step = 0;
  final flags = <int>{};
  late bool welcome = widget.existing == null;

  /// Own routines: only the health questions, no plan.
  bool own = false;

  static const last = 5;

  @override
  void initState() {
    super.initState();
    if (widget.existing?.healthFlag ?? false) flags.add(-1);
  }

  void go(int d) {
    FocusScope.of(context).unfocus();
    setState(() => step += d);
  }

  void finish() {
    p.healthFlag = flags.isNotEmpty;
    StoreScope.read(context).installPlan(p);
    if (widget.existing != null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (welcome) return _welcome(context);
    if (own) return _ownHealth(context);
    final pages = [_goal, _schedule, _equipment, _body, _healthPage, _preview];
    return PopScope(
      canPop: step == 0 && widget.existing != null,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        step > 0 ? go(-1) : setState(() => welcome = true);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () {
            if (step > 0) {
              go(-1);
            } else if (widget.existing != null) {
              Navigator.pop(context);
            } else {
              setState(() => welcome = true);
            }
          }),
          title: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
                tween: Tween(end: (step + 1) / (last + 1)),
                duration: const Duration(milliseconds: 250),
                builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, color: context.c.main, backgroundColor: context.c.line)),
          ),
          actions: const [SizedBox(width: 24)],
        ),
        body: SafeArea(
          child: Column(children: [
            Expanded(
                child: ListView(
                    key: ValueKey(step), padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: pages[step](context))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: step == last ? finish : () => go(1),
                      child: Text(step == last ? 'Use this plan' : step == last - 1 ? 'See my plan' : 'Continue'))),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _ownHealth(BuildContext context) {
    void back() => setState(() {
          own = false;
          welcome = true;
        });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => back(),
      child: Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: back)),
        body: SafeArea(
          child: Column(children: [
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: _healthPage(context))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () {
                        final s = StoreScope.read(context);
                        s.profile = Profile()..healthFlag = flags.isNotEmpty;
                        s.touch();
                      },
                      child: const Text('Make my own'))),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _welcome(BuildContext context) {
    final p = Palette.light;
    return Scaffold(
      backgroundColor: p.main,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
                tween: Tween(begin: -32, end: -9),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.elasticOut,
                builder: (_, t, _) => SizedBox(
                    width: 148, height: 170, child: CustomPaint(painter: LogoPainter(const Color(0xFFFFFFFF), Palette.dark.glow, tilt: t)))),
            const SizedBox(height: 28),
            Text('Fulcrum', style: ar(54, 850, wdth: 120, h: 1, color: Colors.white)),
            const SizedBox(height: 14),
            Text('Get a workout plan that fits you, see every move in 3D, and log each set in one tap.',
                style: ar(19, 450, h: 1.4, color: Colors.white)),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: p.glow, foregroundColor: p.onGlow),
                  onPressed: () => setState(() => welcome = false),
                  child: const Text('Build my plan')),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => setState(() {
                        own = true;
                        welcome = false;
                      }),
                  child: const Text('I’ll make my own')),
            ),
            const SizedBox(height: 8),
            Center(child: Text('No account and no ads. Your data stays on this phone.', style: ar(13.5, 480, color: Colors.white))),
          ]),
        ),
      ),
    );
  }

  Widget _h(String s, [String? sub]) => Padding(
      padding: const EdgeInsets.only(bottom: 16, top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s, style: context.t.headlineSmall),
        if (sub != null) ...[const SizedBox(height: 6), Text(sub, style: context.t.bodySmall)],
      ]));

  Widget _opt(String title, String? sub, bool on, VoidCallback tap, {bool multi = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: on ? context.c.mainWash : context.c.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? context.c.main : context.c.line, width: on ? 2 : 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(tap),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: context.t.titleMedium),
                  if (sub != null) Text(sub, style: context.t.bodySmall),
                ])),
                Icon(on ? (multi ? Icons.check_box : Icons.check_circle) : (multi ? Icons.check_box_outline_blank : Icons.circle_outlined),
                    color: on ? context.c.main : context.c.soft),
              ]),
            ),
          ),
        ),
      );

  List<Widget> _goal(BuildContext c) => [
        _h('What do you want most?'),
        for (final g in const [
          ('lose', 'Lose fat', 'Keep muscle while losing weight'), ('recomp', 'Lose fat and build muscle', 'Change shape at a similar weight'),
          ('gain', 'Build muscle', 'Gain size slowly'), ('strength', 'Get stronger', 'Lift heavier on the main lifts'),
          ('fitness', 'General fitness', 'Feel better and move well'),
        ])
          _opt(g.$2, g.$3, p.goal == g.$1, () => p.goal = g.$1),
        const SizedBox(height: 16),
        _h('How long have you been lifting?'),
        for (final (i, l) in const ['Never', 'Under 6 months', '6 months to 2 years', 'Over 2 years', 'Coming back after a break'].indexed)
          _opt(l, i == 4 ? 'Starts light and builds up over four weeks' : null, p.level == i, () => p.level = i),
      ];

  Widget _seg(String label, List<int> opts, int val, String Function(int) f, ValueChanged<int> on) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _h(label),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in opts)
            ChoiceChip(
                label: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: Text(f(o))),
                selected: o == val, onSelected: (_) => setState(() => on(o))),
        ]),
        const SizedBox(height: 24),
      ]);

  List<Widget> _schedule(BuildContext c) => [
        _seg('How many days a week?', const [2, 3, 4, 5, 6], p.days, (v) => '$v days', (v) => p.days = v),
        if (p.tier < 2 && p.days > 4)
          Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text('3 or 4 days are plenty while you are new. With ${p.days}, each session is shorter so you still recover.', style: c.t.bodyMedium)),
        _seg('How long is each session?', const [20, 30, 45, 60], p.minutes, (v) => '$v min', (v) => p.minutes = v),
        _h('How active is the rest of your day?'),
        for (final a in const [(1.2, 'Mostly sitting'), (1.375, 'Some walking'), (1.55, 'On my feet a lot'), (1.725, 'Physical job'), (1.9, 'Very heavy physical work')])
          _opt(a.$2, null, p.activity == a.$1, () => p.activity = a.$1),
      ];

  List<Widget> _equipment(BuildContext c) => [
        _h('What can you use?', 'Pick everything you have. Leave it empty for bodyweight only.'),
        _opt('Full gym', 'Everything below', p.equipment.length == equipmentNames.length,
            () => p.equipment.length == equipmentNames.length ? p.equipment.clear() : p.equipment.addAll(equipmentNames.keys), multi: true),
        for (final e in equipmentNames.entries)
          _opt(e.value, null, p.equipment.contains(e.key),
              () => p.equipment.contains(e.key) ? p.equipment.remove(e.key) : p.equipment.add(e.key), multi: true),
        const SizedBox(height: 16),
        _h('Anything to protect?', 'The plan leaves out moves that load these areas.'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in const {'knee': 'Knees', 'back': 'Lower back', 'shoulder': 'Shoulders', 'wrist': 'Wrists'}.entries)
            FilterChip(
                label: Text(a.value), selected: p.avoid.contains(a.key),
                onSelected: (v) => setState(() => v ? p.avoid.add(a.key) : p.avoid.remove(a.key))),
        ]),
      ];

  List<Widget> _body(BuildContext c) => [
        _h('About you', 'Used for calories and protein. It never leaves this phone.'),
        Row(children: [
          Expanded(
              child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: 'm', label: Text('Male')), ButtonSegment(value: 'f', label: Text('Female'))],
                  selected: {p.sex}, onSelectionChanged: (v) => setState(() => p.sex = v.first))),
          const SizedBox(width: 12),
          Expanded(
              child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: false, label: Text('kg')), ButtonSegment(value: true, label: Text('lb'))],
                  selected: {p.lb}, onSelectionChanged: (v) => setState(() => p.lb = v.first))),
        ]),
        const SizedBox(height: 12),
        NumberRow(label: 'Age', value: p.age.toDouble(), step: 1, min: 13, max: 95, unit: 'years', onChanged: (v) => setState(() => p.age = v.round())),
        NumberRow(label: 'Height', value: p.cm, step: 1, min: 120, max: 230, unit: 'cm', onChanged: (v) => setState(() => p.cm = v)),
        NumberRow(
            key: ValueKey(p.lb), label: 'Weight', value: p.lb ? p.kg * 2.2046226 : p.kg, step: .5, min: p.lb ? 66 : 30, max: p.lb ? 660 : 300, unit: p.lb ? 'lb' : 'kg',
            onChanged: (v) => setState(() => p.kg = p.lb ? v / 2.2046226 : v)),
        NumberRow(label: 'Waist (optional)', value: p.waist ?? 0, step: 1, min: 0, max: 200, unit: 'cm', onChanged: (v) => setState(() => p.waist = v < 40 ? null : v)),
        if (p.goal == 'lose' && p.bmi < 18.5)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Your weight is below the healthy range, so this plan keeps calories at maintenance instead of cutting them.',
                  style: c.t.bodyMedium)),
      ];

  List<Widget> _healthPage(BuildContext c) => [
        _h('Do any of these apply?', 'Tick all that do, or continue if none.'),
        if (widget.existing?.healthFlag ?? false)
          _opt('Something I ticked before still applies', null, flags.contains(-1), () => flags.contains(-1) ? flags.remove(-1) : flags.add(-1), multi: true),
        for (final (i, h) in _health.indexed)
          _opt(h, null, flags.contains(i), () => flags.contains(i) ? flags.remove(i) : flags.add(i), multi: true),
        if (flags.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(own ? 'Talk to a doctor before you start. Keep loads light and reps higher, and leave out barbell lifts.' : 'Talk to a doctor before you start. Your plan will use lighter loads, higher reps and no barbell lifts.',
                  style: c.t.bodyLarge)),
        const SizedBox(height: 16),
        Text('Stop and get help if you feel chest pain, unusual breathlessness, palpitations, faintness or sharp joint pain, or notice dark urine.',
            style: c.t.bodySmall),
      ];

  String _volumeNote(Map<String, int> vol) {
    final (lo, hi) = weeklyTarget(p);
    final can = {for (final e in builtIn) if (e.pattern != 'cardio' && allowed(e, p)) ...e.groups};
    final none = [for (final g in targetGroups) if (!can.contains(g)) g.toLowerCase()];
    final low = [for (final g in targetGroups) if (can.contains(g) && (vol[g] ?? 0) < lo) g.toLowerCase()];
    final high = [for (final g in targetGroups) if ((vol[g] ?? 0) > hi) g.toLowerCase()];
    return [
      'The target for you is $lo to $hi.',
      if (low.isNotEmpty) 'This week falls short for ${_names(low)}. More days, longer sessions or more equipment can help.',
      if (high.isNotEmpty) 'It goes over for ${_names(high)}, because the moves you can do share muscles.',
      if (none.isNotEmpty) 'Nothing in your setup trains ${_names(none)} directly.',
    ].join(' ');
  }

  List<Widget> _preview(BuildContext c) {
    p.healthFlag = flags.isNotEmpty;
    final plan = generatePlan(p), names = split(p), n = nutrition(p);
    final vol = weeklySets(plan, names, (id) => builtInById[id]);
    return [
      _h('Your week', '${names.length} sessions of up to ${p.minutes} minutes. You can choose the weekdays on Today, and change anything later.'),
      for (final (i, name) in names.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: () {
            final r = plan.firstWhere((x) => x.name == name);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Day ${i + 1}: $name', style: c.t.titleMedium),
              const SizedBox(height: 4),
              Text(r.items.map((x) => builtInById[x.ex]!.name).join(', '), style: c.t.bodyMedium),
              Text(plural(r.setCount, 'set'), style: c.t.bodySmall),
            ]);
          }(),
        ),
      const Divider(),
      const SizedBox(height: 16),
      Text('Eat about ${(n.kcal / 10).round() * 10} kcal and ${n.protein.round()} g protein a day', style: c.t.titleMedium),
      const SizedBox(height: 4),
      Text('These are estimates, not medical advice.', style: c.t.bodySmall),
      const SizedBox(height: 16),
      Text('Hard sets per muscle each week', style: c.t.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 14, runSpacing: 6, children: [
        for (final g in targetGroups) Text('$g ${vol[g] ?? 0}', style: c.t.bodyMedium),
      ]),
      const SizedBox(height: 8),
      Text(_volumeNote(vol), style: c.t.bodySmall),
    ];
  }
}

String _names(List<String> l) => l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} and ${l.last}';

/// Label, value you can type, and 48dp steppers.
class NumberRow extends StatefulWidget {
  final String label, unit;
  final double value, step, min, max;
  final ValueChanged<double> onChanged;
  const NumberRow({super.key, required this.label, required this.value, required this.step, required this.min, required this.max, this.unit = '', required this.onChanged});
  @override
  State<NumberRow> createState() => _NumberRowState();
}

class _NumberRowState extends State<NumberRow> {
  late final ctl = TextEditingController(text: _text);
  String get _text => widget.value == 0 ? '' : num1((widget.value * 10).round() / 10);

  void set(double v) {
    v = v.clamp(widget.min, widget.max).toDouble();
    ctl.text = v == 0 ? '' : num1((v * 10).round() / 10);
    widget.onChanged(v);
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: Text(widget.label, style: context.t.titleMedium)),
          IconButton.filledTonal(tooltip: 'Less', onPressed: () => set(widget.value - widget.step), icon: const Icon(Icons.remove), constraints: const BoxConstraints(minWidth: 48, minHeight: 48)),
          SizedBox(
            width: 104,
            child: TextField(
              controller: ctl, textAlign: TextAlign.center, style: ar(18, 650, tab: true, color: context.c.ink),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(suffixText: widget.unit, suffixStyle: context.t.bodySmall, isDense: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none),
              onChanged: (s) {
                final v = double.tryParse(s.replaceAll(',', '.'));
                if (v != null && v >= widget.min && v <= widget.max) widget.onChanged(v);
              },
              onTapOutside: (_) {
                FocusScope.of(context).unfocus();
                ctl.text = _text;
              },
            ),
          ),
          IconButton.filledTonal(tooltip: 'More', onPressed: () => set(widget.value == 0 && widget.min == 0 ? 80 : widget.value + widget.step), icon: const Icon(Icons.add), constraints: const BoxConstraints(minWidth: 48, minHeight: 48)),
        ]),
      );
}
