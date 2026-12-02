import 'package:flutter/material.dart';
import 'data/catalog.dart';
import 'data/models.dart';
import 'data/store.dart';
import 'main.dart';

/// Sample data for store screenshots. Never shipped: nothing imports this file.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final s = Store();
  s.installPlan(Profile(goal: 'gain', level: 1, days: 4, minutes: 60, sex: 'f', age: 29, cm: 168, kg: 64, waist: 72, equipment: {...equipmentNames.keys}));
  s.toured = true;
  s.theme = const String.fromEnvironment('THEME', defaultValue: 'light');
  final now = DateTime.now();
  s.planStart = now.subtract(const Duration(days: 34));
  s.body.clear();
  for (var i = 0; i < 6; i++) {
    s.body.add(BodyEntry(now.subtract(Duration(days: 35 - i * 7)), 63.2 + i * .25, waist: 72));
  }
  for (var i = 0; i < 18; i++) {
    final r = s.next!;
    final start = now.subtract(Duration(days: 35 - i * 2));
    final w = s.startWorkout(r)..start = start;
    for (final x in w.items) {
      final mode = s.ex(x.ex)?.mode;
      for (final q in x.sets) {
        if (mode == 'w' && q.kg == 0) q.kg = 20;
        if (mode == 'w') q.kg += (i ~/ 4) * 2.5 - (i ~/ 8) * 2.5;
        q.done = true;
      }
    }
    s.finishWorkout();
    s.history.last.end = start.add(const Duration(minutes: 52));
  }
  runApp(FulcrumApp(s));
}
