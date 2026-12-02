import '../rig/free.dart';
import '../rig/rig.dart';
import 'exercise_text.g.dart';
import 'motions.dart';

const equipmentNames = {
  'dumbbell': 'Dumbbells', 'barbell': 'Barbell and rack', 'bench': 'Bench or box', 'machine': 'Gym machines',
  'cable': 'Cable station', 'bar': 'Pull-up or low bar', 'dipbars': 'Dip bars',
};

/// n: [equipment, pattern, minLevel (0 new, 1 beginner, 2 intermediate), joints to protect, mode]
/// mode: w weight and reps, r reps only, t timed seconds
const _meta = <int, (List<String>, String, int, List<String>, String)>{
  1: ([], 'squat', 0, ['knee'], 'r'), 2: (['dumbbell'], 'squat', 0, ['knee'], 'w'),
  3: (['barbell'], 'squat', 1, ['knee', 'back'], 'w'), 4: (['dumbbell'], 'hinge', 0, ['back'], 'w'),
  5: (['barbell'], 'hinge', 1, ['back'], 'w'), 6: (['bench', 'barbell'], 'glute', 0, [], 'w'),
  7: ([], 'glute', 0, [], 'r'), 8: ([], 'lunge', 0, ['knee'], 'w'), 9: ([], 'lunge', 1, ['knee'], 'w'),
  10: (['bench', 'dumbbell'], 'lunge', 2, ['knee'], 'w'), 11: (['bench'], 'lunge', 0, ['knee'], 'w'),
  12: (['machine'], 'squat', 0, ['knee'], 'w'), 13: (['machine'], 'quadiso', 0, ['knee'], 'w'),
  14: (['machine'], 'hamiso', 0, [], 'w'), 15: ([], 'calf', 0, [], 'w'),
  16: ([], 'hpush', 1, ['shoulder', 'wrist'], 'r'), 17: (['bench'], 'hpush', 0, ['wrist'], 'r'),
  18: (['bench', 'dumbbell'], 'hpush', 0, ['shoulder'], 'w'), 19: (['bench', 'barbell'], 'hpush', 1, ['shoulder'], 'w'),
  20: (['dumbbell'], 'hpush', 0, [], 'w'), 21: (['bench', 'dumbbell'], 'hpush', 1, ['shoulder'], 'w'),
  22: (['bench', 'dumbbell'], 'chestiso', 1, ['shoulder'], 'w'), 23: (['dipbars'], 'hpush', 2, ['shoulder'], 'r'),
  24: (['bench'], 'triceps', 1, ['shoulder', 'wrist'], 'r'), 25: (['dumbbell'], 'vpush', 0, ['shoulder'], 'w'),
  26: (['barbell'], 'vpush', 1, ['shoulder', 'back'], 'w'), 27: (['dumbbell'], 'sidedelt', 0, ['shoulder'], 'w'),
  28: (['dumbbell'], 'reardelt', 0, ['back'], 'w'), 29: (['bench', 'dumbbell'], 'hpull', 0, [], 'w'),
  30: (['barbell'], 'hpull', 1, ['back'], 'w'), 31: (['cable'], 'hpull', 0, [], 'w'),
  32: (['cable'], 'vpull', 0, [], 'w'), 33: (['bar'], 'vpull', 2, ['shoulder'], 'r'),
  34: (['bar'], 'hpull', 0, [], 'r'), 35: (['cable'], 'reardelt', 0, [], 'w'),
  36: (['dumbbell'], 'biceps', 0, [], 'w'), 37: (['dumbbell'], 'biceps', 0, [], 'w'),
  38: (['dumbbell'], 'triceps', 0, ['shoulder'], 'w'), 39: (['cable'], 'triceps', 0, [], 'w'),
  40: ([], 'core', 0, [], 't'), 41: ([], 'core', 0, ['shoulder'], 't'), 42: ([], 'core', 0, [], 'r'),
  43: ([], 'core', 0, ['wrist'], 'r'), 44: ([], 'core', 0, ['back'], 'r'), 45: (['bar'], 'core', 2, ['shoulder'], 'r'),
  46: ([], 'cardio', 0, ['wrist'], 't'), 47: (['dumbbell'], 'cardio', 0, [], 't'), 48: ([], 'cardio', 0, ['knee'], 't'), 49: ([], 'hpush', 0, ['knee', 'wrist'], 'r'),
};

/// Spec muscle names grouped for filters, volume targets and the figure's highlight.
const _group = {
  'quads': 'Quads', 'glutes': 'Glutes', 'glute medius': 'Glutes', 'hamstrings': 'Hamstrings', 'calves': 'Calves',
  'gastrocnemius': 'Calves', 'soleus': 'Calves', 'pecs': 'Chest', 'lower pecs': 'Chest', 'upper pecs': 'Chest',
  'triceps': 'Triceps', 'delts': 'Shoulders', 'front delts': 'Shoulders', 'side delts': 'Shoulders',
  'rear delts': 'Shoulders', 'lats': 'Back', 'rhomboids': 'Back', 'traps': 'Back', 'erectors': 'Back',
  'upper back': 'Back', 'biceps': 'Biceps', 'brachialis': 'Biceps', 'brachioradialis': 'Biceps', 'abs': 'Core',
  'core': 'Core', 'deep abs': 'Core', 'obliques': 'Core', 'QL': 'Core', 'hip flexors': 'Core', 'grip': 'Forearms',
};
const _zone = {
  'Quads': ['thigh'], 'Glutes': ['hip', 'thigh'], 'Hamstrings': ['thigh'], 'Calves': ['shin'], 'Chest': ['chest'],
  'Triceps': ['upper'], 'Shoulders': ['shoulder'], 'Back': ['chest'], 'Biceps': ['upper'], 'Core': ['core'],
  'Forearms': ['fore'],
};
List<String> zonesOf(String group) => _zone[group] ?? const [];
const muscleGroups = ['Quads', 'Glutes', 'Hamstrings', 'Calves', 'Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps', 'Core', 'Forearms'];

class Exercise {
  final String id, name, cat, setup, tempo, easier, harder, pattern, mode;
  final List<String> primary, secondary, cues, mistakes, equipment, protects, groups;
  final int level, motionIndex;
  final bool custom;
  final FreeMotion? own; // animation made in the app
  bool removed = false; // kept so past workouts still show its name
  Exercise({
    required this.id, required this.name, this.cat = 'Custom', this.setup = '', this.tempo = '', this.easier = '',
    this.harder = '', this.pattern = 'custom', this.mode = 'w', this.primary = const [], this.secondary = const [],
    this.cues = const [], this.mistakes = const [], this.equipment = const [], this.protects = const [], this.level = 0,
    this.motionIndex = -1, this.custom = false, this.own, this.removed = false, required this.groups,
  });

  bool get animated => motionIndex >= 0 || own != null;
  Motion get motion => own ?? motions[motionIndex];
  bool get compound => const {'squat', 'hinge', 'lunge', 'hpush', 'vpush', 'hpull', 'vpull'}.contains(pattern);
  bool get lower => const {'squat', 'hinge', 'lunge', 'glute', 'quadiso', 'hamiso', 'calf'}.contains(pattern);
  bool get usesBarbell => equipment.contains('barbell');
  late final Set<String> zones = {for (final g in groups) ...?_zone[g]};
  String get equipmentLabel => equipment.isEmpty ? 'No equipment' : equipment.map((e) => equipmentNames[e]!).join(', ');

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'groups': groups, 'mode': mode, 'setup': setup, 'cues': cues, 'mistakes': mistakes,
        'equipment': equipment, 'motion': own?.toJson(), 'removed': removed,
      };
  factory Exercise.customFrom(Map<String, dynamic> j) => Exercise(
      id: j['id'], name: j['name'], groups: List<String>.from(j['groups']), primary: List<String>.from(j['groups']),
      mode: j['mode'] ?? 'w', custom: true, setup: j['setup'] ?? '', cues: List<String>.from(j['cues'] ?? const []),
      mistakes: List<String>.from(j['mistakes'] ?? const []),
      equipment: [for (final x in j['equipment'] ?? const []) if (equipmentNames.containsKey(x)) x as String],
      own: j['motion'] == null ? null : FreeMotion.from(j['motion']), removed: j['removed'] ?? false);
}

/// The spec lists this inside #17. It needs no equipment, so it stands alone here.
final _kneePushUp = {
  ...exerciseText.firstWhere((e) => e['n'] == 16), 'n': 49, 'name': 'Knee push-up',
  'setup': 'hands a little wider than your shoulders; knees bent to 90 degrees; straight line from knees to shoulders',
  'easier': 'wall push-up', 'harder': 'full push-up',
};

final List<Exercise> builtIn = [
  for (final e in [...exerciseText, _kneePushUp])
    () {
      final n = e['n'] as int;
      final m = _meta[n]!;
      final p = List<String>.from(e['p']);
      return Exercise(
        id: 'x$n', name: n == 17 ? 'Incline push-up' : e['name'], cat: e['cat'], setup: e['setup'], tempo: e['tempo'], easier: e['easier'],
        harder: e['harder'], primary: p, secondary: List<String>.from(e['s']), cues: List<String>.from(e['cues']),
        mistakes: List<String>.from(e['mistakes']), equipment: m.$1, pattern: m.$2, level: m.$3, protects: m.$4,
        mode: m.$5, motionIndex: n - 1,
        groups: {for (final x in p) if (_group[x] != null) _group[x]!}.toList(),
      );
    }()
];
final Map<String, Exercise> builtInById = {for (final e in builtIn) e.id: e};
