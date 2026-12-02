import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/planner.dart';
import '../data/store.dart';
import 'home.dart';
import 'onboarding.dart';
import 'privacy.dart';
import 'theme.dart';
import 'tour.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), p = s.profile!;
    final planned = s.week.isNotEmpty;
    final n = nutrition(p);
    Widget h(String t) => Padding(padding: const EdgeInsets.only(top: 28, bottom: 8), child: Text(t, style: context.t.headlineSmall));
    Widget row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(a, style: context.t.bodyLarge)), Text(b, style: ar(16, 680, tab: true, color: context.c.ink))]));
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
      Text('You', style: context.t.displaySmall?.copyWith(fontSize: 26)),
      const SizedBox(height: 16),
      FilledButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Onboarding(existing: p))),
          child: Text(planned ? 'Change my plan' : 'Build a plan for me')),
      const SizedBox(height: 6),
      Text('Routines you made yourself are kept.', style: context.t.bodySmall),
      const SizedBox(height: 8),
      OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen())), icon: const Icon(Icons.menu_book_outlined), label: const Text('How Fulcrum works')),
      if (planned) ...[
        h('Daily targets'),
        row('Calories', '${(n.kcal / 10).round() * 10} kcal'),
        row('Protein', '${n.protein.round()} g'),
        row('Carbs', '${n.carbs.round()} g'),
        row('Fat', '${n.fat.round()} g'),
        row('Fibre', '${n.fibre.round()} g'),
        row('Water', '${n.water.toStringAsFixed(1)} L'),
        row('Steps', p.age >= 60 ? '6,000 to 8,000' : '7,000 to 10,000'),
        row('BMI', '${p.bmi.toStringAsFixed(1)}, ${bmiBand(p.bmi).split(':').first.toLowerCase()}'),
        if (p.waist != null) row('Waist to height', '${(p.waist! / p.cm).toStringAsFixed(2)}, ${p.waist! / p.cm < .5 ? 'healthy' : p.waist! / p.cm < .6 ? 'increased risk' : 'high risk'}'),
        const SizedBox(height: 4),
        Text('Add 0.5 to 1 L of water per training hour. Aim for 150 to 300 minutes of moderate cardio a week. These are estimates, not medical advice.', style: context.t.bodySmall),
      ],
      h('Preferences'),
      SegmentedButton<bool>(
          showSelectedIcon: false, segments: const [ButtonSegment(value: false, label: Text('Kilograms')), ButtonSegment(value: true, label: Text('Pounds'))],
          selected: {p.lb},
          onSelectionChanged: (v) {
            p.lb = v.first;
            s.touch();
          }),
      const SizedBox(height: 10),
      SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: 'system', label: Text('Auto')), ButtonSegment(value: 'light', label: Text('Light')), ButtonSegment(value: 'dark', label: Text('Dark'))],
          selected: {s.theme},
          onSelectionChanged: (v) {
            s.theme = v.first;
            s.touch();
          }),
      SwitchListTile(
          contentPadding: EdgeInsets.zero, title: Text('Log reps left in the tank', style: context.t.titleSmall), value: s.showRir,
          onChanged: (v) {
            s.showRir = v;
            s.touch();
          }),
      FutureBuilder<bool>(
        future: s.rest.canBeExact(),
        builder: (c, x) => x.data == false
            ? ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Allow on-time rest alerts', style: context.t.titleSmall),
                subtitle: Text('Without this, Android may delay the alert while the screen is off.', style: context.t.bodySmall),
                trailing: TextButton(onPressed: s.rest.askExact, child: const Text('Allow')))
            : const SizedBox.shrink(),
      ),
      h('Backup'),
      Text('Everything is stored on this phone only. Save a backup file before you switch phones.', style: context.t.bodyMedium),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => _export(context, s), child: const Text('Save backup'))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton(onPressed: () => _import(context, s), child: const Text('Restore'))),
      ]),
      if (s.loadFailed)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Your saved data could not be read at the last start. The damaged file was kept, and an older copy was used if there was one.', style: context.t.bodyMedium)),
      h('About'),
      Text('Fulcrum has no account, no ads and no tracking. Form guidance follows ACE, ExRx, NASM and NSCA.', style: context.t.bodyMedium),
      const SizedBox(height: 8),
      Text('Fulcrum is not a medical device. It does not diagnose, treat, cure or prevent any condition. Ask a doctor before you start if you are unsure.', style: context.t.bodyMedium),
      const SizedBox(height: 8),
      Text('Stop and get help if you feel chest pain, unusual breathlessness, palpitations, faintness or sharp joint pain, or notice dark urine.', style: context.t.bodySmall),
      const SizedBox(height: 8),
      ListTile(
          contentPadding: EdgeInsets.zero, title: Text('Privacy policy', style: context.t.titleSmall), trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyScreen()))),
      ListTile(
          contentPadding: EdgeInsets.zero, title: Text('Licences', style: context.t.titleSmall), trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(context: context, applicationName: 'Fulcrum')),
      const SizedBox(height: 12),
      OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: context.c.red),
          onPressed: () async {
            if (await confirm(context, 'Delete all your data?', 'Your plan, workouts, body entries and own exercises are removed from this phone. This cannot be undone. Save a backup first if you may want them.', 'Delete all', danger: true)) {
              await s.eraseAll();
            }
          },
          child: const Text('Delete all my data')),
    ]);
  }

  Future<void> _export(BuildContext context, Store s) async {
    final m = ScaffoldMessenger.of(context);
    try {
      final d = DateTime.now();
      final name = 'fulcrum-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json';
      final f = File('${(await getTemporaryDirectory()).path}/$name');
      await f.writeAsString(const JsonEncoder.withIndent(' ').convert(s.toJson()));
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/json')]));
    } catch (e) {
      m.showSnackBar(const SnackBar(content: Text('The backup could not be saved. Check free space and try again.')));
    }
  }

  Future<void> _import(BuildContext context, Store s) async {
    final m = ScaffoldMessenger.of(context);
    try {
      final f = await FilePicker.pickFile();
      if (f == null) return;
      final j = jsonDecode(utf8.decode(await f.readAsBytes())) as Map<String, dynamic>;
      if (!context.mounted) return;
      if (!await confirm(context, 'Restore this backup?', 'It replaces everything in the app now.', 'Restore', danger: true)) return;
      s.apply(j);
      s.touch();
      m.showSnackBar(const SnackBar(content: Text('Backup restored.')));
    } on FormatException catch (e) {
      m.showSnackBar(SnackBar(content: Text(e.message.startsWith('This') ? e.message : 'That file is not a Fulcrum backup.')));
    } catch (_) {
      m.showSnackBar(const SnackBar(content: Text('That file is not a Fulcrum backup.')));
    }
  }
}
