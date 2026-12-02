import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../data/store.dart';
import '../rig/free.dart';
import 'animator.dart';
import 'figure.dart';
import 'home.dart';
import 'library.dart';
import 'theme.dart';

/// Create or change one of the user's own exercises. Pops with the saved exercise.
class CustomEdit extends StatefulWidget {
  final Exercise? from;
  final bool copy; // start from a built-in exercise
  final String name;
  const CustomEdit({super.key, this.from, this.copy = false, this.name = ''});
  @override
  State<CustomEdit> createState() => _CustomEditState();
}

class _CustomEditState extends State<CustomEdit> {
  late final e = widget.from;
  late final name = TextEditingController(text: e == null ? widget.name : widget.copy ? 'My ${e!.name[0].toLowerCase()}${e!.name.substring(1)}' : e!.name);
  late final setup = TextEditingController(text: e == null ? '' : widget.copy ? plainSetup(e!.setup) : e!.setup);
  late final cues = [for (final c in e?.cues ?? const <String>[]) TextEditingController(text: c)];
  late final mistakes = [for (final c in e?.mistakes ?? const <String>[]) TextEditingController(text: c)];
  late final groups = {...?e?.groups};
  late final gear = {...?e?.equipment};
  late String mode = e?.mode ?? 'w';
  late FreeMotion? motion = e == null || !e!.animated ? null : widget.copy ? FreeMotion.copyOf(e!.motion) : e!.own;
  bool dirty = false;

  @override
  void dispose() {
    for (final c in [name, setup, ...cues, ...mistakes]) {
      c.dispose();
    }
    super.dispose();
  }

  void touch(VoidCallback f) => setState(() {
        f();
        dirty = true;
      });

  List<String> _texts(List<TextEditingController> l) => [for (final c in l) if (c.text.trim().isNotEmpty) c.text.trim()];

  void save() {
    final s = StoreScope.read(context);
    final x = Exercise(
        id: e != null && !widget.copy ? e!.id : 'c${s.newId()}', name: name.text.trim(), groups: groups.toList(), primary: groups.toList(), mode: mode,
        setup: setup.text.trim(), cues: _texts(cues), mistakes: _texts(mistakes), equipment: gear.toList(), own: motion, custom: true);
    s.saveCustom(x);
    Navigator.pop(context, x);
  }

  Future<void> animate() async {
    final r = await Navigator.of(context).push<FreeMotion>(MaterialPageRoute(builder: (_) => Animator(start: motion, groups: groups.toList())));
    if (r != null && mounted) touch(() => motion = r);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.c, editing = e != null && !widget.copy;
    Widget h(String t, [String? sub]) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: context.t.headlineSmall?.copyWith(fontSize: 20)),
          if (sub != null) Text(sub, style: context.t.bodySmall),
        ]));
    List<Widget> lines(String add, List<TextEditingController> l, IconData icon, Color col) => [
          for (final c in l)
            Padding(
              key: ObjectKey(c),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Icon(icon, color: col, size: 20),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: c, textCapitalization: TextCapitalization.sentences, minLines: 1, maxLines: 3, onChanged: (_) => dirty = true)),
                IconButton(tooltip: 'Remove', onPressed: () => touch(() => l.remove(c)), icon: const Icon(Icons.close)),
              ]),
            ),
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: () => touch(() => l.add(TextEditingController())), icon: const Icon(Icons.add), label: Text(add))),
        ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (!dirty || await confirm(context, 'Leave without saving?', 'Your changes to this exercise will be lost.', 'Leave', danger: true)) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(editing ? 'Edit exercise' : 'New exercise'), actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete exercise', icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await deleteCustom(context, e!) && context.mounted) Navigator.pop(context, null);
                }),
          Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(72, 46)), onPressed: name.text.trim().isEmpty ? null : save, child: const Text('Save'))),
        ]),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
            TextField(controller: name, autofocus: e == null && widget.name.isEmpty, textCapitalization: TextCapitalization.sentences, onChanged: (_) => touch(() {}), decoration: const InputDecoration(labelText: 'Name')),
            h('Animation', 'Drag a figure into poses and the app moves between them.'),
            if (motion != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                    height: 240,
                    child: FigureStage(
                        child: FigureView(Exercise(id: 'preview', name: name.text, groups: groups.toList(), own: motion), key: ObjectKey(motion), interactive: true))),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: FilledButton.tonal(onPressed: animate, child: const Text('Edit animation'))),
                const SizedBox(width: 10),
                OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: p.red),
                    onPressed: () {
                      final old = motion;
                      touch(() => motion = null);
                      undoBar(context, 'Animation removed.', () => touch(() => motion = old));
                    },
                    child: const Text('Remove')),
              ]),
            ] else
              OutlinedButton.icon(onPressed: animate, icon: const Icon(Icons.accessibility_new), label: const Text('Animate it')),
            h('Count it in'),
            SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 'w', label: Text('Weight')), ButtonSegment(value: 'r', label: Text('Reps')), ButtonSegment(value: 't', label: Text('Seconds'))],
                selected: {mode}, onSelectionChanged: (v) => touch(() => mode = v.first)),
            h('Muscles it works'),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final g in muscleGroups) FilterChip(label: Text(g), selected: groups.contains(g), onSelected: (v) => touch(() => v ? groups.add(g) : groups.remove(g))),
            ]),
            h('What you need'),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final g in equipmentNames.entries) FilterChip(label: Text(g.value), selected: gear.contains(g.key), onSelected: (v) => touch(() => v ? gear.add(g.key) : gear.remove(g.key))),
            ]),
            h('Set up'),
            TextField(
                controller: setup, textCapitalization: TextCapitalization.sentences, minLines: 2, maxLines: 8, onChanged: (_) => dirty = true,
                decoration: const InputDecoration(hintText: 'How to get into position')),
            h('Do'),
            ...lines('Add a tip', cues, Icons.check, p.green),
            h('Avoid'),
            ...lines('Add a mistake', mistakes, Icons.close, p.red),
          ]),
        ),
      ),
    );
  }
}

void undoBar(BuildContext context, String text, VoidCallback undo) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text), persist: false, duration: const Duration(seconds: 5), action: SnackBarAction(label: 'Undo', onPressed: undo)));
}

/// Asks, then deletes a user's exercise. Offers undo.
Future<bool> deleteCustom(BuildContext context, Exercise e) async {
  final s = StoreScope.read(context), n = s.routinesWith(e.id).length;
  if (s.active?.items.any((i) => i.ex == e.id) ?? false) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Finish the workout that uses ${e.name} first.')));
    return false;
  }
  final ok = await confirm(context, 'Delete ${e.name}?',
      '${n == 0 ? '' : 'It also leaves ${plural(n, 'routine')}. '}Sets you logged stay in your history.', 'Delete', danger: true);
  if (!ok || !context.mounted) return false;
  final back = s.removeCustom(e);
  undoBar(context, '${e.name} deleted.', back);
  return true;
}
