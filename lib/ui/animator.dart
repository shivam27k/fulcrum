import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../data/motions.dart';
import '../data/store.dart';
import '../rig/free.dart';
import '../rig/rig.dart';
import 'figure.dart';
import 'home.dart';
import 'library.dart';
import 'theme.dart';

/// Starting positions, taken from the built-in moves.
final Map<String, FreeMotion Function()> startPositions = {
  'Standing': () => _first(1),
  'Sitting': () => _first(13, props: true),
  'On your back': () => _first(7),
  'On all fours': () => _first(43),
  'Push-up': () => _first(16),
  'Hanging': () => _first(33, props: true),
};
FreeMotion _first(int n, {bool props = false}) =>
    FreeMotion([FreePose.of(motions[n - 1].at(1e-4))], props: props ? [...motions[n - 1].props] : const []);

const _gear = {
  'dumbbells': 'Dumbbells', 'barbell': 'Barbell in hands', 'barbellBack': 'Barbell on back', 'chestWeight': 'Weight at chest',
  'bench': 'Bench or box', 'bar': 'Pull-up bar', 'cable': 'Cable',
};
const _gearStart = {
  'bench': [-.3, .3, .45, .2], 'bar': [.06, 2.1], 'cable': [1.1, 1.2],
};

/// Build an animation by dragging the body into poses. Returns the result.
class Animator extends StatefulWidget {
  final FreeMotion? start;
  final List<String> groups;
  const Animator({super.key, this.start, this.groups = const []});
  @override
  State<Animator> createState() => _AnimatorState();
}

class _AnimatorState extends State<Animator> with SingleTickerProviderStateMixin {
  late FreeMotion m = widget.start?.copy() ?? startPositions['Standing']!();
  late bool choosing = widget.start == null;
  int at = 0;
  String view = 'Side';
  bool both = true, pinHands = false, playing = false, changed = false;
  String? held;
  final undo = <String>[], redo = <String>[];
  final time = ValueNotifier<double>(0);
  late final Ticker tick;
  Size size = Size.zero;
  late final String clean;

  FreePose get pose => m.poses[at];

  @override
  void initState() {
    super.initState();
    clean = jsonEncode(m.toJson());
    tick = createTicker((d) => time.value = d.inMicroseconds / 1e6);
  }

  @override
  void dispose() {
    tick.dispose();
    time.dispose();
    super.dispose();
  }

  /// A still camera that fits every pose.
  Cam get cam {
    var lo = const V3(-.5, 0, -.4), hi = const V3(.5, 1.8, .4);
    for (final p in m.poses) {
      for (final v in p.solve(p.jump).j.values) {
        lo = V3(math.min(lo.x, v.x), 0, math.min(lo.z, v.z));
        hi = V3(math.max(hi.x, v.x), math.max(hi.y, v.y + .1), math.max(hi.z, v.z));
      }
    }
    for (final g in m.props.where((g) => g.kind == 'bar' || g.kind == 'cable')) {
      hi = V3(math.max(hi.x, g.v[0]), math.max(hi.y, g.v[1]), hi.z);
    }
    final c = (lo + hi) * .5, r = math.max(hi.x - lo.x, hi.z - lo.z) / 2 + .25;
    return Cam(c, viewYaws[view]!, math.min(size.width * .47 / r, size.height * .44 / (hi.y / 2 + .1)), size);
  }

  Cam? _held; // frozen during a drag so the figure does not move under the finger

  void mark() {
    undo.add(jsonEncode(m.toJson()));
    if (undo.length > 60) undo.removeAt(0);
    redo.clear();
  }

  void edit(VoidCallback f) {
    mark();
    setState(f);
  }

  void _travel(List<String> from, List<String> to) {
    if (from.isEmpty) return;
    HapticFeedback.selectionClick();
    to.add(jsonEncode(m.toJson()));
    setState(() {
      m = FreeMotion.from(jsonDecode(from.removeLast()));
      at = at.clamp(0, m.poses.length - 1);
    });
  }

  void play(bool on) {
    setState(() {
      playing = on;
      if (on) {
        // Painters cache by motion, so playback gets a fresh copy.
        m = m.copy();
        tick.stop();
        tick.start();
      } else {
        tick.stop();
      }
    });
  }

  // ---- handles
  static const _names = ['chest', 'pelvis', 'handL', 'handR', 'ankleL', 'ankleR', 'elbowL', 'elbowR', 'kneeL', 'kneeR', 'toeL', 'toeR'];
  V3 _pos(Skeleton s, String k) => k == 'chest' ? s['neck'] : s[k];

  String? _hit(Offset p) {
    final c = cam, s = pose.solve();
    String? best;
    var bd = 34.0;
    for (final k in _names) {
      final (o, z) = c(_pos(s, k));
      // Small parts give way a little to the main ones; nearer beats farther.
      final d = (o - p).distance + (k.startsWith('elbow') || k.startsWith('knee') || k.startsWith('toe') ? 5 : 0) - z * 4;
      if (d < bd) {
        bd = d;
        best = k;
      }
    }
    return best;
  }

  V3 _mirror(V3 v, FreePose p) {
    // Reflect through the body's own middle.
    final l = p.lat;
    return v - l * (2 * (v - p.pelvis).dot(l));
  }

  V3 _mirrorDir(V3 v, FreePose p) => v - p.lat * (2 * v.dot(p.lat));

  void _drag(String k, V3 d) {
    final p = pose;
    if (k == 'pelvis') {
      p.pelvis = p.pelvis + d;
      for (final s in ['L', 'R']) {
        if (p.foot[s]!.y > .12 && !m.props.any((x) => x.kind == 'bench')) p.foot[s] = p.foot[s]! + d;
        if (!pinHands && p.hand[s]!.y > .06) p.hand[s] = p.hand[s]! + d;
      }
    } else if (k == 'chest') {
      final old = {for (final s in ['L', 'R']) s: p.shoulder(s)};
      final up = (p.neck + d - p.pelvis).unit;
      // Carry the facing direction round with the trunk.
      final a = p.up, axis = V3(a.y * up.z - a.z * up.y, a.z * up.x - a.x * up.z, a.x * up.y - a.y * up.x);
      final sin = axis.len, cos = a.dot(up);
      if (sin > 1e-6) {
        final n = axis * (1 / sin);
        V3 rot(V3 v) => v * cos + V3(n.y * v.z - n.z * v.y, n.z * v.x - n.x * v.z, n.x * v.y - n.y * v.x) * sin + n * (n.dot(v) * (1 - cos));
        p.fwd = rot(p.fwd);
        for (final s in ['L', 'R']) {
          if (!pinHands && p.hand[s]!.y > .06) {
            p.elbow[s] = rot(p.elbow[s]!);
            p.hand[s] = rot(p.hand[s]! - old[s]!) + old[s]!;
          }
        }
      }
      p.up = up;
      p.fwd = (p.fwd - up * p.fwd.dot(up)).unit;
      for (final s in ['L', 'R']) {
        if (!pinHands && p.hand[s]!.y > .06) p.hand[s] = p.hand[s]! + (p.shoulder(s) - old[s]!);
      }
    } else {
      final s = k.substring(k.length - 1), o = s == 'L' ? 'R' : 'L', part = k.substring(0, k.length - 1);
      final sk = pose.solve();
      switch (part) {
        case 'hand':
          p.hand[s] = p.hand[s]! + d;
          if (both) p.hand[o] = _mirror(p.hand[s]!, p);
        case 'ankle':
          p.foot[s] = p.foot[s]! + d;
          // A foot that comes back to the floor lies flat again.
          if (p.foot[s]!.y < .085) p.toe[s] = V3(p.fwd.y.abs() > .8 ? 1 : p.fwd.x, -.32, p.fwd.y.abs() > .8 ? 0 : p.fwd.z).unit;
          if (both) {
            p.foot[o] = _mirror(p.foot[s]!, p);
            p.toe[o] = _mirrorDir(p.toe[s]!, p);
          }
        case 'elbow' || 'knee':
          final root = part == 'elbow' ? sk['sh$s'] : sk['hip$s'], end = part == 'elbow' ? sk['hand$s'] : sk['ankle$s'];
          final along = (end - root).unit, q = sk[k] + d - root;
          final dir = q - along * q.dot(along);
          if (dir.len < .02) break;
          final map = part == 'elbow' ? p.elbow : p.knee;
          map[s] = dir.unit;
          if (both) map[o] = _mirrorDir(dir.unit, p);
        case 'toe':
          final dir = sk[k] + d - sk['ankle$s'];
          if (dir.len > .02) p.toe[s] = dir.unit;
          if (both) p.toe[o] = _mirrorDir(p.toe[s]!, p);
      }
    }
    p.clamp();
    changed = true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.c;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (jsonEncode(m.toJson()) == clean || await confirm(context, 'Leave without saving?', 'Changes to this animation will be lost.', 'Leave', danger: true)) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Animate'),
          actions: [
            IconButton(tooltip: 'Undo', onPressed: undo.isEmpty || playing ? null : () => _travel(undo, redo), icon: const Icon(Icons.undo)),
            IconButton(tooltip: 'Redo', onPressed: redo.isEmpty || playing ? null : () => _travel(redo, undo), icon: const Icon(Icons.redo)),
            Padding(
                padding: const EdgeInsets.only(right: 12, left: 4),
                child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(72, 46)),
                    onPressed: choosing ? null : () => Navigator.pop(context, m.copy()), child: const Text('Save'))),
          ],
        ),
        body: SafeArea(child: choosing ? _choose(context) : _editor(context, p)),
      ),
    );
  }

  Widget _choose(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        Text('Where does it start?', style: context.t.headlineSmall),
        const SizedBox(height: 4),
        Text('Pick the closest position. You can drag every part after this.', style: context.t.bodyMedium),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.05,
          children: [
            for (final e in startPositions.entries)
              Material(
                color: context.c.surface, borderRadius: BorderRadius.circular(18), clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _begin(e.value()),
                  child: Column(children: [
                    Expanded(child: IgnorePointer(child: SizedBox.expand(child: StillMotion(e.value())))),
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(e.key, style: context.t.titleMedium)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton(
            onPressed: () async {
              final e = await Navigator.of(context).push<Exercise>(MaterialPageRoute(
                  builder: (c) => Scaffold(appBar: AppBar(), body: SafeArea(child: Library(animatedOnly: true, title: 'Copy the moves of', onPick: (e) => Navigator.pop(c, e))))));
              if (e != null && mounted) _begin(FreeMotion.copyOf(e.motion));
            },
            child: const Text('Copy from another exercise')),
      ]);

  void _begin(FreeMotion x) => setState(() {
        m = x;
        at = 0;
        choosing = false;
      });

  Widget _editor(BuildContext context, Palette p) {
    final zones = {for (final g in widget.groups) ...zonesOf(g)};
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          if (size != box.biggest) {
            // The pose strip is drawn before the stage knows its size.
            size = box.biggest;
            WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() {}) : null);
          }
          final c = _held ?? cam;
          return Stack(children: [
            Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.skyTop, p.skyLow])))),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanDown: playing
                    ? null
                    : (d) => setState(() {
                          held = _hit(d.localPosition);
                          _held = held == null ? null : cam;
                          if (held != null) {
                            mark();
                            HapticFeedback.selectionClick();
                          }
                        }),
                onPanUpdate: (d) {
                  if (playing || held == null) return;
                  setState(() => _drag(held!, (_held ?? c).drag(d.delta)));
                },
                onPanEnd: (_) => _drop(),
                onPanCancel: _drop,
                child: Semantics(
                  label: 'Figure. Drag a dot to move that part of the body.',
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: FigurePainter.of(m, zones, time, viewYaws[view]!, p, cam: c, pose: playing ? null : pose.solve()),
                      foregroundPainter: playing ? null : _Handles(pose.solve(), c, held, p),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12, top: 12,
              child: Row(children: [
                for (final v in viewYaws.keys) ...[
                  ChoiceChip(label: Text(v), selected: view == v, onSelected: (_) => setState(() => view = v)),
                  const SizedBox(width: 6),
                ]
              ]),
            ),
            Positioned(
                right: 12, bottom: 12,
                child: FloatingActionButton(
                    heroTag: null, tooltip: playing ? 'Stop' : 'Play', backgroundColor: p.main, foregroundColor: p.onMain, elevation: 0,
                    onPressed: m.poses.length < 2 && !playing ? () => _say('Add a second pose, then play it.') : () => play(!playing),
                    child: Icon(playing ? Icons.stop : Icons.play_arrow))),
            if (!playing)
              Positioned(
                  left: 16, bottom: 18,
                  child: Text(held == null ? 'Drag a dot to move that part' : _label(held!), style: ar(14, 600, color: p.ink))),
          ]);
        }),
      ),
      if (!playing) _tools(context, p),
    ]);
  }

  void _drop() {
    if (held == null) return;
    if (undo.isNotEmpty && undo.last == jsonEncode(m.toJson())) undo.removeLast();
    setState(() {
      held = null;
      _held = null;
    });
  }

  String _label(String k) {
    const n = {'chest': 'Upper body', 'pelvis': 'Hips', 'hand': 'hand', 'ankle': 'foot', 'elbow': 'elbow', 'knee': 'knee', 'toe': 'toes'};
    if (n.containsKey(k)) return n[k]!;
    final part = n[k.substring(0, k.length - 1)]!;
    return both ? 'Both ${part == 'foot' ? 'feet' : part == 'toes' ? 'toes' : '${part}s'}' : '${k.endsWith('L') ? 'Left' : 'Right'} $part';
  }

  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Widget _tools(BuildContext context, Palette p) => Container(
        color: p.surface,
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 84,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (var i = 0; i < m.poses.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true, selected: i == at, label: 'Pose ${i + 1}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => at = i),
                      child: Container(
                        width: 72,
                        decoration: BoxDecoration(
                            color: i == at ? p.mainWash : p.raised, borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: i == at ? p.main : p.line, width: i == at ? 2.5 : 1)),
                        child: Stack(children: [
                          Positioned.fill(
                              child: CustomPaint(
                                  painter: FigurePainter.of(m, const {}, ValueNotifier(0), viewYaws[view]!, p,
                                      pose: m.poses[i].solve(), cam: () {
                                        final c = cam, k = math.min(72 / size.width, 84 / size.height).clamp(.01, 1.0);
                                        return Cam(c.center, c.yaw, c.scale * k, const Size(72, 84));
                                      }()))),
                          Positioned(left: 7, top: 4, child: Text('${i + 1}', style: ar(13, 750, tab: true, color: p.ink))),
                        ]),
                      ),
                    ),
                  ),
                ),
              if (m.poses.length < 10)
                SizedBox(
                  width: 72,
                  child: OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => edit(() {
                            m.poses.insert(at + 1, pose.copy()..jump = 0);
                            at++;
                          }),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add), Text('Pose')])),
                ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              _btn(Icons.delete_outline, 'Remove pose', m.poses.length < 2
                  ? null
                  : () => edit(() {
                        m.poses.removeAt(at);
                        at = math.max(0, at - 1);
                      })),
              _btn(Icons.arrow_back, 'Earlier', at == 0
                  ? null
                  : () => edit(() {
                        m.poses.insert(at - 1, m.poses.removeAt(at));
                        at--;
                      })),
              _btn(Icons.arrow_forward, 'Later', at >= m.poses.length - 1
                  ? null
                  : () => edit(() {
                        m.poses.insert(at + 1, m.poses.removeAt(at));
                        at++;
                      })),
              _btn(Icons.timer_outlined, '${num1(pose.seconds)} s', () => _timing(context)),
              _btn(Icons.fitness_center, 'Gear', () => _gearSheet(context)),
              _btn(Icons.restart_alt, 'Start over', () async {
                if (await confirm(context, 'Start over?', 'All poses are cleared. You can still undo it.', 'Start over', danger: true)) {
                  edit(() {
                    m = startPositions['Standing']!();
                    at = 0;
                  });
                  if (mounted) setState(() => choosing = true);
                }
              }),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, children: [
              FilterChip(label: const Text('Both sides'), selected: both, onSelected: (v) => setState(() => both = v)),
              FilterChip(label: const Text('Keep hands in place'), selected: pinHands, onSelected: (v) => setState(() => pinHands = v)),
              FilterChip(
                  label: const Text('There and back'), selected: m.back,
                  onSelected: (v) => edit(() => m = FreeMotion(m.poses, back: v, props: m.props))),
            ]),
          ),
        ]),
      );

  Widget _btn(IconData i, String t, VoidCallback? f) => TextButton.icon(onPressed: f, icon: Icon(i, size: 20), label: Text(t));

  void _timing(BuildContext context) {
    mark();
    showModalBottomSheet(
        context: context,
        builder: (c) => StatefulBuilder(builder: (c, set) {
              void up(VoidCallback f) {
                f();
                set(() {});
                setState(() {});
              }

              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('From pose ${at + 1} to the next', style: c.t.headlineSmall),
                    const SizedBox(height: 12),
                    Text('Takes ${num1(pose.seconds)} seconds', style: c.t.titleSmall),
                    Slider(value: pose.seconds.clamp(.1, 4), min: .1, max: 4, divisions: 39, label: '${num1(pose.seconds)} s', onChanged: (v) => up(() => pose.seconds = (v * 10).round() / 10)),
                    Text(pose.jump == 0 ? 'No jump' : 'Jumps ${(pose.jump * 100).round()} cm', style: c.t.titleSmall),
                    Slider(
                        value: pose.jump, max: .5, divisions: 25, label: '${(pose.jump * 100).round()} cm',
                        onChanged: (v) => up(() {
                              pose.jump = (v * 50).round() / 50;
                              // Time in the air follows from the height.
                              if (pose.jump > 0) pose.seconds = math.max(.2, (math.sqrt(8 * pose.jump / 9.81) * 10).round() / 10);
                            })),
                    Text('Both feet leave the floor on the way to the next pose. The time is set to match gravity.', style: c.t.bodySmall),
                  ]),
                ),
              );
            }));
  }

  void _gearSheet(BuildContext context) {
    mark();
    showModalBottomSheet(
        context: context, isScrollControlled: true,
        builder: (c) => StatefulBuilder(builder: (c, set) {
              void up(VoidCallback f) {
                f();
                m = FreeMotion(m.poses, back: m.back, props: m.props);
                set(() {});
                setState(() {});
              }

              Prop? get(String k) => m.props.where((x) => x.kind == k).firstOrNull;
              Widget slide(String label, String k, int i, double lo, double hi, {void Function(List<double>, double)? write}) {
                final v = get(k)!.v[i];
                return Row(children: [
                  SizedBox(width: 96, child: Text(label, style: c.t.bodyMedium)),
                  Expanded(
                      child: Slider(
                          value: v.clamp(lo, hi), min: lo, max: hi,
                          onChanged: (x) => up(() {
                                final n = [...get(k)!.v];
                                write == null ? n[i] = x : write(n, x);
                                m = FreeMotion(m.poses, back: m.back, props: [for (final q in m.props) q.kind == k ? Prop(k, n) : q]);
                              }))),
                ]);
              }

              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Gear in the picture', style: c.t.headlineSmall),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, children: [
                      for (final g in _gear.entries)
                        FilterChip(
                            label: Text(g.value), selected: get(g.key) != null,
                            onSelected: (v) => up(() => m = FreeMotion(m.poses, back: m.back, props: [
                                  for (final q in m.props) if (q.kind != g.key) q,
                                  if (v) Prop(g.key, _gearStart[g.key] ?? const []),
                                ]))),
                    ]),
                    if (get('bench') != null) ...[
                      slide('Bench place', 'bench', 0, -1.4, 1.4, write: (n, x) {
                        final w = n[1] - n[0];
                        n[0] = x;
                        n[1] = x + w;
                      }),
                      slide('Bench length', 'bench', 1, get('bench')!.v[0] + .2, get('bench')!.v[0] + 1.6),
                      slide('Bench height', 'bench', 2, .1, 1),
                    ],
                    if (get('bar') != null) ...[slide('Bar height', 'bar', 1, .5, 2.4), slide('Bar place', 'bar', 0, -.8, .8)],
                    if (get('cable') != null) ...[slide('Cable height', 'cable', 1, .05, 2.2), slide('Cable place', 'cable', 0, -1.5, 1.5)],
                  ]),
                ),
              );
            }));
  }
}

class _Handles extends CustomPainter {
  final Skeleton s;
  final Cam cam;
  final String? held;
  final Palette p;
  _Handles(this.s, this.cam, this.held, this.p);
  @override
  void paint(Canvas c, Size z) {
    for (final k in _AnimatorState._names) {
      final (o, _) = cam(k == 'chest' ? s['neck'] : s[k]);
      final small = k.startsWith('elbow') || k.startsWith('knee') || k.startsWith('toe');
      final r = (small ? 6.0 : 9.0) + (k == held ? 5 : 0);
      c.drawCircle(o, r + 2, Paint()..color = p.surface);
      c.drawCircle(o, r, Paint()..color = k == held ? p.warm : small ? p.glow : p.main);
    }
  }

  @override
  bool shouldRepaint(_Handles o) => true;
}
