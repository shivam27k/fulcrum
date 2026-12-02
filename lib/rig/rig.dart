import 'dart:math' as math;

class V3 {
  final double x, y, z; // x forward, y up, z to the figure's right
  const V3(this.x, this.y, this.z);
  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double s) => V3(x * s, y * s, z * s);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  double get len => math.sqrt(dot(this));
  V3 get unit => len < 1e-9 ? const V3(1, 0, 0) : this * (1 / len);
  bool get ok => x.isFinite && y.isFinite && z.isFinite;
}

double _r(double d) => d * math.pi / 180;

/// Body segment lengths in metres.
const kThigh = .44, kShin = .43, kFoot = .20, kTrunk = .52, kUpper = .30, kFore = .28;
const kHip = .10, kShoulder = .19;

typedef Pose = Map<String, double>;

/// Starts and ends gently, quickest in the middle, like a controlled rep.
double ease(double u) => u * u * u * (u * (u * 6 - 15) + 10);

/// Head follows the trunk but looks ahead when the body leans or lies face down.
void addHead(Map<String, V3> j, V3 up, V3 fwd, double nod) {
  final lean = math.acos(up.y.clamp(-1.0, 1.0));
  final prone = fwd.y < 0 ? lean : 0.0;
  final e = math.min(prone * .32, .5) - nod;
  final hu = up * math.cos(e) - fwd * math.sin(e), hf = fwd * math.cos(e) + up * math.sin(e);
  j['head'] = j['neck']! + up * .055 + hu * .125 + hf * .025;
  j['face'] = j['head']! + hf * .1;
  j['crown'] = j['head']! + hu * .1;
}

/// Pose keys (degrees, metres). Add L or R to override one side.
/// T trunk pitch, RO roll, H K A AB leg, SF SA E arm, hf hu hl elbow hint in
/// trunk frame, px py pz pelvis, hx hy hz hand target, fx fy fz ankle target,
/// fp foot pitch used with ankle targets. C rounds the back, N nods the head.
class Motion {
  final List<Pose> keys;
  final List<double> times; // seconds from each key to the next; last wraps
  final String anchor; // 'feet' | 'root'
  final bool handIK, footIK;
  final List<Prop> props;
  final bool flow; // curve through the keys instead of stopping at each
  final double travel; // metres walked per loop
  final List<(double, double)> air; // take-off and landing times
  final double? stillAt;
  const Motion(this.keys, this.times,
      {this.anchor = 'feet', this.handIK = false, this.footIK = false, this.props = const [], this.flow = false, this.travel = 0, this.air = const [], this.stillAt});

  double get duration => times.fold(0, (a, b) => a + b);

  /// Seconds into the loop for a still picture.
  double get still => stillAt ?? times.first;

  Pose poseAt(double t) {
    t = t % duration;
    var i = 0;
    while (i < times.length - 1 && t >= times[i]) {
      t -= times[i++];
    }
    final v = times[i] <= 0 ? 1.0 : (t / times[i]).clamp(0.0, 1.0);
    final n = keys.length, out = <String, double>{};
    double val(String k, int at) {
      final q = keys[at % n];
      // Moves that travel carry on from where the loop ended.
      final far = travel != 0 && (k.startsWith('px') || k.startsWith('fx') || k.startsWith('hx'));
      return (q[k] ?? _inherit(q, k)) + (far ? travel * (at / n).floor() : 0);
    }

    for (final k in {...keys[i].keys, ...keys[(i + 1) % n].keys}) {
      final a = val(k, i), b = val(k, i + 1);
      if (!flow) {
        out[k] = a + (b - a) * ease(v);
        continue;
      }
      // Smooth curve through every key, so the body never stops between them.
      final h = times[i], hp = times[(i - 1 + n) % n], hn = times[(i + 1) % n];
      final p = val(k, i - 1 + n) - (travelled(k) ? travel : 0), q = val(k, i + 2);
      double slope(double x0, double x1, double x2, double h0, double h1) {
        final d0 = (x1 - x0) / h0, d1 = (x2 - x1) / h1;
        // No overshoot: turning points are flat.
        return d0 * d1 <= 0 ? 0 : (2 * d0 * d1) / (d0 + d1);
      }

      final m0 = slope(p, a, b, hp, h) * h, m1 = slope(a, b, q, h, hn) * h;
      final v2 = v * v, v3 = v2 * v;
      out[k] = a * (2 * v3 - 3 * v2 + 1) + m0 * (v3 - 2 * v2 + v) + b * (-2 * v3 + 3 * v2) + m1 * (v3 - v2);
    }
    return out;
  }

  bool travelled(String k) => travel != 0 && (k.startsWith('px') || k.startsWith('fx') || k.startsWith('hx'));

  /// Height off the floor from jumps, in metres. A real arc under gravity.
  double airAt(double t) {
    t = t % duration;
    for (final (from, to) in air) {
      if (t > from && t < to) return .5 * 9.81 * (t - from) * (to - t);
    }
    return 0;
  }

  static double _inherit(Pose p, String k) {
    if (k.endsWith('L') || k.endsWith('R')) {
      final base = k.substring(0, k.length - 1);
      return p[base] ?? _def(base);
    }
    return _def(k);
  }

  static double _def(String k) => k == 'hf' ? 1 : 0;

  Skeleton at(double t) => Skeleton.solve(poseAt(t), this, airAt(t));
}

class Prop {
  final String kind;
  final List<double> v;
  const Prop(this.kind, [this.v = const []]);
}

class Skeleton {
  final Map<String, V3> j;
  Skeleton(this.j);
  V3 operator [](String k) => j[k]!;

  static Skeleton solve(Pose p, Motion m, [double lift = 0]) {
    double g(String k, [String s = '']) => p['$k$s'] ?? p[k] ?? Motion._def(k);
    final t = _r(g('T')), ro = _r(g('RO'));
    final up = V3(math.sin(t), math.cos(t), 0);
    final f0 = V3(math.cos(t), -math.sin(t), 0);
    const z0 = V3(0, 0, 1);
    final fwd = f0 * math.cos(ro) + z0 * math.sin(ro);
    final lat = z0 * math.cos(ro) - f0 * math.sin(ro);

    V3 legDir(double ang, double ab, double side) {
      return (up * -math.cos(ang) + fwd * math.sin(ang)) * math.cos(ab) + lat * (side * math.sin(ab));
    }

    final j = <String, V3>{};
    var pel = V3(g('px'), g('py'), g('pz'));
    final useFootIK = m.footIK;
    if (m.anchor == 'feet' && !useFootIK) {
      // Put the lower toe on the floor and keep that support point fixed.
      V3? low;
      for (final s in ['L', 'R']) {
        final sd = s == 'R' ? 1.0 : -1.0;
        final h = _r(g('H', s)), k = _r(g('K', s)), ab = _r(g('AB', s));
        final knee = legDir(h, ab, sd) * kThigh + lat * (kHip * sd);
        final ank = knee + legDir(h - k, ab * math.max(0, math.cos(k * 1.2)), sd) * kShin;
        final toe = ank + legDir(h - k + math.pi / 2 - .33 + _r(g('A', s)), ab * .3, sd) * kFoot;
        if (low == null || toe.y < low.y) low = toe;
      }
      pel = V3(-low!.x + .1 + g('px'), -low.y + g('py'), g('pz'));
    }
    pel = pel + V3(0, lift, 0);
    j['pelvis'] = pel;
    final neck = pel + up * kTrunk;
    j['neck'] = neck;
    j['chest'] = pel + up * (kTrunk * .55) + fwd * -g('C');
    addHead(j, up, fwd, _r(g('N')));
    for (final s in ['L', 'R']) {
      final sd = s == 'R' ? 1.0 : -1.0;
      final hip = pel + lat * (kHip * sd);
      j['hip$s'] = hip;
      if (useFootIK) {
        final ank = V3(g('fx', s), g('fy', s), p['fz$s'] ?? (p.containsKey('fz') ? g('fz') * sd : hip.z));
        j['knee$s'] = bend(hip, ank, kThigh, kShin, p.containsKey('kpx$s') ? V3(g('kpx', s), g('kpy', s), 0) : fwd * .7 + const V3(.3, .5, 0));
        j['ankle$s'] = reach(hip, ank, kThigh + kShin);
        final fp = _r(g('fp', s) - 19);
        j['toe$s'] = j['ankle$s']! + V3(math.cos(fp), math.sin(fp), 0) * kFoot;
      } else {
        final h = _r(g('H', s)), k = _r(g('K', s)), ab = _r(g('AB', s));
        j['knee$s'] = hip + legDir(h, ab, sd) * kThigh;
        j['ankle$s'] = j['knee$s']! + legDir(h - k, ab * math.max(0, math.cos(k * 1.2)), sd) * kShin;
        j['toe$s'] = j['ankle$s']! + legDir(h - k + math.pi / 2 - .33 + _r(g('A', s)), ab * .3, sd) * kFoot;
      }
      final sh = neck + up * -.04 + lat * (kShoulder * sd);
      j['sh$s'] = sh;
      final hint = fwd * g('hf', s) + up * g('hu', s) + lat * (g('hl', s) * sd);
      final ik = m.handIK && (p.containsKey('hx') || p.containsKey('hx$s'));
      if (ik) {
        final hand = V3(g('hx', s), g('hy', s), p['hz$s'] ?? g('hz') * sd);
        j['elbow$s'] = bend(sh, hand, kUpper, kFore, hint);
        j['hand$s'] = reach(sh, hand, kUpper + kFore);
      } else {
        final sf = _r(g('SF', s)), sa = _r(g('SA', s)), e = _r(g('E', s));
        final d = ((up * -math.cos(sf) + fwd * math.sin(sf)) * math.cos(sa) + lat * (sd * math.sin(sa))).unit;
        var b = hint - d * hint.dot(d);
        if (b.len < .05) b = up - d * up.dot(d);
        b = b.unit;
        j['elbow$s'] = sh + d * kUpper;
        j['hand$s'] = j['elbow$s']! + (d * math.cos(e) + b * math.sin(e)) * kFore;
      }
    }
    return Skeleton(j);
  }

  static V3 reach(V3 a, V3 t, double l) {
    final d = t - a;
    return d.len <= l ? t : a + d.unit * l;
  }

  static V3 bend(V3 a, V3 t, double l1, double l2, V3 pole) {
    final d = t - a;
    final dist = d.len.clamp(.05, l1 + l2 - 1e-4);
    final u = d.unit;
    final x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist);
    final h = math.sqrt(math.max(0, l1 * l1 - x * x));
    var b = pole - u * pole.dot(u);
    if (b.len < .02) b = const V3(0, 1, 0) - u * u.y;
    return a + u * x + b.unit * h;
  }
}
