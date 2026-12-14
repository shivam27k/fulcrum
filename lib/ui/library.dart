import 'package:flutter/material.dart';
import '../data/catalog.dart';
import '../data/store.dart';
import 'custom_edit.dart';
import 'figure.dart';
import 'progress.dart';
import 'theme.dart';

/// Exercise list. With [onPick] it acts as a picker.
class Library extends StatefulWidget {
  final ValueChanged<Exercise>? onPick;
  final String? pattern; // show alternatives first when swapping
  final bool animatedOnly;
  final String? title;
  const Library({super.key, this.onPick, this.pattern, this.animatedOnly = false, this.title});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  String q = '', group = '';
  bool mine = false, own = false;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final has = s.profile?.equipment ?? {};
    final list = s.all
        .where((e) =>
            (q.isEmpty || e.name.toLowerCase().contains(q) || e.groups.any((g) => g.toLowerCase().contains(q)) || e.equipmentLabel.toLowerCase().contains(q)) &&
            (group.isEmpty || e.groups.contains(group)) &&
            (!mine || e.equipment.every(has.contains)) &&
            (!own || e.custom) &&
            (!widget.animatedOnly || e.animated))
        .toList();
    if (widget.pattern != null) {
      list.sort((a, b) => (a.pattern == widget.pattern ? 0 : 1) - (b.pattern == widget.pattern ? 0 : 1));
    }
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(widget.title ?? (widget.onPick == null ? 'Exercises' : 'Pick an exercise'), style: context.t.displaySmall?.copyWith(fontSize: 26))),
              if (!widget.animatedOnly) TextButton.icon(onPressed: () => _create(context), icon: const Icon(Icons.add), label: const Text('Custom')),
            ]),
            const SizedBox(height: 8),
            TextField(
                onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name, muscle or equipment')),
          ]),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 64,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), children: [
            FilterChip(label: const Text('My equipment'), selected: mine, onSelected: (v) => setState(() => mine = v)),
            if (s.all.any((e) => e.custom)) ...[
              const SizedBox(width: 8),
              FilterChip(label: const Text('Made by me'), selected: own, onSelected: (v) => setState(() => own = v)),
            ],
            for (final g in muscleGroups) ...[
              const SizedBox(width: 8),
              ChoiceChip(label: Text(g), selected: group == g, onSelected: (v) => setState(() => group = v ? g : '')),
            ]
          ]),
        ),
      ),
      if (list.isEmpty)
        SliverToBoxAdapter(
            child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Text(q.isEmpty ? 'Nothing matches these filters.' : 'No exercise called “$q” yet.', textAlign: TextAlign.center, style: context.t.bodyLarge),
                  if (q.isNotEmpty && !widget.animatedOnly) ...[
                    const SizedBox(height: 12),
                    FilledButton(onPressed: () => _create(context, '${q[0].toUpperCase()}${q.substring(1)}'), child: const Text('Add it yourself')),
                  ],
                ]))),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        sliver: SliverList.builder(
          itemCount: list.length,
          itemBuilder: (_, i) {
            final e = list[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: p.surface, borderRadius: BorderRadius.circular(14), clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onLongPress: e.custom && widget.onPick == null ? () => deleteCustom(context, e) : null,
                  onTap: () => widget.onPick != null ? widget.onPick!(e) : showExercise(context, e),
                  child: Row(children: [
                    SizedBox(width: 92, height: 92, child: e.animated ? StillFigure(e) : Icon(Icons.edit_note, size: 36, color: p.soft)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.name, style: context.t.titleMedium),
                          const SizedBox(height: 3),
                          if (e.groups.isNotEmpty) Text(e.groups.join(', '), style: context.t.bodySmall),
                          Text(e.custom ? 'Made by you' : e.equipmentLabel, style: context.t.bodySmall),
                        ]),
                      ),
                    ),
                    if (widget.onPick != null)
                      IconButton(tooltip: 'See how', onPressed: () => showExercise(context, e), icon: const Icon(Icons.play_circle_outline))
                    else
                      const SizedBox(width: 16),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Future<void> _create(BuildContext context, [String name = '']) async {
    final e = await Navigator.of(context).push<Exercise>(MaterialPageRoute(builder: (_) => CustomEdit(name: name)));
    if (e != null) widget.onPick?.call(e);
  }
}

class StillFigure extends StatelessWidget {
  final Exercise e;
  const StillFigure(this.e, {super.key});
  @override
  Widget build(BuildContext context) => StillMotion(e.motion, zones: e.zones);
}

void showExercise(BuildContext context, Exercise e) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExerciseScreen(e)));

class ExerciseScreen extends StatefulWidget {
  final Exercise e;
  const ExerciseScreen(this.e, {super.key});
  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  String view = '45°';
  bool play = true;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = context.c;
    final e = s.ex(widget.e.id) ?? widget.e;
    Widget h(String t) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 8), child: Text(t, style: context.t.headlineSmall?.copyWith(fontSize: 20)));
    Widget line(IconData i, Color c, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(i, size: 20, color: c)),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: context.t.bodyLarge)),
        ]));
    return Scaffold(
      appBar: AppBar(title: Text(e.name), actions: [
        if (e.custom && !e.removed) ...[
          IconButton(
              tooltip: 'Edit exercise', icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomEdit(from: e)))),
          IconButton(
              tooltip: 'Delete exercise', icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await deleteCustom(context, e) && context.mounted) Navigator.pop(context);
              }),
        ] else if (!e.custom)
          IconButton(
              tooltip: 'Make my own version', icon: const Icon(Icons.copy_outlined),
              onPressed: () async {
                final x = await Navigator.of(context).push<Exercise>(MaterialPageRoute(builder: (_) => CustomEdit(from: e, copy: true)));
                if (x != null && context.mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ExerciseScreen(x)));
              }),
      ]),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          if (e.animated) ...[
            Container(
              height: 330, clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(24)),
              child: Stack(children: [
                Positioned.fill(child: FigureStage(child: FigureView(e, yaw: viewYaws[view]!, interactive: true, playing: play))),
                Positioned(
                    right: 8, bottom: 8,
                    child: IconButton.filledTonal(tooltip: play ? 'Pause' : 'Play', onPressed: () => setState(() => play = !play), icon: Icon(play ? Icons.pause : Icons.play_arrow))),
              ]),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
                showSelectedIcon: false, segments: [for (final v in viewYaws.keys) ButtonSegment(value: v, label: Text(v))],
                selected: {view}, onSelectionChanged: (v) => setState(() => view = v.first)),
            const SizedBox(height: 8),
            Text('Drag the figure to turn it. Red-orange shows the muscles that work most.', style: context.t.bodySmall),
            const SizedBox(height: 16),
          ],
          if (e.custom && !e.animated)
            Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomEdit(from: e))), icon: const Icon(Icons.accessibility_new), label: const Text('Add details or an animation'))),
          if (e.primary.isNotEmpty) Text('Works ${e.primary.join(', ')}${e.secondary.isEmpty ? '' : ', with help from ${e.secondary.join(', ')}'}.', style: context.t.bodyLarge),
          if (!e.custom || e.equipment.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Needs: ${e.equipmentLabel.toLowerCase()}', style: context.t.bodyMedium),
          ],
          if (e.custom && e.setup.isNotEmpty) ...[h('Set up'), Text(e.setup, style: context.t.bodyLarge)],
          if (!e.custom && plainSetup(e.setup).isNotEmpty) ...[h('Set up'), Text(plainSetup(e.setup), style: context.t.bodyLarge)],
          if (e.cues.isNotEmpty) h('Do'),
          for (final c in e.cues) line(Icons.check, p.green, c),
          if (e.mistakes.isNotEmpty) h('Avoid'),
          for (final m in e.mistakes) line(Icons.close, p.red, m),
          if (e.tempo.isNotEmpty) ...[h('Pace'), Text(_tempo(e.tempo), style: context.t.bodyLarge)],
          if (e.easier.isNotEmpty || e.harder.isNotEmpty) h('Adjust it'),
          if (e.easier.isNotEmpty) line(Icons.remove_circle_outline, p.soft, 'Easier: ${e.easier}'),
          if (e.harder.isNotEmpty) line(Icons.add_circle_outline, p.soft, 'Harder: ${e.harder}'),
          h('Your history'),
          ExerciseHistory(e),
        ]),
      ),
    );
  }


  String _tempo(String t) {
    final m = RegExp(r'^(\d)-(\d)-(\d)-(\d)$').firstMatch(t);
    if (m == null) return plainSetup(t);
    final parts = ['Lower for ${m[1]} s', if (m[2] != '0') 'pause ${m[2]} s', 'lift for ${m[3]} s', if (m[4] != '0') 'hold ${m[4]} s'];
    return '${parts.join(', ')}.';
  }
}

/// Turns spec shorthand (HW, SW, joint codes) into plain words.
String plainSetup(String s) {
  s = s
      .replaceAll('HW–SW', 'hip to shoulder width')
      .replaceAll('HW', 'hip width')
      .replaceAll('SW', 'shoulder width')
      .replaceAll(RegExp(r'\b(SF|SAb|E|K|H|T|A)\d+(–\d+)?°?'), '')
      .replaceAll('with feet flat', 'feet flat');
  final parts = s
      .split(';')
      .map((x) => x
          .replaceAll(RegExp(r'\(\s*\)'), '')
          .replaceAll(RegExp(r'(\s*,\s*)+'), ', ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'^[\s,]+|[\s,]+$'), ''))
      .map((x) => x == 'arms' ? '' : x)
      .where((x) => x.length > 4)
      .toList();
  s = parts.join('; ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
