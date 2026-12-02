import 'dart:math' as math;
import 'catalog.dart';
import 'models.dart';

class Nutrition {
  final double bmr, tdee, kcal, protein, fat, carbs, fibre, water;
  const Nutrition(this.bmr, this.tdee, this.kcal, this.protein, this.fat, this.carbs, this.fibre, this.water);
}

/// Goal actually used: no calorie cut below BMI 18.5, under 18 or with a health flag.
String effectiveGoal(Profile p) =>
    p.goal == 'lose' && (p.bmi < 18.5 || p.age < 18 || p.healthFlag) ? 'fitness' : p.goal;

Nutrition nutrition(Profile p) {
  final bmr = 10 * p.kg + 6.25 * p.cm - 5 * p.age + (p.sex == 'm' ? 5 : -161);
  final tdee = bmr * p.activity;
  final goal = effectiveGoal(p);
  var kcal = switch (goal) {
    'lose' => tdee - math.min(tdee * .2, 750),
    'recomp' => tdee * .95,
    'gain' => tdee * (p.tier < 2 ? 1.12 : 1.07),
    _ => tdee,
  };
  kcal = math.max(kcal, math.max(bmr, p.sex == 'm' ? 1500 : 1200)).toDouble();
  final ref = p.bmi >= 30 ? (p.kg + 25 * (p.cm / 100) * (p.cm / 100)) / 2 : p.kg;
  final protein = ref * (goal == 'lose' ? 2.0 : 1.6);
  final fat = math.max(kcal * .25 / 9, .6 * ref);
  final carbs = math.max(0, (kcal - protein * 4 - fat * 9) / 4).toDouble();
  return Nutrition(bmr, tdee, kcal, protein, fat, carbs, math.max(25, kcal * .014), p.kg * .035);
}

String bmiBand(double b) => b < 18.5
    ? 'Below the healthy range'
    : b < 25
        ? 'Healthy range'
        : b < 30
            ? 'Above the healthy range'
            : b < 40
                ? 'High'
                : 'Very high: train with medical supervision';

(int, int) sessionSets(int minutes) => switch (minutes) { 20 => (6, 8), 30 => (9, 12), 45 => (14, 16), _ => (18, 22) };

const _days = <String, List<String>>{
  'Full body A': ['squat', 'hpush', 'hpull', 'hinge', 'core', 'sidedelt', 'biceps', 'calf'],
  'Full body B': ['hinge', 'vpull', 'vpush', 'lunge', 'core', 'triceps', 'glute', 'reardelt'],
  'Upper A': ['hpush', 'hpull', 'vpush', 'vpull', 'sidedelt', 'biceps', 'triceps', 'reardelt'],
  'Lower A': ['squat', 'hinge', 'lunge', 'calf', 'core', 'hamiso', 'glute'],
  'Upper B': ['vpull', 'vpush', 'hpush', 'hpull', 'reardelt', 'triceps', 'biceps', 'chestiso'],
  'Lower B': ['hinge', 'squat', 'glute', 'quadiso', 'core', 'lunge', 'calf'],
  'Full body': ['squat', 'hpush', 'hpull', 'glute', 'core', 'sidedelt', 'calf'],
  'Push A': ['hpush', 'vpush', 'sidedelt', 'triceps', 'chestiso', 'core'],
  'Pull A': ['vpull', 'hpull', 'reardelt', 'biceps', 'core', 'cardio'],
  'Legs A': ['squat', 'hinge', 'lunge', 'calf', 'core', 'quadiso', 'hamiso'],
  'Push B': ['vpush', 'hpush', 'triceps', 'sidedelt', 'chestiso', 'core'],
  'Pull B': ['hpull', 'vpull', 'biceps', 'reardelt', 'core', 'cardio'],
  'Legs B': ['hinge', 'squat', 'glute', 'calf', 'core', 'lunge', 'hamiso'],
};

/// Patterns to fall back on when the equipment or joints rule a pattern out.
const _alt = {
  'vpull': ['hpull', 'reardelt', 'core'], 'hpull': ['reardelt', 'core'], 'vpush': ['hpush'], 'quadiso': ['lunge', 'squat'],
  'hamiso': ['glute', 'hinge'], 'hinge': ['glute'], 'chestiso': ['hpush'], 'triceps': ['hpush'], 'biceps': ['hpull', 'core'],
  'sidedelt': ['vpush', 'core'], 'reardelt': ['hpull', 'core'], 'lunge': ['glute', 'squat'], 'squat': ['glute'],
  'hpush': ['core'], 'calf': ['core'], 'glute': ['core'], 'cardio': ['core'],
};

List<String> split(Profile p) {
  var d = p.days;
  if (p.tier < 2) d = math.min(d, 4);
  return switch (d) {
    2 => ['Full body A', 'Full body B'],
    3 => ['Full body A', 'Full body B', 'Full body A'],
    4 => ['Upper A', 'Lower A', 'Upper B', 'Lower B'],
    5 => ['Upper A', 'Lower A', 'Upper B', 'Lower B', 'Full body'],
    _ => ['Push A', 'Pull A', 'Legs A', 'Push B', 'Pull B', 'Legs B'],
  };
}

bool allowed(Exercise e, Profile p) =>
    e.equipment.every(p.equipment.contains) &&
    e.level <= p.tier &&
    !e.protects.any(p.avoid.contains) &&
    !(p.healthFlag && e.usesBarbell);

int _score(Exercise e, Profile p) {
  var s = 0;
  if (e.mode == 'w' && e.equipment.isNotEmpty) s += 4;
  if (e.usesBarbell) s += p.tier == 2 || p.goal == 'strength' ? 3 : -1;
  if (e.equipment.contains('machine') && p.tier == 0) s += 1;
  s += e.level;
  return s;
}

/// Target hard sets per muscle per week.
(int, int) weeklyTarget(Profile p) => switch (p.tier) { 0 => (4, 8), 1 => (8, 12), _ => (10, 20) };

/// Muscles the plan aims for. Forearms have no direct exercise.
final targetGroups = [for (final g in muscleGroups) if (g != 'Forearms') g];

const _upperPats = {'hpush', 'vpush', 'hpull', 'vpull', 'chestiso', 'sidedelt', 'reardelt', 'biceps', 'triceps', 'core'};
const _lowerPats = {'squat', 'hinge', 'lunge', 'glute', 'quadiso', 'hamiso', 'calf', 'core'};
Set<String> _dayPats(String day) => day.startsWith('Upper')
    ? _upperPats
    : day.startsWith('L')
        ? _lowerPats
        : day.startsWith('Push')
            ? const {'hpush', 'vpush', 'sidedelt', 'triceps', 'chestiso', 'core'}
            : day.startsWith('Pull')
                ? const {'vpull', 'hpull', 'reardelt', 'biceps', 'core'}
                : {..._upperPats, ..._lowerPats};

class _Pick {
  final Exercise e;
  final int sets;
  const _Pick(this.e, this.sets);
}

typedef _Week = Map<String, List<_Pick>>;

/// How far a week is from the targets. Lower is better.
double _cost(_Week w, Map<String, int> freq, Profile p, (int, int) budget) {
  final (lo, hi) = weeklyTarget(p);
  final week = <String, int>{}, hits = <String, int>{}, uses = <String, int>{};
  var c = 0.0;
  w.forEach((day, picks) {
    final f = freq[day]!, pats = <String>{};
    final here = <String, int>{};
    var total = 0;
    for (final x in picks) {
      total += x.sets;
      uses[x.e.id] = (uses[x.e.id] ?? 0) + 1;
      c += .25 - .04 * _score(x.e, p) + (x.sets - (p.tier == 0 ? 2 : 3)).abs() * .05;
      if (!pats.add(x.e.pattern)) c += x.e.pattern == 'hinge' || x.e.pattern == 'squat' ? 1.5 : .4;
      if (!_days[day]!.contains(x.e.pattern)) c += .3;
      for (final g in x.e.groups) {
        here[g] = (here[g] ?? 0) + x.sets;
      }
    }
    // The first two patterns are the day's main lifts.
    for (final m in _days[day]!.take(2)) {
      if (!pats.contains(m) && builtIn.any((e) => e.pattern == m && allowed(e, p))) c += 30;
    }
    // A full body day always has legs and an upper-body push or pull.
    if (day.startsWith('Full')) {
      if (!picks.any((x) => x.e.lower && x.e.pattern != 'calf')) c += 60;
      if (!picks.any((x) => x.e.compound && !x.e.lower)) c += 60;
    }
    if (total > budget.$2) c += 1000.0 * (total - budget.$2);
    if (total < budget.$1) c += .15 * (budget.$1 - total);
    if (total < 6) c += 3.0 * (6 - total);
    here.forEach((g, n) {
      if (n > 10) c += 500.0 * (n - 10);
      week[g] = (week[g] ?? 0) + n * f;
      hits[g] = (hits[g] ?? 0) + f;
    });
  });
  for (final n in uses.values) {
    c += .3 * (n - 1);
  }
  for (final g in targetGroups) {
    final n = week[g] ?? 0;
    if (n < lo) c += 1.0 * (lo - n) * (lo - n) + 3;
    if (n > hi) c += 3.0 * (n - hi) * (n - hi) + 3;
    if (n > 0 && (hits[g] ?? 0) < 2) c += 2;
  }
  return c;
}

/// Starts from the day templates, then makes the best single change until none helps.
List<Routine> generatePlan(Profile p) {
  final names = split(p), budget = sessionSets(p.minutes), goal = effectiveGoal(p);
  final freq = <String, int>{};
  for (final n in names) {
    freq[n] = (freq[n] ?? 0) + 1;
  }
  final pool = builtIn.where((e) => allowed(e, p)).toList()
    ..sort((a, b) {
      final d = _score(b, p) - _score(a, p);
      return d != 0 ? d : a.motionIndex - b.motionIndex;
    });
  final base = (p.tier == 0 || p.minutes == 20) ? 2 : 3;
  final maxEx = math.max(3, budget.$2 ~/ 2);
  var best = <String, List<_Pick>>{};
  final used = <String>{};
  for (final day in freq.keys) {
    final picks = <_Pick>[];
    for (final pat in _days[day]!) {
      if ((picks.length + 1) * base > budget.$2) break;
      for (final q in [pat, ...?_alt[pat]]) {
        final c = pool.where((e) => e.pattern == q && !picks.any((x) => x.e == e)).toList();
        if (c.isEmpty) continue;
        final e = c.firstWhere((e) => !used.contains(e.id), orElse: () => c.first);
        picks.add(_Pick(e, base));
        used.add(e.id);
        break;
      }
    }
    best[day] = picks;
  }
  var cost = _cost(best, freq, p, budget);
  for (var step = 0; step < 80; step++) {
    _Week? win;
    var winCost = cost - 1e-6;
    void attempt(String day, List<_Pick> picks) {
      if (picks.isEmpty || picks.length > maxEx) return;
      final w = {...best, day: picks};
      final c = _cost(w, freq, p, budget);
      if (c < winCost) {
        winCost = c;
        win = w;
      }
    }

    for (final day in best.keys) {
      final now = best[day]!, pats = _dayPats(day);
      final free = [for (final e in pool) if (pats.contains(e.pattern) && !now.any((x) => x.e == e)) e];
      for (final e in free) {
        attempt(day, [...now, _Pick(e, 2)]);
      }
      for (var i = 0; i < now.length; i++) {
        final x = now[i];
        List<_Pick> put(_Pick y) => [...now]..[i] = y;
        if (x.sets < 5) attempt(day, put(_Pick(x.e, x.sets + 1)));
        if (x.sets > 2) attempt(day, put(_Pick(x.e, x.sets - 1)));
        attempt(day, [...now]..removeAt(i));
        for (final e in free) {
          attempt(day, put(_Pick(e, x.sets)));
        }
      }
    }
    if (win == null) break;
    best = win!;
    cost = winCost;
  }
  return [
    for (final day in best.keys)
      Routine('gen_${day.replaceAll(' ', '_')}', day, _items(_ordered(best[day]!), p, goal))
  ];
}

/// Big lifts first, core and timed work last.
List<_Pick> _ordered(List<_Pick> picks) {
  int rank(Exercise e) => e.pattern == 'core' || e.pattern == 'cardio' ? 2 : e.compound ? 0 : 1;
  final at = {for (final (i, x) in picks.indexed) x: i};
  return [...picks]..sort((a, b) {
      final d = rank(a.e) - rank(b.e);
      return d != 0 ? d : at[a]! - at[b]!;
    });
}

List<PlanItem> _items(List<_Pick> picks, Profile p, String goal) {
  final items = [
    for (final x in picks)
      () {
        final e = x.e;
        var (lo, hi) = e.mode == 't'
            ? (p.tier == 0 ? (20, 40) : (30, 60))
            : !e.compound
                ? (10, p.tier == 0 ? 15 : 20)
                : p.tier == 0
                    ? (8, 15)
                    : goal == 'strength' && e.usesBarbell
                        ? (3, 6)
                        : (6, 12);
        if (p.healthFlag && e.mode != 't') (lo, hi) = (10, 15);
        return PlanItem(e.id, sets: x.sets, lo: lo, hi: hi, rest: e.compound && p.minutes > 30 ? 120 : 75);
      }()
  ];
  // Short sessions pair neighbours that do not share a muscle.
  if (p.minutes <= 30) {
    for (var i = 0; i + 1 < items.length; i += 2) {
      final a = builtInById[items[i].ex]!, b = builtInById[items[i + 1].ex]!;
      if (!a.groups.any(b.groups.contains)) items[i].superset = true;
    }
  }
  return items;
}

Map<String, int> weeklySets(List<Routine> routines, List<String> week, Exercise? Function(String) byId) {
  final out = <String, int>{};
  for (final n in week) {
    final r = routines.where((x) => x.name == n).firstOrNull;
    for (final i in r?.items ?? const <PlanItem>[]) {
      for (final g in byId(i.ex)?.groups ?? const <String>[]) {
        out[g] = (out[g] ?? 0) + i.sets;
      }
    }
  }
  return out;
}

double increment(Exercise e, Profile? p) {
  if (e.usesBarbell) return e.lower ? ((p?.tier ?? 0) == 2 ? 2.5 : 5) : 2.5;
  if (e.equipment.contains('machine') || e.equipment.contains('cable')) return 5;
  return 2;
}

/// Next load from double progression. [history] is newest first.
(double, String?) suggestLoad(Exercise e, Profile? p, List<ExLog> history, int hi, int lo) {
  if (history.isEmpty) return (0, null);
  final last = history.first.work.toList();
  if (last.isEmpty) return (0, null);
  final kg = last.map((s) => s.kg).reduce(math.max);
  if (e.mode != 'w' || kg <= 0) {
    return (kg, last.every((s) => s.reps >= hi) ? 'You hit the top of the range. Try: ${e.harder.isEmpty ? 'a slower tempo' : e.harder}.' : null);
  }
  if (last.every((s) => s.reps >= hi && s.kg >= kg)) {
    final inc = increment(e, p);
    return (kg + inc, 'All sets reached $hi reps last time, so the weight goes up.');
  }
  if (history.length >= 3) {
    double best(ExLog l) => l.work.fold(0.0, (a, s) => math.max(a, s.e1rm));
    final b = history.take(3).map(best).toList();
    final weights = history.take(3).map((l) => l.work.fold(0.0, (a, s) => math.max(a, s.kg))).toSet();
    if (weights.length == 1 && b[0] <= b[2] && last.any((s) => s.reps < lo)) {
      final inc = e.usesBarbell ? 2.5 : 1.0;
      return ((kg * .9 / inc).round() * inc, 'No progress in 3 sessions, so drop 10% and build back up.');
    }
  }
  return (kg, null);
}

/// Returning lifters ease back in over four weeks.
double returnLoad(int week) => switch (week) { 0 => .65, 1 => .75, 2 => .88, _ => 1 };
double returnVolume(int week) => switch (week) { 0 => .5, 1 => .7, 2 => .85, _ => 1 };

/// Plates per side for a 20 kg (or 45 lb) bar, largest first.
List<double> plates(double total, {bool lb = false}) {
  final sizes = lb ? [45.0, 35.0, 25.0, 10.0, 5.0, 2.5] : [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
  var side = (total - (lb ? 45 : 20)) / 2;
  final out = <double>[];
  for (final s in sizes) {
    while (side >= s - 1e-6) {
      out.add(s);
      side -= s;
    }
  }
  return out;
}
