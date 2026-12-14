import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../data/store.dart';
import '../rig/free.dart';
import '../rig/rig.dart';
import 'animator.dart';
import 'figure.dart';
import 'theme.dart';

/// A hands-on introduction. Every page has one thing to try; none is required.
class Tour extends StatefulWidget {
  final int start;
  const Tour({super.key, this.start = 0});
  @override
  State<Tour> createState() => _TourState();
}

/// Title, what to do, and the demo.
final tourPages = <(String, String, Widget)>[
  ('See every move', 'Drag the figure to look from any side. Red-orange shows the muscles at work.', const _TurnDemo()),
  ('Log a set in one tap', 'Tap the box when you finish a set. Rest starts by itself, and you get an alert even with the screen off.', const _LogDemo()),
  ('Add it, or take it away', 'Whatever you add, you can remove. Try both. In a workout you can also swipe a set left, and undo any removal.', const _AddDemo()),
  ('Build your own routines', 'On Today, tap New routine, add exercises and drag them into order. Turn on “Part of my weekly plan” to put one in your week.', const _OrderDemo()),
  ('Make an exercise, and animate it', 'Missing a move? Tap Custom on the Exercises tab. Add your notes, then drag the body into poses. Try a hand here.', const _PoseDemo()),
  ('Watch it add up', 'Progress keeps your records, calendar and body weight. Everything stays on this phone, so save a backup from the You tab now and then.', const _GrowDemo()),
];

class _TourState extends State<Tour> {
  late final pages = PageController(initialPage: widget.start);
  late int at = widget.start;

  void done() {
    final s = StoreScope.read(context);
    s.toured = true;
    s.touch();
    Navigator.pop(context);
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.c, last = at == tourPages.length - 1;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        at == 0 ? done() : pages.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(children: [
                Expanded(
                  child: Semantics(
                    label: 'Page ${at + 1} of ${tourPages.length}',
                    child: Row(children: [
                      for (var i = 0; i < tourPages.length; i++)
                        AnimatedContainer(
                            duration: const Duration(milliseconds: 250), margin: const EdgeInsets.only(right: 6), width: i == at ? 28 : 8, height: 8,
                            decoration: BoxDecoration(color: i == at ? p.main : p.line, borderRadius: BorderRadius.circular(4))),
                    ]),
                  ),
                ),
                TextButton(onPressed: done, child: Text(last ? 'Close' : 'Skip')),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: pages,
                // Demos use sideways drags, so pages turn with the button.
                physics: const NeverScrollableScrollPhysics(),
                itemCount: tourPages.length, onPageChanged: (i) => setState(() => at = i),
                itemBuilder: (_, i) {
                  final (title, body, demo) = tourPages[i];
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            child: ClipRRect(borderRadius: BorderRadius.circular(28), child: FigureStage(child: demo)))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: context.t.displaySmall?.copyWith(fontSize: 28)),
                        const SizedBox(height: 8),
                        Text(body, style: context.t.bodyLarge),
                      ]),
                    ),
                  ]);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(children: [
                if (at > 0) ...[
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(96, 54)),
                      onPressed: () => pages.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic), child: const Text('Back')),
                  const SizedBox(width: 10),
                ],
                Expanded(
                    child: FilledButton(
                        onPressed: last ? done : () => pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
                        child: Text(last ? 'Start training' : 'Next'))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _TurnDemo extends StatelessWidget {
  const _TurnDemo();
  @override
  Widget build(BuildContext context) => FigureView(builtInById['x48']!, interactive: true);
}

Widget _card(BuildContext context, {required List<Widget> children}) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );

Widget _row(BuildContext context, {required String n, required String text, required bool done, Widget? end}) {
  final p = context.c;
  return AnimatedContainer(
    duration: const Duration(milliseconds: 200), margin: const EdgeInsets.symmetric(vertical: 3), padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
    decoration: BoxDecoration(color: done ? p.greenWash : p.raised, borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Text(n, style: ar(16, 700, tab: true, color: p.soft)),
      const SizedBox(width: 14),
      Expanded(child: Text(text, style: ar(19, 720, wdth: 106, tab: true, color: p.ink))),
      ?end,
    ]),
  );
}

class _LogDemo extends StatefulWidget {
  const _LogDemo();
  @override
  State<_LogDemo> createState() => _LogDemoState();
}

class _LogDemoState extends State<_LogDemo> {
  final ticked = <int>{};
  @override
  Widget build(BuildContext context) {
    final p = context.c;
    return _card(context, children: [
      Text('Goblet squat', style: context.t.titleMedium),
      const SizedBox(height: 6),
      for (var i = 0; i < 3; i++)
        _row(context, n: '${i + 1}', text: '16 kg × 10', done: ticked.contains(i),
            end: IconButton(
                tooltip: 'Set ${i + 1} done', iconSize: 30,
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(() => ticked.contains(i) ? ticked.remove(i) : ticked.add(i));
                },
                icon: Icon(ticked.contains(i) ? Icons.check_box : Icons.check_box_outline_blank, color: ticked.contains(i) ? p.green : p.soft))),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        child: ticked.isEmpty
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(ticked.length), tween: Tween(begin: 90, end: 0), duration: const Duration(seconds: 90),
                  builder: (_, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FractionallySizedBox(widthFactor: v / 90, child: Container(height: 8, decoration: BoxDecoration(color: p.glow, borderRadius: BorderRadius.circular(4)))),
                    Text('Rest ${v.ceil() ~/ 60}:${(v.ceil() % 60).toString().padLeft(2, '0')}', style: ar(26, 800, wdth: 112, tab: true, color: p.ink)),
                  ]),
                )),
      ),
    ]);
  }
}

class _AddDemo extends StatefulWidget {
  const _AddDemo();
  @override
  State<_AddDemo> createState() => _AddDemoState();
}

class _AddDemoState extends State<_AddDemo> {
  int n = 2;
  @override
  Widget build(BuildContext context) => _card(context, children: [
        Text('Lat pulldown', style: context.t.titleMedium),
        const SizedBox(height: 6),
        AnimatedSize(
            duration: const Duration(milliseconds: 200), alignment: Alignment.topCenter,
            child: Column(children: [for (var i = 0; i < n; i++) _row(context, n: '${i + 1}', text: '35 kg × 10', done: false, end: const SizedBox(height: 44))])),
        if (n == 0) Text('No sets. Add one back.', style: context.t.bodyMedium),
        Wrap(children: [
          TextButton.icon(onPressed: n > 4 ? null : () => setState(() => n++), icon: const Icon(Icons.add), label: const Text('Add set')),
          TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: context.c.red),
              onPressed: n == 0 ? null : () => setState(() => n--), icon: const Icon(Icons.remove), label: const Text('Remove set')),
        ]),
      ]);
}

class _OrderDemo extends StatefulWidget {
  const _OrderDemo();
  @override
  State<_OrderDemo> createState() => _OrderDemoState();
}

class _OrderDemoState extends State<_OrderDemo> {
  final l = ['Push-up', 'One-arm DB row', 'Goblet squat', 'Forearm plank'];
  @override
  Widget build(BuildContext context) => Center(
        child: ReorderableListView(
          shrinkWrap: true, buildDefaultDragHandles: false, padding: const EdgeInsets.all(16),
          onReorder: (a, b) => setState(() => l.insert(b > a ? b - 1 : b, l.removeAt(a))),
          children: [
            for (final (i, e) in l.indexed)
              Padding(
                key: ValueKey(e), padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: context.c.surface, borderRadius: BorderRadius.circular(16),
                  child: Row(children: [
                    const SizedBox(width: 16),
                    Expanded(child: Text(e, style: context.t.titleMedium)),
                    ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(16), child: Icon(Icons.drag_handle))),
                  ]),
                ),
              ),
          ],
        ),
      );
}

class _PoseDemo extends StatefulWidget {
  const _PoseDemo();
  @override
  State<_PoseDemo> createState() => _PoseDemoState();
}

class _PoseDemoState extends State<_PoseDemo> {
  final FreeMotion m = startPositions['Standing']!();
  String? held;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest, p = context.c, pose = m.poses.first;
        final cam = Cam(const V3(0, .95, 0), 1.5708, size.height * .38, size);
        return GestureDetector(
          onPanDown: (d) => setState(() {
            final s = pose.solve();
            (String, double)? best;
            for (final k in ['handL', 'handR', 'ankleL', 'ankleR']) {
              final q = (cam(s[k]).$1 - d.localPosition).distance;
              if (q < 60 && (best == null || q < best.$2)) best = (k, q);
            }
            held = best?.$1;
          }),
          onPanUpdate: (d) {
            final k = held;
            if (k == null) return;
            final side = k.substring(k.length - 1), map = k.startsWith('hand') ? pose.hand : pose.foot;
            setState(() {
              map[side] = map[side]! + cam.drag(d.delta);
              pose.clamp();
            });
          },
          onPanEnd: (_) => setState(() => held = null),
          child: CustomPaint(
              size: Size.infinite,
              painter: FigurePainter.of(m, const {}, ValueNotifier(0), 1.5708, p, cam: cam, pose: pose.solve()),
              foregroundPainter: _Dots([for (final k in ['handL', 'handR', 'ankleL', 'ankleR']) (cam(pose.solve()[k]).$1, k == held)], p)),
        );
      });
}

class _Dots extends CustomPainter {
  final List<(Offset, bool)> d;
  final Palette p;
  _Dots(this.d, this.p);
  @override
  void paint(Canvas c, Size s) {
    for (final (o, on) in d) {
      c.drawCircle(o, on ? 16 : 12, Paint()..color = p.surface);
      c.drawCircle(o, on ? 13 : 9, Paint()..color = on ? p.warm : p.main);
    }
  }

  @override
  bool shouldRepaint(_Dots o) => true;
}

class _GrowDemo extends StatelessWidget {
  const _GrowDemo();
  @override
  Widget build(BuildContext context) {
    final p = context.c;
    const v = [.28, .34, .33, .46, .52, .6, .58, .74, .88];
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, x) in v.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: x), duration: Duration(milliseconds: 500 + i * 110), curve: Curves.easeOutCubic,
                builder: (_, h, _) => FractionallySizedBox(
                    heightFactor: h, alignment: Alignment.bottomCenter,
                    child: DecoratedBox(decoration: BoxDecoration(color: i == v.length - 1 ? p.warm : p.main, borderRadius: BorderRadius.circular(10)))),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Short answers, reachable any time from the You tab.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  static const _qa = [
    ('Start a workout', 'On Today, tap Start workout for the next one in your plan, Start beside any routine, or Empty workout to begin from nothing.'),
    ('Log, change or remove a set', 'Tap the numbers to change weight and reps. Tap the box when it is done. To remove a set, swipe it left, tap Remove set under the list, or open the set and tap Remove this set.'),
    ('Swap, move or remove an exercise', 'In a workout, tap the three dots on the exercise. You can swap it, move it up or down, add warm-ups, see plates, write a note or remove it.'),
    ('Rest timer', 'It starts when you tick a set. Add or take 15 seconds, or skip it. The alert works with the screen off if you allow notifications.'),
    ('Routines', 'On Today, tap New routine. Add exercises, drag the handle to reorder, tap one to set reps and rest, and tap the cross to take it out.'),
    ('See and change your days', 'The calendar on Today names the workout on each day. Tap a day to see it, swipe for other weeks, or open the whole month. Tap the sliders to choose your training days, start date and order. If you miss a workout, it moves to your next training day.'),
    ('Change your plan', 'On You, tap Change my plan. Routines you made yourself are kept.'),
    ('Add your own exercise', 'On Exercises, tap Custom. Give it a name, muscles, equipment, set-up notes, tips and mistakes to avoid.'),
    ('Animate your exercise', 'Open your exercise, tap edit, then Animate it. Choose a start, drag the dots to pose the body, add a second pose and play it. Use Side and Front to move parts in both directions.'),
    ('Poses, timing and jumps', 'Tap the seconds under the poses to change the speed or add a jump. “Both sides” moves left and right together. “Keep hands in place” holds the hands while the body moves.'),
    ('Copy a built-in exercise', 'Open any exercise and tap the copy icon. You get your own version with its animation, ready to change.'),
    ('Delete your exercise', 'Open it and tap the bin, or hold your finger on it in the list. Sets you logged stay in your history.'),
    ('Keep your data safe', 'On You, tap Save backup and keep the file somewhere safe. Restore reads it back, on this phone or another one. Your own exercises and animations are included.'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('How Fulcrum works')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Tour())), child: const Text('Take the tour')),
            const SizedBox(height: 16),
            for (final (q, a) in _qa)
              ExpansionTile(
                  tilePadding: EdgeInsets.zero, shape: const Border(), childrenPadding: const EdgeInsets.only(bottom: 14), expandedAlignment: Alignment.centerLeft,
                  title: Text(q, style: context.t.titleMedium), children: [Text(a, style: context.t.bodyLarge)]),
          ]),
        ),
      );
}
