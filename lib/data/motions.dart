import 'dart:math' as math;
import '../rig/rig.dart';

// Keyframes follow docs/EXERCISES.md. Where the listed angles cannot all hold at
// once (RDL start, chest dip, inverted row) contact with the floor or bar wins.

List<double> _t(double a, double b, double c, double d) => [a, b < .25 ? .25 : b, c, d < .35 ? .35 : d];

Motion _two(Pose a, Pose b, List<double> t,
        {String anchor = 'feet', bool handIK = false, bool footIK = false, List<Prop> props = const []}) =>
    Motion([a, b, b, a], t, anchor: anchor, handIK: handIK, footIK: footIK, props: props);

const _bb = Prop('barbell');
const _dbs = Prop('dumbbells');
Prop _bench(double x1, double x2, double h, [double w = .16]) => Prop('bench', [x1, x2, h, w]);
Pose _plank(double a, Pose more) => {'T': 90 - a, ...more};

const _floorHands = {'hx': 1.36, 'hy': .03, 'hz': .25, 'hl': 1.0, 'hu': -.9, 'hf': 0.0};
const _climb = {'T': 80.0, 'py': .50, 'fp': -70.0, 'hx': .52, 'hy': .03, 'hz': .22, 'hl': 1.0, 'hf': 0.0};
const _benchHands = {'hx': 1.28, 'hy': .50, 'hz': .25, 'hl': 1.0, 'hu': -.9, 'hf': 0.0};
const _supFeet = {'fx': .5, 'fy': .07, 'fz': .12};
const _benchFeet = {'fx': .42, 'fy': .07, 'fz': .2};
const _rowBase = {
  'T': 82.0, 'px': 0.0, 'py': .90, 'fxL': -.40, 'fyL': .50, 'fpL': -165.0, 'kpxL': 1.0, 'kpyL': -.6, 'fxR': -.12, 'fyR': .07,
  'fzL': -.12, 'fzR': .30, 'hxL': .46, 'hyL': .48, 'hzL': -.14, 'hfL': -1.0, 'hfR': -1.0, 'huR': -.5,
};

final List<Motion> motions = [
  // 1 bodyweight squat
  _two({'SF': 20, 'AB': 6}, {'A': 30, 'K': 115, 'T': 40, 'H': 125, 'SF': 125, 'AB': 14}, _t(2, 1, 1, 0)),
  // 2 goblet squat
  _two({'SF': 25, 'E': 140, 'SA': 5, 'AB': 8, 'hl': -.4},
      {'A': 35, 'K': 125, 'T': 25, 'H': 115, 'SF': 25, 'E': 140, 'SA': 5, 'AB': 18, 'hl': -.4}, _t(3, 1, 1, 0),
      props: const [Prop('chestWeight')]),
  // 3 back squat
  _two({'T': 5, 'H': 5, 'SF': -20, 'SA': 45, 'E': 130, 'hu': 1, 'hf': -.1, 'AB': 6},
      {'A': 30, 'K': 120, 'T': 45, 'H': 135, 'SF': -20, 'SA': 45, 'E': 130, 'hu': 1, 'hf': -.1, 'AB': 14},
      _t(3, 0, 1, 1), props: const [Prop('barbellBack')]),
  // 4 RDL
  _two({'H': 12, 'K': 15, 'A': 3, 'SF': 8}, {'T': 70, 'H': 87, 'K': 20, 'A': 3, 'SF': 70}, _t(3, 1, 1, 1),
      props: const [_dbs]),
  // 5 deadlift
  Motion([
    {'T': 50, 'A': 15, 'K': 75, 'H': 110, 'SF': 50},
    {'T': 35, 'A': 0, 'K': 25, 'H': 60, 'SF': 35},
    {'SF': 4},
    {'SF': 4},
    {'T': 35, 'A': 0, 'K': 25, 'H': 60, 'SF': 35},
  ], [.8, .6, 1, 1, 1.2], props: const [_bb]),
  // 6 hip thrust
  _two({'T': -55, 'px': .38, 'py': .16, 'fx': .88, 'fy': .07, 'fz': .13, 'hx': .40, 'hy': .28, 'hz': .22},
      {'T': -90, 'px': .50, 'py': .44, 'fx': .93, 'fy': .07, 'fz': .13, 'hx': .50, 'hy': .54, 'hz': .22},
      [1, 2, 2, .35],
      anchor: 'root', footIK: true, handIK: true, props: [_bench(-.35, .06, .36, .3), const Prop('barbellHips')]),
  // 7 glute bridge
  _two({'T': -90, 'py': .1, ..._supFeet}, {'T': -119, 'px': .03, 'py': .36, ..._supFeet, 'SF': -29}, [1, 2, 2, .4],
      anchor: 'root', footIK: true),
  // 8 reverse lunge
  _two({'py': .94, 'fx': .02, 'fy': .07, 'fz': .1},
      {'px': -.28, 'py': .53, 'T': 6, 'fxL': .08, 'fxR': -.72, 'fyL': .07, 'fyR': .17, 'fpR': -55, 'fz': .1, 'SF': 6},
      _t(2, 0, 1, 0), anchor: 'root', footIK: true),
  // 9 walking lunge: each foot stays where it lands
  Motion([
    {'px': 0, 'py': .92, 'fxL': .02, 'fxR': .02, 'fy': .07, 'fz': .1, 'SF': 0},
    {'px': .12, 'py': .86, 'T': 4, 'fxL': .42, 'fyL': .24, 'fpL': 5, 'fxR': .02, 'fyR': .07, 'fz': .1, 'SFL': -14, 'SFR': 16},
    {'px': .34, 'py': .53, 'T': 6, 'fxL': .70, 'fyL': .07, 'fxR': -.1, 'fyR': .17, 'fpR': -55, 'fz': .1, 'SFL': -4, 'SFR': 10},
    {'px': .46, 'py': .74, 'T': 8, 'fxL': .70, 'fyL': .07, 'fxR': .10, 'fyR': .24, 'fpR': -40, 'fz': .1, 'SF': 2},
    {'px': .68, 'py': .92, 'fxL': .70, 'fxR': .70, 'fyL': .07, 'fyR': .09, 'fz': .1, 'SF': 0},
    {'px': .80, 'py': .86, 'T': 4, 'fxR': 1.10, 'fyR': .24, 'fpR': 5, 'fxL': .70, 'fyL': .07, 'fz': .1, 'SFR': -14, 'SFL': 16},
    {'px': 1.02, 'py': .53, 'T': 6, 'fxR': 1.38, 'fyR': .07, 'fxL': .58, 'fyL': .17, 'fpL': -55, 'fz': .1, 'SFR': -4, 'SFL': 10},
    {'px': 1.14, 'py': .74, 'T': 8, 'fxR': 1.38, 'fyR': .07, 'fxL': .78, 'fyL': .24, 'fpL': -40, 'fz': .1, 'SF': 2},
  ], [.4, .6, .55, .6, .4, .6, .55, .6], anchor: 'root', footIK: true, flow: true, travel: 1.36, stillAt: 1.0),
  // 10 Bulgarian split squat
  _two({'py': .86, 'T': 6, 'fxL': .22, 'fyL': .07, 'fxR': -.52, 'fyR': .48, 'fpR': -165, 'kpxR': 1, 'kpyR': -1, 'fz': .1, 'SF': 4},
      {'px': -.06, 'py': .53, 'T': 15, 'fxL': .22, 'fyL': .07, 'fxR': -.60, 'fyR': .48, 'fpR': -165, 'kpxR': 1, 'kpyR': -1, 'fz': .1, 'SF': 13},
      _t(3, 0, 1, 0),
      anchor: 'root', footIK: true, props: [_bench(-1.0, -.58, .42), _dbs]),
  // 11 step-up
  _two({'py': .93, 'T': 10, 'fxL': .30, 'fyL': .43, 'fxR': 0, 'fyR': .07, 'fz': .1},
      {'px': .30, 'py': 1.29, 'fxL': .30, 'fyL': .43, 'fxR': .28, 'fyR': .43, 'fz': .1}, [1, .5, 2.5, .4],
      anchor: 'root', footIK: true, props: [_bench(.2, .68, .36, .28)]),
  // 12 leg press
  _two({'T': -50, 'py': .3, 'H': 92, 'K': 10, 'AB': 5, 'SF': -5, 'E': 40},
      {'T': -50, 'py': .3, 'H': 118, 'K': 90, 'AB': 5, 'SF': -5, 'E': 40}, _t(3, 0, 1, 0),
      anchor: 'root', props: const [Prop('back', [-50]), Prop('platform')]),
  // 13 leg extension
  _two({'T': -8, 'py': .55, 'H': 88, 'K': 90, 'SF': -4, 'E': 15}, {'T': -8, 'py': .55, 'H': 88, 'K': 5, 'SF': -4, 'E': 15},
      [1, 1, 3, 1],
      anchor: 'root', props: [_bench(-.18, .38, .47, .24), const Prop('back', [-8])]),
  // 14 lying leg curl
  _two({'T': 90, 'py': .55, 'K': 5, 'A': -40, 'SF': 120, 'E': 60, 'hu': 1, 'hf': 0},
      {'T': 90, 'py': .55, 'K': 115, 'SF': 120, 'E': 60, 'hu': 1, 'hf': 0}, [1, .3, 3, 1],
      anchor: 'root', props: [_bench(-.38, .68, .44, .2)]),
  // 15 calf raise
  _two({'K': 5, 'H': 5}, {'K': 5, 'H': 5, 'A': -35}, [1, 1, 2, 1]),
  // 16 push-up
  _two(_plank(16, _floorHands), _plank(3, _floorHands), _t(2, 0, 1, 0), handIK: true),
  // 17 incline push-up
  _two(_plank(38, _benchHands), _plank(26, _benchHands), _t(2, 0, 1, 0),
      handIK: true, props: [_bench(1.18, 1.6, .47, .4)]),
  // 18 DB bench press
  _two({'T': -90, 'py': .55, ..._benchFeet, 'SF': 90, 'SA': 5}, {'T': -90, 'py': .55, ..._benchFeet, 'SA': 50, 'E': 90},
      _t(3, 0, 1, 0),
      anchor: 'root', footIK: true, props: [_bench(-.8, .12, .46), _dbs]),
  // 19 barbell bench press
  _two({'T': -90, 'py': .55, ..._benchFeet, 'SF': 90, 'SA': 12}, {'T': -90, 'py': .55, ..._benchFeet, 'SA': 60, 'E': 90},
      _t(2, 1, 1, 0),
      anchor: 'root', footIK: true, props: [_bench(-.8, .12, .46), _bb]),
  // 20 floor press
  _two({'T': -90, 'py': .1, ..._supFeet, 'SF': 90, 'SA': 5}, {'T': -90, 'py': .1, ..._supFeet, 'SA': 45, 'E': 90},
      _t(2, 1, 1, 0),
      anchor: 'root', footIK: true, props: const [_dbs]),
  // 21 incline DB press
  _two({'T': -60, 'py': .55, ..._benchFeet, 'SF': 120, 'SA': 5},
      {'T': -60, 'py': .55, ..._benchFeet, 'SF': 15, 'SA': 50, 'E': 100, 'hu': .5}, _t(3, 0, 1, 0),
      anchor: 'root', footIK: true, props: [_bench(-.1, .18, .46), const Prop('back', [-60]), _dbs]),
  // 22 DB fly
  _two({'T': -90, 'py': .55, ..._benchFeet, 'SF': 90, 'E': 15, 'hl': -1},
      {'T': -90, 'py': .55, ..._benchFeet, 'SF': 15, 'SA': 75, 'E': 20}, _t(3, 0, 2, 0),
      anchor: 'root', footIK: true, props: [_bench(-.8, .12, .46), _dbs]),
  // 23 chest dip
  _two({'T': 12, 'py': 1.02, 'H': 5, 'K': 75, 'hx': .1, 'hy': .95, 'hz': .25, 'hf': -1},
      {'T': 22, 'px': -.04, 'py': .74, 'H': 8, 'K': 75, 'hx': .1, 'hy': .95, 'hz': .25, 'hf': -1}, _t(2, 0, 1, 0),
      anchor: 'root', handIK: true, props: const [Prop('dipBars', [.1, .95])]),
  // 24 bench dip
  _two({'T': -2, 'px': .02, 'py': .52, 'fx': .46, 'fy': .07, 'fz': .12, 'hx': -.12, 'hy': .46, 'hz': .22, 'hf': -1},
      {'T': 2, 'px': .02, 'py': .27, 'fx': .46, 'fy': .07, 'fz': .12, 'hx': -.12, 'hy': .46, 'hz': .22, 'hf': -1},
      _t(2, 0, 1, 0),
      anchor: 'root', footIK: true, handIK: true, props: [_bench(-.55, -.08, .44, .35)]),
  // 25 DB shoulder press
  _two({'SF': 25, 'SA': 75, 'E': 95, 'hu': 1, 'hf': 0, 'K': 5, 'H': 5},
      {'SA': 172, 'E': 5, 'hu': 1, 'hf': 0, 'K': 5, 'H': 5}, [1, .3, 2, .35], props: const [_dbs]),
  // 26 overhead press
  _two({'SF': 35, 'SA': 25, 'E': 140, 'hu': 1, 'hf': 0}, {'SF': 178, 'SA': 12, 'hu': 1, 'hf': 0}, [1, .3, 2, .35],
      props: const [_bb]),
  // 27 lateral raise
  _two({'T': 7, 'H': 7, 'SA': 8, 'E': 15}, {'T': 7, 'H': 7, 'SF': 25, 'SA': 85, 'E': 15}, [1, 1, 3, .4],
      props: const [_dbs]),
  // 28 rear delt fly
  _two({'T': 70, 'H': 85, 'K': 20, 'A': 5, 'SF': 70, 'E': 18, 'hl': -1},
      {'T': 70, 'H': 85, 'K': 20, 'A': 5, 'SF': 70, 'SA': 85, 'E': 18}, [1, 1, 2, .4], props: const [_dbs]),
  // 29 one-arm row
  _two({..._rowBase, 'hxR': .47, 'hyR': .40, 'hzR': .2}, {..._rowBase, 'hxR': .20, 'hyR': .80, 'hzR': .24}, [1, 1, 2, .4],
      anchor: 'root', footIK: true, handIK: true, props: [_bench(-.5, .6, .45, .16), const Prop('dumbbell')]),
  // 30 barbell row
  _two({'T': 45, 'H': 60, 'K': 23, 'A': 8, 'SF': 45, 'SA': 8},
      {'T': 45, 'H': 60, 'K': 23, 'A': 8, 'SF': -30, 'SA': 35, 'E': 95}, [1, .3, 2, 1], props: const [_bb]),
  // 31 seated cable row
  _two({'T': 5, 'py': .4, 'fx': .80, 'fy': .40, 'fp': 80, 'fz': .12, 'SF': 90},
      {'T': -5, 'py': .4, 'fx': .80, 'fy': .40, 'fp': 80, 'fz': .12, 'SF': -25, 'SA': 6, 'E': 105}, [1, 1, 2, 1],
      anchor: 'root', footIK: true, props: [_bench(-.3, .3, .31, .18), const Prop('cable', [1.2, .75])]),
  // 32 lat pulldown
  _two({'T': -12, 'py': .55, 'H': 78, 'K': 90, 'SA': 158, 'E': 5, 'hu': 1, 'hf': 0},
      {'T': -12, 'py': .55, 'H': 78, 'K': 90, 'SF': 12, 'SA': 35, 'E': 110, 'hu': 1, 'hf': .4}, [1, .3, 3, 1],
      anchor: 'root', props: [_bench(-.18, .38, .47, .2), const Prop('handbar'), const Prop('cable', [.12, 2.0])]),
  // 33 pull-up
  _two({'py': 1.12, 'K': 20, 'H': 5, 'hx': .06, 'hy': 2.16, 'hz': .30, 'hl': 1, 'hu': -1, 'hf': .2},
      {'T': -10, 'py': 1.64, 'K': 30, 'H': 10, 'hx': .06, 'hy': 2.16, 'hz': .30, 'hl': .6, 'hu': -1, 'hf': .1},
      [1, .3, 3, 1],
      anchor: 'root', handIK: true, props: const [Prop('bar', [.06, 2.16])]),
  // 34 inverted row
  _two({'T': -66, 'py': .45, 'H': -1, 'A': 5, 'hx': -.20, 'hy': 1.13, 'hz': .26, 'hl': 1, 'hu': -1, 'hf': -.4},
      {'T': -46, 'px': .17, 'py': .70, 'H': -1, 'A': 5, 'hx': -.20, 'hy': 1.13, 'hz': .26, 'hl': .7, 'hu': -.6, 'hf': -1},
      [1, 1, 2, .4],
      anchor: 'root', handIK: true, props: const [Prop('bar', [-.20, 1.13])]),
  // 35 face pull
  _two({'SF': 95, 'K': 8, 'H': 8}, {'SF': 10, 'SA': 85, 'E': 95, 'hu': 1, 'hf': .25, 'K': 8, 'H': 8}, [1, 1, 2, 1],
      props: const [Prop('cable', [1.2, 1.6])]),
  // 36 curl
  _two({'E': 5, 'SA': 5}, {'E': 135, 'SF': 8, 'SA': 5}, [1, .3, 3, 1], props: const [_dbs]),
  // 37 hammer curl
  _two({'E': 5, 'SA': 5}, {'E': 130, 'SF': 8, 'SA': 5}, [1, .3, 3, 1], props: const [Prop('dumbbellsN')]),
  // 38 overhead triceps extension
  _two({'SF': 175, 'E': 5, 'hf': -1}, {'SF': 165, 'E': 130, 'hf': -1}, _t(3, 0, 1, 0), props: const [_dbs]),
  // 39 triceps pushdown
  _two({'T': 12, 'H': 14, 'K': 8, 'A': 6, 'SF': 12, 'E': 95}, {'T': 12, 'H': 14, 'K': 8, 'A': 6, 'SF': 12, 'E': 5},
      [1, .3, 2, 1], props: const [Prop('handbar'), Prop('cable', [.5, 2.0])]),
  // 40 forearm plank
  _two(_plank(8, {'SF': 82, 'E': 90, 'hu': 1, 'hf': 0}), _plank(8.4, {'SF': 82, 'E': 90, 'hu': 1, 'hf': 0}),
      [1.6, .2, 1.6, .2]),
  // 41 side plank
  _two({'T': 72, 'RO': 90, 'py': .38, 'SAL': 72, 'EL': 90, 'SAR': 8},
      {'T': 72, 'RO': 90, 'py': .39, 'SAL': 72, 'EL': 90, 'SAR': 8}, [1.6, .2, 1.6, .2],
      anchor: 'root'),
  // 42 dead bug
  Motion([
    {'T': -90, 'py': .1, 'H': 90, 'K': 90, 'SF': 90},
    {'T': -90, 'py': .1, 'HL': 15, 'KL': 5, 'HR': 90, 'KR': 90, 'SFR': 172, 'SFL': 90},
    {'T': -90, 'py': .1, 'HL': 15, 'KL': 5, 'HR': 90, 'KR': 90, 'SFR': 172, 'SFL': 90},
    {'T': -90, 'py': .1, 'H': 90, 'K': 90, 'SF': 90},
    {'T': -90, 'py': .1, 'HR': 15, 'KR': 5, 'HL': 90, 'KL': 90, 'SFL': 172, 'SFR': 90},
    {'T': -90, 'py': .1, 'HR': 15, 'KR': 5, 'HL': 90, 'KL': 90, 'SFL': 172, 'SFR': 90},
  ], [3, 1, 2, 3, 1, 2], anchor: 'root'),
  // 43 bird dog
  Motion([
    {'T': 82, 'py': .49, 'H': 82, 'K': 90, 'A': -50, 'SF': 82},
    {'T': 82, 'py': .49, 'HL': 0, 'KL': 0, 'HR': 82, 'KR': 90, 'A': -50, 'SFR': 175, 'SFL': 82},
    {'T': 82, 'py': .49, 'HL': 0, 'KL': 0, 'HR': 82, 'KR': 90, 'A': -50, 'SFR': 175, 'SFL': 82},
    {'T': 82, 'py': .49, 'H': 82, 'K': 90, 'A': -50, 'SF': 82},
    {'T': 82, 'py': .49, 'HR': 0, 'KR': 0, 'HL': 82, 'KL': 90, 'A': -50, 'SFL': 175, 'SFR': 82},
    {'T': 82, 'py': .49, 'HR': 0, 'KR': 0, 'HL': 82, 'KL': 90, 'A': -50, 'SFL': 175, 'SFR': 82},
  ], [2, 1, 2, 2, 1, 2], anchor: 'root'),
  // 44 crunch
  _two({'T': -90, 'py': .1, ..._supFeet, 'SF': 30, 'E': 130, 'hl': -1},
      {'T': -62, 'py': .1, ..._supFeet, 'SF': 30, 'E': 130, 'hl': -1, 'C': .06, 'N': 16}, [1, 1, 2, .4],
      anchor: 'root', footIK: true),
  // 45 hanging knee raise
  _two({'py': 1.10, 'hx': .02, 'hy': 2.16, 'hz': .24, 'hl': 1, 'hf': .2},
      {'T': -18, 'px': .14, 'py': 1.12, 'C': .05, 'H': 100, 'K': 95, 'hx': .02, 'hy': 2.16, 'hz': .24, 'hl': 1, 'hf': .2},
      [1, .3, 3, 1],
      anchor: 'root', handIK: true, props: const [Prop('bar', [.02, 2.16])]),
  // 46 mountain climber
  Motion([
    {..._climb, 'py': .50, 'fxL': .12, 'fyL': .20, 'fxR': -.80, 'fyR': .17},
    {..._climb, 'py': .53, 'fxL': -.38, 'fyL': .30, 'fxR': -.40, 'fyR': .28},
    {..._climb, 'py': .50, 'fxL': -.80, 'fyL': .17, 'fxR': .12, 'fyR': .20},
    {..._climb, 'py': .53, 'fxL': -.40, 'fyL': .28, 'fxR': -.38, 'fyR': .30},
  ], List.filled(4, .26), anchor: 'root', footIK: true, handIK: true, flow: true, stillAt: 0),
  // 47 farmer carry: heel strike, roll, push off
  Motion([
    {'px': 0.0, 'py': 0.885, 'fxL': 0.31, 'fyL': 0.085, 'fpL': 18, 'fxR': -0.31, 'fyR': 0.14, 'fpR': -38, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': -2, 'SFR': 6},
    {'px': 0.14, 'py': 0.87, 'fxL': 0.31, 'fyL': 0.07, 'fpL': 0, 'fxR': -0.16, 'fyR': 0.25, 'fpR': -50, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 0, 'SFR': 4},
    {'px': 0.31, 'py': 0.925, 'fxL': 0.31, 'fyL': 0.07, 'fpL': 0, 'fxR': 0.34, 'fyR': 0.17, 'fpR': -10, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 3, 'SFR': 1},
    {'px': 0.47, 'py': 0.91, 'fxL': 0.31, 'fyL': 0.1, 'fpL': -16, 'fxR': 0.74, 'fyR': 0.14, 'fpR': 16, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 6, 'SFR': -2},
    {'px': 0.62, 'py': 0.885, 'fxR': 0.93, 'fyR': 0.085, 'fpR': 18, 'fxL': 0.31, 'fyL': 0.14, 'fpL': -38, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 6, 'SFR': -2},
    {'px': 0.76, 'py': 0.87, 'fxR': 0.93, 'fyR': 0.07, 'fpR': 0, 'fxL': 0.46, 'fyL': 0.25, 'fpL': -50, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 4, 'SFR': 0},
    {'px': 0.93, 'py': 0.925, 'fxR': 0.93, 'fyR': 0.07, 'fpR': 0, 'fxL': 0.96, 'fyL': 0.17, 'fpL': -10, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': 1, 'SFR': 3},
    {'px': 1.09, 'py': 0.91, 'fxR': 0.93, 'fyR': 0.1, 'fpR': -16, 'fxL': 1.36, 'fyL': 0.14, 'fpL': 16, 'fz': 0.1, 'T': 2, 'SA': 6, 'E': 6, 'SFL': -2, 'SFR': 6},
  ], [.13, .14, .14, .14, .13, .14, .14, .14],
      anchor: 'root', footIK: true, flow: true, travel: 1.24, stillAt: 0, props: const [Prop('dumbbellsN')]),
  // 48 jumping jack: dip, take off, float, land soft
  Motion([
    {'K': 34, 'H': 22, 'T': 8, 'A': 14, 'AB': 2, 'SA': 10, 'SF': -4, 'E': 10, 'hu': 1, 'hf': 0},
    {'K': 2, 'H': 2, 'A': -34, 'AB': 5, 'SA': 34, 'E': 8, 'hu': 1, 'hf': 0},
    {'K': 10, 'H': 8, 'A': -28, 'AB': 14, 'SA': 112, 'E': 14, 'hu': 1, 'hf': 0},
    {'K': 14, 'H': 12, 'A': -20, 'AB': 21, 'SA': 156, 'E': 10, 'hu': 1, 'hf': 0},
    {'K': 36, 'H': 26, 'T': 7, 'A': 12, 'AB': 22, 'SA': 170, 'E': 6, 'hu': 1, 'hf': 0},
    {'K': 4, 'H': 4, 'A': -34, 'AB': 20, 'SA': 150, 'E': 10, 'hu': 1, 'hf': 0},
    {'K': 10, 'H': 8, 'A': -28, 'AB': 11, 'SA': 84, 'E': 14, 'hu': 1, 'hf': 0},
    {'K': 12, 'H': 9, 'A': -20, 'AB': 4, 'SA': 26, 'E': 12, 'hu': 1, 'hf': 0},
  ], [.15, .14, .14, .13, .15, .14, .14, .13],
      flow: true, air: const [(.15, .43), (.71, .99)], stillAt: .56),
  // 49 knee push-up: knees stay put, so the pelvis follows from the trunk angle
  _two(_knees(35), _knees(8), _t(2, 0, 1, 0), anchor: 'root', handIK: true),
];

Pose _knees(double a) => {
      'T': 90 - a, 'K': 90, 'px': .44 * math.cos(a * math.pi / 180), 'py': .06 + .44 * math.sin(a * math.pi / 180),
      'hx': .80, 'hy': .03, 'hz': .25, 'hl': 1.0, 'hu': -.9, 'hf': 0.0,
    };
