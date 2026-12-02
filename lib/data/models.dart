class Profile {
  String goal; // lose, recomp, gain, strength, fitness
  int level; // 0 never, 1 <6 months, 2 6-24 months, 3 2+ years, 4 returning
  int breakMonths; // when returning
  int days, minutes;
  Set<String> equipment, avoid;
  String sex; // m f
  int age;
  double cm, kg;
  double? waist;
  double activity;
  bool lb, healthFlag;
  Profile({
    this.goal = 'recomp', this.level = 0, this.breakMonths = 3, this.days = 3, this.minutes = 45, Set<String>? equipment,
    Set<String>? avoid, this.sex = 'm', this.age = 28, this.cm = 170, this.kg = 70, this.waist, this.activity = 1.375,
    this.lb = false, this.healthFlag = false,
  })  : equipment = equipment ?? {},
        avoid = avoid ?? {};

  double get bmi => kg / (cm / 100) / (cm / 100);

  /// 0 new or returning, 1 beginner, 2 intermediate.
  int get tier => switch (level) { 1 => 1, 2 || 3 => 2, _ => 0 };

  Map<String, dynamic> toJson() => {
        'goal': goal, 'level': level, 'breakMonths': breakMonths, 'days': days, 'minutes': minutes,
        'equipment': equipment.toList(), 'avoid': avoid.toList(), 'sex': sex, 'age': age, 'cm': cm, 'kg': kg,
        'waist': waist, 'activity': activity, 'lb': lb, 'healthFlag': healthFlag,
      };
  factory Profile.from(Map<String, dynamic> j) => Profile(
        goal: j['goal'], level: j['level'], breakMonths: j['breakMonths'] ?? 3, days: j['days'], minutes: j['minutes'],
        equipment: Set<String>.from(j['equipment']), avoid: Set<String>.from(j['avoid']), sex: j['sex'], age: j['age'],
        cm: (j['cm'] as num).toDouble(), kg: (j['kg'] as num).toDouble(), waist: (j['waist'] as num?)?.toDouble(),
        activity: (j['activity'] as num).toDouble(), lb: j['lb'] ?? false, healthFlag: j['healthFlag'] ?? false,
      );
}

class PlanItem {
  String ex;
  int sets, lo, hi, rest;
  bool superset; // paired with the next item
  PlanItem(this.ex, {this.sets = 3, this.lo = 8, this.hi = 12, this.rest = 90, this.superset = false});
  Map<String, dynamic> toJson() => {'ex': ex, 'sets': sets, 'lo': lo, 'hi': hi, 'rest': rest, 'ss': superset};
  factory PlanItem.from(Map<String, dynamic> j) => PlanItem(j['ex'],
      sets: j['sets'], lo: j['lo'], hi: j['hi'], rest: j['rest'], superset: j['ss'] ?? false);
}

class Routine {
  String id, name;
  List<PlanItem> items;
  Routine(this.id, this.name, this.items);
  int get setCount => items.fold(0, (a, b) => a + b.sets);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'items': [for (final i in items) i.toJson()]};
  factory Routine.from(Map<String, dynamic> j) =>
      Routine(j['id'], j['name'], [for (final i in j['items']) PlanItem.from(i)]);
  Routine copy() => Routine.from(toJson());
}

class SetLog {
  double kg;
  int reps;
  int? rir;
  bool done, warmup;
  SetLog(this.kg, this.reps, {this.done = false, this.rir, this.warmup = false});
  double get e1rm => reps <= 0 || kg <= 0 ? 0 : (reps == 1 ? kg : kg * (1 + reps / 30));
  Map<String, dynamic> toJson() => {'kg': kg, 'reps': reps, 'done': done, 'rir': rir, 'wu': warmup};
  factory SetLog.from(Map<String, dynamic> j) => SetLog((j['kg'] as num).toDouble(), j['reps'],
      done: j['done'] ?? false, rir: j['rir'], warmup: j['wu'] ?? false);
}

class ExLog {
  String ex, note;
  int lo, hi, rest;
  bool superset;
  List<SetLog> sets;
  ExLog(this.ex, this.sets, {this.lo = 8, this.hi = 12, this.rest = 90, this.note = '', this.superset = false});
  Iterable<SetLog> get work => sets.where((s) => s.done && !s.warmup);
  Map<String, dynamic> toJson() => {
        'ex': ex, 'note': note, 'lo': lo, 'hi': hi, 'rest': rest, 'ss': superset, 'sets': [for (final s in sets) s.toJson()],
      };
  factory ExLog.from(Map<String, dynamic> j) => ExLog(j['ex'], [for (final s in j['sets']) SetLog.from(s)],
      lo: j['lo'], hi: j['hi'], rest: j['rest'], note: j['note'] ?? '', superset: j['ss'] ?? false);
}

class Workout {
  String id, name;
  String? routine;
  DateTime start;
  DateTime? end;
  List<ExLog> items;
  Workout(this.id, this.name, this.start, this.items, {this.routine, this.end});
  int get doneSets => items.fold(0, (a, e) => a + e.work.length);
  int get totalSets => items.fold(0, (a, e) => a + e.sets.length);
  double get volume => items.fold(0, (a, e) => a + e.work.fold(0, (b, s) => b + s.kg * s.reps));
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'routine': routine, 'start': start.toIso8601String(), 'end': end?.toIso8601String(),
        'items': [for (final i in items) i.toJson()],
      };
  factory Workout.from(Map<String, dynamic> j) => Workout(
      j['id'], j['name'], DateTime.parse(j['start']), [for (final i in j['items']) ExLog.from(i)],
      routine: j['routine'], end: j['end'] == null ? null : DateTime.parse(j['end']));
}

class BodyEntry {
  DateTime date;
  double kg;
  double? waist;
  BodyEntry(this.date, this.kg, {this.waist});
  Map<String, dynamic> toJson() => {'date': date.toIso8601String(), 'kg': kg, 'waist': waist};
  factory BodyEntry.from(Map<String, dynamic> j) =>
      BodyEntry(DateTime.parse(j['date']), (j['kg'] as num).toDouble(), waist: (j['waist'] as num?)?.toDouble());
}
