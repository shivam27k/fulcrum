import 'package:flutter/material.dart';
import 'theme.dart';

/// Also published as a web page for the store: `python tool/gen_privacy.py`.
const privacyPolicy = [
  ('In short', 'Fulcrum collects nothing. It has no account, no ads and no tracking, and it does not ask for internet access. What you enter stays on your phone unless you choose to share it.'),
  ('What the app stores', 'Your answers about age, sex, height, weight, waist, goals, training and health questions; your body weight entries; and your routines, workouts, notes, exercises and animations. They are kept in the app’s private storage on your phone. The developer cannot see them.'),
  ('What it uses them for', 'To build your plan, suggest weights, work out estimates such as daily calories, and show your progress. All of this is worked out on your phone.'),
  ('Sharing', 'Nothing is sent to the developer or to anyone else. If you tap Save backup, you choose where the file goes. That copy is then under your control and under the terms of the app you send it to. The file is not encrypted, so keep it somewhere safe.'),
  ('Cloud backup', 'Fulcrum’s data is left out of Android’s cloud backup. Android may copy it directly to a new phone when you set one up.'),
  ('Permissions', 'Notifications, vibration and alarms are used only for the rest timer. Restoring a backup reads only the file you pick.'),
  ('Keeping and deleting', 'Data stays until you delete it. You can remove items one by one, use Delete all my data on the You page, or uninstall the app. Backup files you saved elsewhere have to be deleted there.'),
  ('Security', 'Android keeps the app’s storage separate from other apps. Anyone who can unlock your phone can open Fulcrum.'),
  ('Children', 'Fulcrum is not directed at children. It collects no data from anyone.'),
  ('Contact and changes', 'For privacy questions, use the developer contact on Fulcrum’s Google Play page. Changes to this policy will appear here. Last updated 2 December 2026.'),
];

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Privacy policy')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            for (final (h, b) in privacyPolicy) ...[
              Text(h, style: context.t.titleMedium),
              const SizedBox(height: 4),
              Text(b, style: context.t.bodyLarge),
              const SizedBox(height: 20),
            ],
          ]),
        ),
      );
}
