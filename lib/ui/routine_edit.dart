import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'custom_edit.dart';
import 'home.dart';
import 'library.dart';
import 'onboarding.dart';
import 'theme.dart';

Future<String?> pickExercise(BuildContext context, {String? pattern}) => Navigator.of(context).push<String>(MaterialPageRoute(
    builder: (c) => Scaffold(appBar: AppBar(), body: SafeArea(child: Library(pattern: pattern, onPick: (e) => Navigator.pop(c, e.id))))));

class RoutineEdit extends StatefulWidget {
  final Routine r;
  final bool isNew;
  const RoutineEdit(this.r, {super.key, this.isNew = false});
  @override
  State<RoutineEdit> createState() => _RoutineEditState();
}

class _RoutineEditState extends State<RoutineEdit> {
  late final name = TextEditingController(text: widget.r.name);
  Routine get r => widget.r;
  late bool added = !widget.isNew;

  /// Every edit saves at once. A new routine is added on its first exercise.
  void save() {
    final s = StoreScope.read(context);
    r.name = name.text.trim().isEmpty ? 'My routine' : name.text.trim();
    if (!added && r.items.isNotEmpty) {
      s.routines.add(r);
      added = true;
    }
    s.touch();
    setState(() {});
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final inWeek = s.week.contains(r.id);
    return Scaffold(
      appBar: AppBar(title: Text(widget.isNew ? 'New routine' : 'Edit routine'), actions: [
        if (added)
          IconButton(
              tooltip: 'Delete routine', icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirm(context, 'Delete ${r.name}?', 'Your workout history stays.', 'Delete', danger: true) && context.mounted) {
                  s.routines.remove(r);
                  s.week.removeWhere((x) => x == r.id);
                  s.touch();
                  Navigator.pop(context);
                }
              }),
      ]),
      body: SafeArea(
        child: ReorderableListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          buildDefaultDragHandles: false,
          onReorder: (a, b) {
            if (b > a) b--;
            r.items.insert(b, r.items.removeAt(a));
            save();
          },
          header: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(children: [
              TextField(controller: name, textCapitalization: TextCapitalization.sentences, onChanged: (_) => save(), decoration: const InputDecoration(labelText: 'Name', hintText: 'For example, Leg day')),
              if (added)
                SwitchListTile(
                    contentPadding: EdgeInsets.zero, title: Text('Part of my weekly plan', style: context.t.titleSmall), value: inWeek,
                    onChanged: (v) {
                      v ? s.week.add(r.id) : s.week.removeWhere((x) => x == r.id);
                      s.touch();
                    }),
            ]),
          ),
          footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (r.items.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text('Add the first exercise to save this routine.', style: context.t.bodyMedium)),
            OutlinedButton.icon(
                onPressed: () async {
                  final id = await pickExercise(context);
                  if (id == null) return;
                  final e = s.ex(id)!;
                  r.items.add(e.mode == 't' ? PlanItem(id, lo: 20, hi: 45, rest: 60) : PlanItem(id));
                  save();
                },
                icon: const Icon(Icons.add), label: const Text('Add exercise')),
            const SizedBox(height: 10),
            if (r.items.isNotEmpty)
              FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    startRoutine(context, r);
                  },
                  child: const Text('Start workout')),
          ]),
          children: [
            for (final (i, it) in r.items.indexed)
              Padding(
                key: ObjectKey(it),
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: p.surface, borderRadius: BorderRadius.circular(14), clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _edit(context, it),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.ex(it.ex)?.name ?? 'Removed exercise', style: context.t.titleMedium),
                            Text('${it.sets} sets of ${it.lo} to ${it.hi}${s.ex(it.ex)?.mode == 't' ? ' seconds' : ''}, rest ${it.rest} s', style: context.t.bodySmall),
                            if (it.superset) Text('Superset with the next one', style: ar(13.5, 600, color: p.main)),
                          ]),
                        ),
                        IconButton(tooltip: 'Remove ${s.ex(it.ex)?.name ?? 'exercise'}', onPressed: () => _remove(it), icon: const Icon(Icons.close)),
                        ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(14), child: Icon(Icons.drag_handle))),
                      ]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _remove(PlanItem it) {
    final i = r.items.indexOf(it), s = StoreScope.read(context);
    r.items.removeAt(i);
    save();
    undoBar(context, 'Exercise removed.', () {
      r.items.insert(i.clamp(0, r.items.length), it);
      mounted ? save() : s.touch();
    });
  }

  void _edit(BuildContext context, PlanItem it) => showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
            final s = StoreScope.read(context);
            final timed = s.ex(it.ex)?.mode == 't';
            void up(VoidCallback f) {
              f();
              set(() {});
              save();
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom + MediaQuery.paddingOf(c).bottom),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.ex(it.ex)?.name ?? '', style: c.t.headlineSmall),
                NumberRow(label: 'Sets', value: it.sets.toDouble(), step: 1, min: 1, max: 12, onChanged: (v) => up(() => it.sets = v.round())),
                NumberRow(label: timed ? 'From (s)' : 'Reps from', value: it.lo.toDouble(), step: timed ? 5 : 1, min: 1, max: 300, onChanged: (v) => up(() => it.lo = v.round())),
                NumberRow(label: timed ? 'To (s)' : 'Reps to', value: it.hi.toDouble(), step: timed ? 5 : 1, min: 1, max: 300, onChanged: (v) => up(() => it.hi = v.round())),
                NumberRow(label: 'Rest (s)', value: it.rest.toDouble(), step: 15, min: 15, max: 600, onChanged: (v) => up(() => it.rest = v.round())),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Superset with the next one'), value: it.superset, onChanged: (v) => up(() => it.superset = v)),
                Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          onPressed: () async {
                            final id = await pickExercise(context, pattern: s.ex(it.ex)?.pattern);
                            if (id != null) up(() => it.ex = id);
                          },
                          child: const Text('Swap'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: c.c.red),
                          onPressed: () {
                            Navigator.pop(c);
                            _remove(it);
                          },
                          child: const Text('Remove'))),
                ]),
              ]),
            );
          }));
}
