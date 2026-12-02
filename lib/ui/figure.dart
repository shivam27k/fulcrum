import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../data/catalog.dart';
import '../rig/rig.dart';
import 'body_paint.dart';
import 'theme.dart';

const viewYaws = {'Front': math.pi / 2, 'Side': 0.0, '45°': math.pi / 4};

/// Animated exercise figure. Set [interactive] to allow dragging it around.
class FigureView extends StatefulWidget {
  final Exercise ex;
  final double yaw;
  final bool interactive, playing;
  const FigureView(this.ex, {super.key, this.yaw = math.pi / 4, this.interactive = false, this.playing = true});
  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView> with SingleTickerProviderStateMixin {
  late final Ticker _tick;
  final _time = ValueNotifier<double>(0);
  double _base = 0, _last = 0, _drag = 0;

  @override
  void initState() {
    super.initState();
    _tick = createTicker((d) {
      _last = d.inMicroseconds / 1e6;
      _time.value = _base + _last;
    });
    if (widget.playing) _tick.start();
  }

  @override
  void didUpdateWidget(FigureView o) {
    super.didUpdateWidget(o);
    if (o.yaw != widget.yaw) _drag = 0;
    if (o.ex.id != widget.ex.id || (o.ex.animated && o.ex.motion != widget.ex.motion)) {
      _base = -_last;
      _time.value = 0;
    }
    if (widget.playing && !_tick.isActive) {
      _tick.start();
    } else if (!widget.playing && _tick.isActive) {
      _base += _last;
      _tick.stop();
    }
  }

  @override
  void dispose() {
    _tick.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.c;
    Widget w = TweenAnimationBuilder<double>(
      tween: Tween(end: widget.yaw + _drag),
      duration: Duration(milliseconds: _drag == 0 ? 350 : 0),
      curve: Curves.easeOutCubic,
      builder: (_, yaw, _) => RepaintBoundary(
          child: CustomPaint(painter: FigurePainter(widget.ex, _time, yaw, p), size: Size.infinite)),
    );
    if (widget.interactive) {
      w = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => setState(() => _drag += d.delta.dx * .012),
          child: w);
    }
    return Semantics(label: '${widget.ex.name} demonstration', image: true, child: w);
  }
}

/// The dusk backdrop behind a figure.
class FigureStage extends StatelessWidget {
  final Widget child;
  const FigureStage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [context.c.skyTop, context.c.skyLow])),
      child: child);
}

class FigureBounds {
  final V3 center;
  final double radius, halfH;
  FigureBounds(this.center, this.radius, this.halfH);
}

final _cache = Expando<FigureBounds>();
FigureBounds boundsOf(Motion m) => _cache[m] ??= () {
      var lo = const V3(9, 0, 9), hi = const V3(-9, 0, -9);
      for (var i = 0; i < 24; i++) {
        final go = m.travel * i / 24;
        for (final v in m.at(m.duration * i / 24).j.values) {
          lo = V3(math.min(lo.x, v.x - go), 0, math.min(lo.z, v.z));
          hi = V3(math.max(hi.x, v.x - go), math.max(hi.y, v.y), math.max(hi.z, v.z));
        }
      }
      for (final pr in m.props.where((x) => x.kind == 'cable' || x.kind == 'bar')) {
        hi = V3(math.max(hi.x, pr.v[0]), math.max(hi.y, pr.v[1]), hi.z);
      }
      hi = V3(hi.x, hi.y + .12, hi.z);
      final r = math.max(hi.x - lo.x, hi.z - lo.z) / 2 + .2;
      return FigureBounds((lo + hi) * .5, math.max(r, .5), math.max(hi.y / 2, .4));
    }();

/// The fixed camera: where a point lands on screen and how near it is.
class Cam {
  final V3 center;
  final double yaw, scale;
  final Size size;
  Cam(this.center, this.yaw, this.scale, this.size);
  factory Cam.fit(Motion m, double yaw, Size size, {double go = 0}) {
    final b = boundsOf(m);
    return Cam(b.center + V3(go, 0, 0), yaw, math.min(size.width * .46 / b.radius, size.height * .43 / (b.halfH + .12)), size);
  }
  static const pitch = .16;
  (Offset, double) call(V3 v) {
    final cy = math.cos(yaw), sy = math.sin(yaw), cp = math.cos(pitch), sp = math.sin(pitch);
    final q = v - center;
    final x = q.x * cy - q.z * sy, d = q.x * sy + q.z * cy;
    return (Offset(size.width / 2 + x * scale, size.height / 2 - (q.y * cp - d * sp) * scale), d * cp + q.y * sp);
  }

  /// A drag on screen as a move in the plane facing the camera.
  V3 drag(Offset d) => V3(math.cos(yaw) * d.dx, -d.dy / math.cos(pitch), -math.sin(yaw) * d.dx) * (1 / scale);
}

class FigurePainter extends CustomPainter {
  final Motion m;
  final Set<String> zones;
  final ValueNotifier<double> time;
  final double yaw;
  final Palette p;
  final Cam? cam; // the editor keeps the camera still while poses change
  final Skeleton? pose;
  FigurePainter(Exercise ex, ValueNotifier<double> time, double yaw, Palette p) : this.of(ex.motion, ex.zones, time, yaw, p);
  FigurePainter.of(this.m, this.zones, this.time, this.yaw, this.p, {this.cam, this.pose}) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final s = pose ?? m.at(time.value);
    final go = m.travel == 0 ? 0.0 : m.travel * (time.value % m.duration) / m.duration;
    final proj = cam ?? Cam.fit(m, yaw, size, go: go);
    final scale = proj.scale, b = proj;
    if (!(scale > .5)) return; // nothing to see before layout

    // Floor, with lines fixed to the ground so walking really moves.
    final floor = Paint()
      ..color = p.line
      ..strokeWidth = 1;
    final step = m.travel == 0 ? .3 : m.travel / 4;
    final ox = m.travel == 0 ? b.center.x : (b.center.x / step).floorToDouble() * step;
    for (var i = -3; size.width > 120 && i <= 3; i++) {
      final g = i * .3;
      canvas.drawLine(proj(V3(ox + i * step, 0, -.9)).$1, proj(V3(ox + i * step, 0, .9)).$1, floor);
      canvas.drawLine(proj(V3(ox - step * 3, 0, g)).$1, proj(V3(ox + step * 3, 0, g)).$1, floor);
    }
    // Soft contact shadow, smaller and fainter the higher a part is.
    final dark = p.ink.computeLuminance() > .5;
    void shade(V3 a, V3 c, double w) {
      final h = ((a.y + c.y) / 2).clamp(0.0, 2.0);
      final pa = proj(V3(a.x, 0, a.z)).$1, pc = proj(V3(c.x, 0, c.z)).$1, d = pc - pa;
      final col = (dark ? const Color(0xFF02090B) : p.ink).withValues(alpha: (dark ? .5 : .22) / (1 + h * 1.3));
      // A soft ellipse: the look of a blur without the cost of one.
      final ry = (w * .75 + h * .03) * scale, rx = d.distance / 2 + ry;
      canvas.save();
      canvas.translate((pa.dx + pc.dx) / 2, (pa.dy + pc.dy) / 2);
      if (d.distance > 1) canvas.rotate(d.direction);
      canvas.scale(rx / ry, 1);
      canvas.drawCircle(Offset.zero, ry, Paint()..shader = ui.Gradient.radial(Offset.zero, ry, [col, col.withValues(alpha: col.a * .6), col.withValues(alpha: 0)], const [0, .45, 1]));
      canvas.restore();
    }

    shade(s['pelvis'], s['neck'], .2);
    for (final q in ['L', 'R']) {
      shade(s['hip$q'], s['knee$q'], .13);
      shade(s['knee$q'], s['ankle$q'], .1);
      shade(s['ankle$q'], s['toe$q'], .08);
      shade(s['elbow$q'], s['hand$q'], .07);
    }

    final items = <DrawItem>[];
    void seg(V3 a, V3 c, double w, Color col, {double bias = 0}) {
      final (pa, da) = proj(a);
      final (pc, dc) = proj(c);
      final d = (da + dc) / 2;
      // Far limbs fade toward the background so overlapping sides stay readable.
      final f = (.5 + d / .7).clamp(0.0, 1.0);
      final color = Color.lerp(Color.lerp(col, p.surface, .3), col, f)!;
      items.add(DrawItem(d + bias, (cv) {
        final paint = Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (w + .022) * scale
          ..color = p.surface;
        cv.drawLine(pa, pc, paint);
        cv.drawLine(pa, pc, paint
          ..strokeWidth = w * scale
          ..color = color);
      }));
    }

    void dot(V3 a, double r, Color col, {double bias = 0}) {
      final (o, d) = proj(a);
      items.add(DrawItem(d + bias, (cv) => cv.drawCircle(o, r * scale, Paint()..color = col)));
    }

    void box(double x1, double x2, double y1, double y2, double hw) {
      final col = Color.lerp(p.soft, p.surface, .45)!;
      final top = [V3(x1, y2, -hw), V3(x2, y2, -hw), V3(x2, y2, hw), V3(x1, y2, hw)];
      List<V3> low(List<V3> l) => [for (final v in l) V3(v.x, y1, v.z)];
      void face(List<V3> vs, Color c, double bias) {
        final ps = vs.map(proj.call).toList();
        final d = ps.fold<double>(0, (a, e) => a + e.$2) / ps.length;
        items.add(DrawItem(d - .25 + bias, (cv) {
          cv.drawPath(Path()..addPolygon([for (final e in ps) e.$1], true), Paint()..color = c);
        }));
      }

      final lowV = low(top);
      for (var i = 0; i < 4; i++) {
        final k = (i + 1) % 4;
        face([top[i], top[k], lowV[k], lowV[i]], Color.lerp(col, p.ink, i.isEven ? .12 : .2)!, -.1);
      }
      face(top, col, -.05);
    }

    const held = {'barbell', 'dumbbells', 'dumbbellsN', 'dumbbell', 'chestWeight', 'handbar', 'bar', 'dipBars', 'cable', 'barbellBack'};
    BodyPaint(s, proj.call, scale, p, zones, items,
            grip: m.props.any((x) => held.contains(x.kind)), breath: math.sin(time.value * 1.9))
        .paint();

    final steel = Color.lerp(p.soft, p.ink, .2)!;
    void bar(V3 mid, {double half = .72, bool plates = true, V3 axis = const V3(0, 0, 1)}) {
      seg(mid - axis * half, mid + axis * half, .03, steel);
      if (plates) {
        for (final q in [-1.0, 1.0]) {
          final c = mid + axis * (q * (half - .1));
          // plate: a disc seen as an ellipse via projected ring
          final ring = [
            for (var i = 0; i < 24; i++)
              proj(c + V3(math.cos(i * math.pi / 12), math.sin(i * math.pi / 12), 0) * .17)
          ];
          final d = proj(c).$2;
          final path = Path()..addPolygon([for (final r in ring) r.$1], true);
          items.add(DrawItem(d, (cv) {
            cv.drawPath(path, Paint()..color = p.glow.withValues(alpha: .4));
            cv.drawPath(
                path,
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = .035 * scale
                  ..color = p.glow);
          }));
        }
      }
    }

    final hands = (s['handL'] + s['handR']) * .5;
    void db(V3 h, V3 axis) {
      seg(h - axis * .09, h + axis * .09, .035, steel, bias: .04);
      for (final q in [-1.0, 1.0]) {
        seg(h + axis * (q * .1), h + axis * (q * .14), .1, p.glow, bias: .05);
      }
    }

    for (final pr in m.props) {
      switch (pr.kind) {
        case 'bench':
          box(pr.v[0], pr.v[1], 0, pr.v[2], pr.v[3]);
        case 'back':
          final t = pr.v[0] * math.pi / 180;
          final u = V3(math.sin(t), math.cos(t), 0), n = V3(-math.cos(t), math.sin(t), 0);
          final o = s['pelvis'] + n * .12;
          final ps = [o + const V3(0, 0, -.17), o + const V3(0, 0, .17), o + u * .72 + const V3(0, 0, .17), o + u * .72 + const V3(0, 0, -.17)]
              .map(proj.call)
              .toList();
          items.add(DrawItem(-5, (cv) => cv.drawPath(Path()..addPolygon([for (final e in ps) e.$1], true), Paint()..color = Color.lerp(p.soft, p.surface, .45)!)));
        case 'barbell':
          bar(hands);
        case 'barbellBack':
          bar(s['neck'] + (s['neck'] - s['head']).unit * .02 + (s['face'] - s['head']).unit * -.085);
        case 'barbellHips':
          bar(s['pelvis'] + const V3(.02, .13, 0));
        case 'dumbbells':
          db(s['handL'], const V3(0, 0, 1));
          db(s['handR'], const V3(0, 0, 1));
        case 'dumbbellsN':
          db(s['handL'], const V3(1, 0, 0));
          db(s['handR'], const V3(1, 0, 0));
        case 'dumbbell':
          db(s['handR'], const V3(1, 0, 0));
        case 'chestWeight':
          db(hands + (s['face'] - s['head']).unit * .03, const V3(0, 1, 0));
        case 'handbar':
          bar(hands, half: .38, plates: false);
        case 'bar':
          seg(V3(pr.v[0], pr.v[1], -.6), V3(pr.v[0], pr.v[1], .6), .035, steel);
          for (final q in [-.6, .6]) {
            seg(V3(pr.v[0], 0, q), V3(pr.v[0], pr.v[1], q), .03, p.line, bias: -.4);
          }
        case 'dipBars':
          for (final q in [-.25, .25]) {
            seg(V3(pr.v[0] - .35, pr.v[1], q), V3(pr.v[0] + .3, pr.v[1], q), .035, steel);
            seg(V3(pr.v[0] - .35, 0, q), V3(pr.v[0] - .35, pr.v[1], q), .03, p.line, bias: -.4);
          }
        case 'cable':
          final single = m.props.any((x) => x.kind == 'handbar');
          for (final h in single ? [hands] : [s['handL'], s['handR']]) {
            seg(h, V3(pr.v[0], pr.v[1], 0), .012, steel);
          }
          dot(V3(pr.v[0], pr.v[1], 0), .05, steel);
        case 'platform':
          final o = (s['toeL'] + s['toeR'] + s['ankleL'] + s['ankleR']) * .25;
          final along = ((s['toeL'] - s['ankleL']).unit);
          final nrm = V3(along.y, -along.x, 0) * .05;
          final ps = [o + nrm + along * .25 + const V3(0, 0, -.28), o + nrm + along * .25 + const V3(0, 0, .28), o + nrm - along * .25 + const V3(0, 0, .28), o + nrm - along * .25 + const V3(0, 0, -.28)]
              .map(proj.call)
              .toList();
          items.add(DrawItem(-4, (cv) => cv.drawPath(Path()..addPolygon([for (final e in ps) e.$1], true), Paint()..color = steel)));
      }
    }
    items.sort((a, b) => a.depth.compareTo(b.depth));
    for (final i in items) {
      i.draw(canvas);
    }
  }

  @override
  bool shouldRepaint(FigurePainter o) => o.m != m || o.yaw != yaw || o.p != p || o.pose != pose || o.cam != cam;
}

final _stills = <Object, ui.Image>{};

/// A figure that does not move, drawn once and kept as a picture.
class StillMotion extends StatelessWidget {
  final Motion m;
  final Set<String> zones;
  const StillMotion(this.m, {super.key, this.zones = const {}});
  @override
  Widget build(BuildContext context) {
    final p = context.c, dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (_, box) {
      final size = box.biggest;
      if (size.isEmpty || !size.isFinite) return const SizedBox();
      final key = (m, (zones.toList()..sort()).join(), p, size, dpr);
      var img = _stills.remove(key);
      if (img == null) {
        final rec = ui.PictureRecorder();
        FigurePainter.of(m, zones, ValueNotifier(m.still), .6, p).paint(Canvas(rec)..scale(dpr), size);
        final pic = rec.endRecording();
        img = pic.toImageSync((size.width * dpr).ceil(), (size.height * dpr).ceil());
        pic.dispose();
      }
      _stills[key] = img; // newest last
      while (_stills.length > 90) {
        _stills.remove(_stills.keys.first); // freed once nothing shows it
      }
      return RawImage(image: img, width: size.width, height: size.height, fit: BoxFit.fill);
    });
  }
}

/// The mark: an F whose cut ends share the slope of the fulcrum beside it.
/// Same drawing as tool/gen_logo.py. [tilt] rocks the F on its foot; -9 is at rest.
class LogoPainter extends CustomPainter {
  final Color fg, accent;
  final double tilt;
  LogoPainter(this.fg, this.accent, {this.tilt = -9});
  static const _r = Radius.circular(13), _in = Radius.circular(5);
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(math.min(s.width / 40, s.height / 46));
    c.translate(-36, -31);
    c.drawPath(
        Path()
          ..moveTo(66, 59)
          ..lineTo(76, 77)
          ..lineTo(56, 77)
          ..close(),
        Paint()..color = accent);
    c.translate(40.5, 77);
    c.rotate((tilt + 9) * math.pi / 180 * .4);
    c.translate(-40.5, -77);
    c.drawPath(
        Path()
          ..moveTo(36, 77)
          ..lineTo(36, 44)
          ..arcToPoint(const Offset(49, 31), radius: _r)
          ..lineTo(75, 31)
          ..lineTo(70, 40)
          ..lineTo(50, 40)
          ..arcToPoint(const Offset(45, 45), radius: _in, clockwise: false)
          ..lineTo(45, 49.5)
          ..lineTo(66, 49.5)
          ..lineTo(61, 58.5)
          ..lineTo(45, 58.5)
          ..lineTo(45, 77)
          ..close(),
        Paint()..color = fg);
    c.restore();
  }

  @override
  bool shouldRepaint(LogoPainter o) => o.fg != fg || o.tilt != tilt;
}
