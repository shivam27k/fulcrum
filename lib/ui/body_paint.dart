import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../rig/rig.dart';
import 'theme.dart';

typedef Proj = (Offset, double) Function(V3);

class DrawItem {
  final double depth;
  final void Function(Canvas) draw;
  DrawItem(this.depth, this.draw);
}

V3 cross(V3 a, V3 b) => V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
V3 mix(V3 a, V3 b, double u) => a + (b - a) * u;

double _area(List<Offset> p) {
  var a = 0.0;
  for (var i = 0; i < p.length; i++) {
    final q = p[(i + 1) % p.length];
    a += p[i].dx * q.dy - q.dx * p[i].dy;
  }
  return a;
}

/// Same winding as Path.addOval, so overlapping pieces add up instead of cutting holes.
void _add(Path path, List<Offset> p) => path.addPolygon(_area(p) < 0 ? p.reversed.toList() : p, true);

List<Offset> _hull(List<Offset> pts) {
  final p = [...pts]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
  double c(Offset o, Offset a, Offset b) => (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
  List<Offset> half(Iterable<Offset> l) {
    final h = <Offset>[];
    for (final q in l) {
      while (h.length > 1 && c(h[h.length - 2], h.last, q) <= 0) {
        h.removeLast();
      }
      h.add(q);
    }
    return h..removeLast();
  }

  return [...half(p), ...half(p.reversed)];
}

/// A person, built from rounded tapered forms and lit from the upper left.
class BodyPaint {
  final Skeleton s;
  final Proj proj;
  final double scale, breath;
  final Palette p;
  final Set<String> hot;
  final bool grip;
  final List<DrawItem> items;
  BodyPaint(this.s, this.proj, this.scale, this.p, this.hot, this.items, {this.grip = false, this.breath = 0});

  Color _far(Color c, double d) => Color.lerp(c, p.surface, (.16 - d * .4).clamp(0.0, .26))!;
  Color _light(Color c) => Color.lerp(c, Colors.white, .16)!;

  /// Path through circles of changing radius.
  Path _path(List<(Offset, double)> c, double grow, {double k = 1, Offset shift = Offset.zero}) {
    final path = Path();
    for (var i = 0; i < c.length; i++) {
      final r = math.max(.3, c[i].$2 * k + grow), o = c[i].$1 + shift * c[i].$2;
      path.addOval(Rect.fromCircle(center: o, radius: r));
      if (i == 0) continue;
      final o0 = c[i - 1].$1 + shift * c[i - 1].$2, r0 = math.max(.3, c[i - 1].$2 * k + grow);
      final d = o - o0;
      if (d.distance <= (r - r0).abs() + .01) continue;
      final a = math.atan2(d.dy, d.dx), b = math.acos(((r0 - r) / d.distance).clamp(-1.0, 1.0));
      Offset at(Offset q, double rr, double g) => q + Offset(math.cos(g), math.sin(g)) * rr;
      _add(path, [at(o0, r0, a + b), at(o, r, a + b), at(o, r, a - b), at(o0, r0, a - b)]);
    }
    return path;
  }

  List<(Offset, double)> _flat(List<(V3, double)> c) => [for (final e in c) (proj(e.$1).$1, e.$2 * scale)];
  double _depth(List<(V3, double)> c) => c.fold(0.0, (a, e) => a + proj(e.$1).$2) / c.length;

  /// Draws one form with outline, shade and highlight, then optional layers on top.
  void form(List<(V3, double)> c, Color col, {double bias = 0, bool edge = true, List<(List<(V3, double)>, Color)> over = const []}) {
    final f = _flat(c), d = _depth(c);
    final ov = [for (final o in over) (_flat(o.$1), o.$2)];
    items.add(DrawItem(d + bias, (cv) {
      if (edge) cv.drawPath(_path(f, .008 * scale), Paint()..color = p.surface);
      // One gradient across the limb gives it roundness. Clips would look the
      // same but cost a mask each, which is too slow on mid-range phones.
      final a = f.first.$1, z = f.last.$1, r = f.fold(0.0, (m, e) => math.max(m, e.$2));
      final axis = z - a, mid = (a + z) / 2;
      var n = axis.distance <= math.max(.01, r * .4) ? const Offset(-.7, -.7) : Offset(-axis.dy, axis.dx) / axis.distance;
      if (n.dx * .7 + n.dy * .7 > 0) n = -n;
      Paint lit(Color x) => Paint()
        ..shader = ui.Gradient.linear(mid + n * r, mid - n * r, [x, _light(x), x, x, Color.lerp(x, p.hair, .2)!], const [0, .3, .46, .64, 1]);
      cv.drawPath(_path(f, 0), lit(_far(col, d)));
      for (final (q, x) in ov) {
        cv.drawPath(_path(q, 0), lit(_far(x, d)));
      }
    }));
  }

  /// Covers the seam where two forms of one limb meet.
  void joint(V3 a, double r, Color col, double depth) {
    final o = proj(a).$1;
    items.add(DrawItem(depth, (cv) {
      final c = _far(col, depth);
      cv.drawCircle(o, r * scale, Paint()..color = c);
    }));
  }

  double _mid(V3 a, V3 b) => (proj(a).$2 + proj(b).$2) / 2;

  /// Points along a bone with radii at given fractions.
  List<(V3, double)> along(V3 a, V3 b, List<(double, double)> r, {double from = 0, double to = 1}) {
    double at(double u) {
      for (var i = 1; i < r.length; i++) {
        if (u <= r[i].$1) return r[i - 1].$2 + (r[i].$2 - r[i - 1].$2) * ((u - r[i - 1].$1) / (r[i].$1 - r[i - 1].$1));
      }
      return r.last.$2;
    }

    final us = {from, for (final e in r) if (e.$1 > from && e.$1 < to) e.$1, to};
    return [for (final u in us) (mix(a, b, u), at(u))];
  }

  static const _thigh = [(0.0, .084), (.3, .083), (.7, .062), (1.0, .05)];
  static const _shin = [(0.0, .049), (.28, .057), (.65, .042), (1.0, .031)];
  static const _upper = [(0.0, .05), (.4, .048), (1.0, .036)];
  static const _fore = [(0.0, .037), (.28, .041), (1.0, .025)];

  void paint() {
    final up = (s['neck'] - s['pelvis']).unit;
    final lat = (s['shR'] - s['shL']).unit, hipLat = (s['hipR'] - s['hipL']).unit;
    final fwd = cross(up, lat).unit;
    for (final sd in ['L', 'R']) {
      final hip = s['hip$sd'], knee = s['knee$sd'], ank = s['ankle$sd'], toe = s['toe$sd'];
      form(along(hip, knee, _thigh), p.skin, over: [
        (along(hip, knee, _thigh, to: .58), p.shorts),
        if (hot.contains('thigh')) ([for (final e in along(hip, knee, _thigh, from: .2, to: .86)) (e.$1, e.$2 * .72)], p.warm),
      ]);
      form(along(knee, ank, _shin), p.skin, over: [
        if (hot.contains('shin')) ([for (final e in along(knee, ank, _shin, from: .1, to: .62)) (e.$1, e.$2 * .76)], p.warm),
      ], bias: -.002);
      joint(knee, .04, p.skin, math.max(_mid(hip, knee), _mid(knee, ank)) + .03);
      final along2 = (toe - ank).unit;
      var down = (ank - knee).unit;
      down = (down - along2 * down.dot(along2)).unit;
      form([(ank - along2 * .025 + down * .012, .042), (mix(ank, toe, .5) + down * .012, .036), (toe + down * .004, .028)], p.shoe, over: [
        ([(ank - along2 * .05 + down * .05, .016), (toe + along2 * .03 + down * .034, .012)], p.warm),
      ]);

      final sh = s['sh$sd'], el = s['elbow$sd'], hd = s['hand$sd'];
      final top = sh - lat * (sd == 'R' ? .016 : -.016) - up * .008;
      form([(top, .055), ...along(sh, el, _upper)], p.skin, over: [
        ([(top, .057), ...along(sh, el, _upper, to: .42)], p.shirt),
        if (hot.contains('shoulder')) ([(sh + up * .005, .05), (mix(sh, el, .28), .03)], p.warm),
        if (hot.contains('upper')) ([for (final e in along(sh, el, _upper, from: .3, to: .9)) (e.$1, e.$2 * .74)], p.warm),
      ], bias: .02);
      form(along(el, hd, _fore), p.skin, over: [
        if (hot.contains('fore')) ([for (final e in along(el, hd, _fore, from: .08, to: .7)) (e.$1, e.$2 * .74)], p.warm),
      ], bias: .022);
      joint(el, .03, p.skin, math.max(_mid(sh, el), _mid(el, hd)) + .05);
      _hand(sd, el, hd, fwd);
    }

    // Trunk: oval cross-sections from hips to collar, following the spine.
    final pel = s['pelvis'], neck = s['neck'], mid = s.j['chest'] ?? mix(pel, neck, .55);
    V3 spine(double u) {
      final c = mid * 2 - (pel + neck) * .5;
      return pel * ((1 - u) * (1 - u)) + c * (2 * u * (1 - u)) + neck * (u * u);
    }

    List<Offset> ring(double u, double w, double d) {
      final o = spine(u), l = mix(hipLat, lat, u).unit, f = cross(up, l).unit;
      return [for (var i = 0; i < 16; i++) proj(o + l * (w * math.cos(i * math.pi / 8)) + f * (d * math.sin(i * math.pi / 8))).$1];
    }

    final b = 1 + breath * .035;
    Path tube(List<(double, double, double)> r) {
      final rings = [for (final e in r) ring(e.$1, e.$2, e.$3)];
      final path = Path();
      for (var i = 1; i < rings.length; i++) {
        _add(path, _hull([...rings[i - 1], ...rings[i]]));
      }
      return path;
    }

    final parts = [
      (tube([(.24, .134, .098), (.42, .126, .09 * b), (.6, .145, .101 * b)]), hot.contains('core') ? p.warm : p.shirt),
      (tube([(.57, .142, .1 * b), (.74, .166, .112 * b), (.89, .168, .094), (.985, .1, .066)]), hot.contains('chest') ? p.warm : p.shirt),
      (tube([(-.13, .115, .09), (.0, .158, .112), (.14, .15, .108), (.27, .135, .099)]), p.shorts),
    ];
    final depth = (proj(pel).$2 + proj(spine(.5)).$2 + proj(neck).$2) / 3;
    items.add(DrawItem(depth, (cv) {
      for (final (path, _) in parts) {
        cv.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = .016 * scale
              ..color = p.surface);
      }
      for (final (path, col) in parts) {
        final r = path.getBounds();
        cv.drawPath(
            path,
            Paint()
              ..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [col, _light(col), col, col, Color.lerp(col, p.hair, .2)!], const [0, .28, .5, .68, 1]));
      }
    }));
    if (hot.contains('hip')) {
      // Glutes sit behind, so they show from the side and back only.
      for (final q in ['L', 'R']) {
        final c = mix(s['hip$q'], pel, .25) - fwd * .052 - up * .01;
        form([(c + up * .02, .062), (c - up * .03, .06)], p.warm, bias: proj(c).$2 > proj(pel).$2 - .02 ? .09 : -.05);
      }
    }

    _head();
  }

  void _hand(String sd, V3 el, V3 hd, V3 fwd) {
    final dir = (hd - el).unit;
    if (grip) {
      form([(hd, .036), (hd + dir * .028, .036)], p.skin, bias: .06);
      return;
    }
    // A hand on the floor lies flat; otherwise it carries on from the forearm.
    final flat = hd.y < .07 && dir.y < -.35;
    final side = sd == 'R' ? 1.0 : -1.0;
    final ahead = V3(fwd.x, 0, fwd.z * .3 + 0).len < .2 ? const V3(1, 0, 0) : V3(s['head'].x >= s['pelvis'].x ? 1 : -1, 0, 0);
    final d = flat ? ahead : dir;
    final t = flat ? V3(0, 0, -side) : (cross(d, const V3(0, 0, 1)).len < .2 ? const V3(1, 0, 0) : V3(d.y.abs() > .5 ? .8 : 0, d.y.abs() > .5 ? 0 : .8, 0));
    form([(hd, .026), (hd + d * .05, .03), (hd + d * .105, .02), (hd + d * .14, .013)], p.skin, bias: .03);
    form([(hd + d * .02, .014), (hd + d * .06 + t * .035, .012)], p.skin, bias: .031, edge: false);
  }

  void _head() {
    final neck = s['neck'], h = s['head'];
    final hf = s.j.containsKey('face') ? (s['face'] - h).unit : const V3(1, 0, 0);
    final hu = s.j.containsKey('crown') ? (s['crown'] - h).unit : const V3(0, 1, 0);
    final hl = cross(hf, hu).unit;
    form([(neck + (s['pelvis'] - neck) * .04, .05), (mix(neck, h, .6), .045)], p.skin, bias: .002);

    final (_, hd) = proj(h);
    final look = proj(h + hf * .1).$2 - hd; // >0 when facing the camera
    Path ball(V3 c, double r, [double g = 0]) => Path()..addOval(Rect.fromCircle(center: proj(c).$1, radius: r * scale + g));
    final skull = h + hu * .012, jaw = h + hf * .022 - hu * .068;
    final capA = h + hu * .032 - hf * .016, capB = h - hf * .038 - hu * .01;
    final o = .011 * scale;
    items.add(DrawItem(hd + .03, (cv) {
      final edge = Paint()..color = p.surface;
      for (final (c, r) in [(skull, .094), (jaw, .06), (capA, .1), (capB, .094)]) {
        cv.drawPath(ball(c, r, o), edge);
      }
      final skin = _far(p.skin, hd), dark = Color.lerp(skin, p.hair, .16)!;
      void hair() {
        final w = Paint()..color = p.hair;
        cv.drawPath(ball(capA, .1), w);
        cv.drawPath(ball(capB, .094), w);
        cv.drawPath(ball(capA + hu * .03 - hf * .01, .05), Paint()..color = Color.lerp(p.hair, Colors.white, .12)!);
      }

      void face() {
        final f = ball(skull + hf * .006, .09)..addPath(_path(_flat([(skull + hf * .02, .08), (jaw, .058)]), 0), Offset.zero);
        final r = f.getBounds();
        cv.drawPath(f, Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [skin, skin, dark], const [0, .55, .95]));
        // Fringe: hair on the top of the head, over the face.
        cv.save();
        cv.clipPath(ball(skull, .096)..addPath(ball(capA, .1), Offset.zero));
        cv.drawPath(ball(h + hu * .082 - hf * .024, .092), Paint()..color = p.hair);
        cv.restore();
      }

      if (look > -.055) {
        hair();
        face();
      } else {
        face();
        hair();
      }
      // Ears, nose and eyes, only on the side you can see.
      for (final q in [-1.0, 1.0]) {
        final ear = h + hl * (.092 * q) - hu * .015 - hf * .004;
        if (proj(ear).$2 > hd - .02) cv.drawPath(ball(ear, .02), Paint()..color = dark);
      }
      if (scale > 46) {
        final nose = h + hf * .1 - hu * .022;
        if (look > -.04) cv.drawPath(ball(nose, .014), Paint()..color = look > .06 ? dark : skin);
        for (final q in [-1.0, 1.0]) {
          final eye = h + hf * .082 + hl * (.036 * q) + hu * .002;
          if (proj(eye).$2 > hd + .025) cv.drawPath(ball(eye, .0105), Paint()..color = p.hair);
        }
        final m1 = h + hf * .078 - hu * .068 + hl * .02, m2 = h + hf * .078 - hu * .068 - hl * .02;
        if (look > .03) {
          cv.drawLine(proj(m1).$1, proj(m2).$1, Paint()
            ..color = Color.lerp(dark, p.hair, .5)!
            ..strokeCap = StrokeCap.round
            ..strokeWidth = .008 * scale);
        }
      }
    }));
  }
}
