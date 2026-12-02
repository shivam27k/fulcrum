import 'dart:math' as math;
import 'rig.dart';

V3 _lerp(V3 a, V3 b, double u) => a + (b - a) * u;

/// Shortest rotation from direction a to b, part way.
V3 slerpDir(V3 a, V3 b, double u) {
  final c = a.dot(b).clamp(-1.0, 1.0);
  if (c > .9995) return _lerp(a, b, u).unit;
  if (c < -.9995) {
    // Opposite: go round through a side axis so it never crosses the middle.
    final side = (a.z.abs() < .9 ? const V3(0, 0, 1) : const V3(1, 0, 0));
    final m = (side - a * a.dot(side)).unit;
    return u < .5 ? slerpDir(a, m, u * 2) : slerpDir(m, b, u * 2 - 1);
  }
  final w = math.acos(c), s = math.sin(w);
  return a * (math.sin((1 - u) * w) / s) + b * (math.sin(u * w) / s);
}

/// One pose of a user-made animation. Hands and feet are placed; limbs follow.
class FreePose {
  V3 pelvis, up, fwd;
  Map<String, V3> hand, foot, elbow, knee, toe; // 'L' and 'R'; elbow, knee and toe are directions
  double seconds; // time to the next pose
  double jump; // height in metres on the way to the next pose, 0 for none
  FreePose(this.pelvis, this.up, this.fwd, this.hand, this.foot, this.elbow, this.knee, this.toe, {this.seconds = 1, this.jump = 0});

  V3 get lat => V3(fwd.y * up.z - fwd.z * up.y, fwd.z * up.x - fwd.x * up.z, fwd.x * up.y - fwd.y * up.x) * 1;
  V3 get neck => pelvis + up * kTrunk;
  V3 hip(String s) => pelvis + lat * (s == 'R' ? kHip : -kHip);
  V3 shoulder(String s) => neck + up * -.04 + lat * (s == 'R' ? kShoulder : -kShoulder);

  FreePose copy() => FreePose.from(toJson());

  static List<double> _v(V3 v) => [for (final d in [v.x, v.y, v.z]) (d * 1000).roundToDouble() / 1000];
  static V3 _p(dynamic l) {
    final v = V3((l[0] as num).toDouble(), (l[1] as num).toDouble(), (l[2] as num).toDouble());
    if (!v.ok || v.len > 20) throw const FormatException('Bad pose');
    return v;
  }

  static Map<String, dynamic> _m(Map<String, V3> m) => {for (final e in m.entries) e.key: _v(e.value)};
  static Map<String, V3> _pm(dynamic j) => {'L': _p(j['L']), 'R': _p(j['R'])};

  Map<String, dynamic> toJson() => {
        'p': _v(pelvis), 'u': _v(up), 'f': _v(fwd), 'h': _m(hand), 'a': _m(foot), 'e': _m(elbow), 'k': _m(knee), 't': _m(toe),
        's': seconds, 'j': jump,
      };
  factory FreePose.from(Map<String, dynamic> j) {
    final up = _p(j['u']).unit;
    var f = _p(j['f']);
    f = (f - up * f.dot(up)).unit;
    return FreePose(_p(j['p']), up, f, _pm(j['h']), _pm(j['a']), _pm(j['e']), _pm(j['k']), _pm(j['t']),
        seconds: ((j['s'] ?? 1) as num).toDouble().clamp(.1, 10), jump: ((j['j'] ?? 0) as num).toDouble().clamp(0, .6));
  }

  /// Reads a pose off any solved skeleton, so built-in moves can be copied.
  factory FreePose.of(Skeleton s, {double seconds = 1}) {
    final up = (s['neck'] - s['pelvis']).unit;
    final lat = (s['hipR'] - s['hipL']).unit;
    final f = V3(up.y * lat.z - up.z * lat.y, up.z * lat.x - up.x * lat.z, up.x * lat.y - up.y * lat.x);
    V3 pole(V3 a, V3 mid, V3 b, V3 alt) {
      final d = (b - a).unit, m = mid - a;
      final q = m - d * m.dot(d);
      return q.len < .03 ? alt : q.unit;
    }

    Map<String, V3> lr(V3 Function(String) g) => {'L': g('L'), 'R': g('R')};
    return FreePose(s['pelvis'], up, f.unit, lr((x) => s['hand$x']), lr((x) => s['ankle$x']),
        lr((x) => pole(s['sh$x'], s['elbow$x'], s['hand$x'], f * -1)), lr((x) => pole(s['hip$x'], s['knee$x'], s['ankle$x'], f)),
        lr((x) => (s['toe$x'] - s['ankle$x']).unit),
        seconds: seconds);
  }

  /// Keeps limbs within reach and everything above the floor.
  void clamp() {
    final low = math.min(pelvis.y, neck.y);
    if (low < .09) pelvis = pelvis + V3(0, .09 - low, 0);
    for (final s in ['L', 'R']) {
      V3 lim(V3 root, V3 t, double len, double minY) {
        var q = t.y < minY ? V3(t.x, minY, t.z) : t;
        final d = q - root;
        if (d.len > len) q = root + d.unit * len;
        if ((q - root).len < .08) q = root + const V3(.08, -.02, 0);
        return q;
      }

      foot[s] = lim(hip(s), foot[s]!, kThigh + kShin - .004, .07);
      hand[s] = lim(shoulder(s), hand[s]!, kUpper + kFore - .004, .03);
    }
  }

  Skeleton solve([double lift = 0]) {
    final j = <String, V3>{}, l = V3(0, lift, 0);
    final pel = pelvis + l, nk = neck + l;
    j['pelvis'] = pel;
    j['neck'] = nk;
    addHead(j, up, fwd, 0);
    for (final s in ['L', 'R']) {
      final h = hip(s) + l, sh = shoulder(s) + l, f = foot[s]! + l, hd = hand[s]! + l;
      j['hip$s'] = h;
      j['knee$s'] = Skeleton.bend(h, f, kThigh, kShin, knee[s]!);
      j['ankle$s'] = Skeleton.reach(h, f, kThigh + kShin);
      var t = j['ankle$s']! + toe[s]! * kFoot;
      if (t.y < .005) t = V3(t.x, .005, t.z);
      j['toe$s'] = t;
      j['sh$s'] = sh;
      j['elbow$s'] = Skeleton.bend(sh, hd, kUpper, kFore, elbow[s]!);
      j['hand$s'] = Skeleton.reach(sh, hd, kUpper + kFore);
    }
    return Skeleton(j);
  }

  static FreePose mix(FreePose a, FreePose b, double u) {
    final p = FreePose(_lerp(a.pelvis, b.pelvis, u), slerpDir(a.up, b.up, u), a.fwd, {}, {}, {}, {}, {});
    final f = slerpDir(a.fwd, b.fwd, u);
    p.fwd = (f - p.up * f.dot(p.up)).unit;
    for (final s in ['L', 'R']) {
      // A hand or foot that stays put is planted. One that moves swings on an arc.
      V3 limb(V3 ra, V3 ta, V3 rb, V3 tb, V3 r) {
        if ((ta - tb).len < .04) return _lerp(ta, tb, u);
        final da = ta - ra, db = tb - rb;
        final swing = r + slerpDir(da.unit, db.unit, u) * (da.len + (db.len - da.len) * u);
        // Sliding along the floor stays on the floor.
        return ta.y < .1 && tb.y < .1 ? V3(_lerp(ta, tb, u).x, _lerp(ta, tb, u).y, _lerp(ta, tb, u).z) : swing;
      }

      p.hand[s] = limb(a.shoulder(s), a.hand[s]!, b.shoulder(s), b.hand[s]!, p.shoulder(s));
      p.foot[s] = limb(a.hip(s), a.foot[s]!, b.hip(s), b.foot[s]!, p.hip(s));
      p.elbow[s] = slerpDir(a.elbow[s]!, b.elbow[s]!, u);
      p.knee[s] = slerpDir(a.knee[s]!, b.knee[s]!, u);
      p.toe[s] = slerpDir(a.toe[s]!, b.toe[s]!, u);
    }
    return p;
  }
}

/// A user-made animation.
class FreeMotion extends Motion {
  final List<FreePose> poses;
  final bool back; // play there and back instead of looping round
  FreeMotion(this.poses, {this.back = true, super.props}) : super(const [], const []);

  List<int> get _seq {
    final n = poses.length;
    return !back || n < 3 ? [for (var i = 0; i < n; i++) i] : [for (var i = 0; i < n; i++) i, for (var i = n - 2; i > 0; i--) i];
  }

  /// Going back over a gap takes as long as going forward over it.
  List<(int, int, double, double)> get legs {
    final s = _seq;
    return [
      for (var i = 0; i < s.length; i++)
        () {
          final a = s[i], b = s[(i + 1) % s.length];
          final reverse = back && b < a;
          final src = poses[reverse ? b : a];
          return (a, b, src.seconds, src.jump);
        }()
    ];
  }

  @override
  double get duration => poses.length < 2 ? 1 : legs.fold(0.0, (t, l) => t + l.$3);

  /// Seconds into the loop at which the most telling pose is reached.
  @override
  double get still => poses.length < 2 ? 0 : legs.first.$3;

  @override
  Skeleton at(double t) {
    if (poses.length < 2) return poses.first.solve();
    t = t % duration;
    for (final (a, b, secs, jump) in legs) {
      if (t < secs) {
        final v = t / secs, u = ease(v);
        return FreePose.mix(poses[a], poses[b], u).solve(jump * 4 * v * (1 - v));
      }
      t -= secs;
    }
    return poses.first.solve();
  }

  Map<String, dynamic> toJson() => {
        'poses': [for (final p in poses) p.toJson()], 'back': back,
        'props': [for (final p in props) [p.kind, ...p.v]],
      };
  static FreeMotion from(Map<String, dynamic> j) {
    final poses = [for (final p in j['poses']) FreePose.from(p)];
    if (poses.isEmpty) throw const FormatException('No poses');
    return FreeMotion(poses, back: j['back'] ?? true, props: [
      for (final p in j['props'] ?? const [])
        if (propArgs.containsKey(p[0]) && p.length > propArgs[p[0]]!) Prop(p[0], [for (final x in p.skip(1)) (x as num).toDouble()])
    ]);
  }

  FreeMotion copy() => FreeMotion.from(toJson());

  static FreeMotion copyOf(Motion m) {
    if (m is FreeMotion) return m.copy();
    var t = 0.0;
    final poses = <FreePose>[];
    for (var i = 0; i < m.times.length; i++) {
      poses.add(FreePose.of(m.at(t + 1e-4), seconds: math.max(.1, m.times[i])));
      t += m.times[i];
    }
    return FreeMotion(poses, back: false, props: [...m.props]);
  }
}

/// Every prop and how many numbers it needs.
const propArgs = {
  'bench': 4, 'back': 1, 'barbell': 0, 'barbellBack': 0, 'barbellHips': 0, 'dumbbells': 0, 'dumbbellsN': 0, 'dumbbell': 0,
  'chestWeight': 0, 'handbar': 0, 'bar': 2, 'dipBars': 2, 'cable': 2, 'platform': 0,
};
