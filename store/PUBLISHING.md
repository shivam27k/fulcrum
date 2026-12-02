# Publishing Fulcrum

Upload `Fulcrum-play.aab`. Build it again with `flutter build appbundle --release`. Raise the number after `+` in `pubspec.yaml` for every upload.

## Before you start

1. **Back up the upload key:** `android/fulcrum.jks` and `android/key.properties`. They are not in git. Accept Play App Signing when asked; a lost upload key can then be reset.
2. **Host the privacy policy** at a public web address that is not a PDF: `store/privacy-policy.html`. Play needs the link, and the app already contains the same text.
3. **Check the name.** Search Play and your country's trade mark register for "Fulcrum". This has not been checked.
4. `app.fulcrum.gym` becomes permanent at the first upload.

## In Play Console

1. Create the app: English, App, Free.
2. Store listing: text in `LISTING.md`, pictures in `graphics`.
3. App content:
   - Privacy policy: your link.
   - App access: everything is available without special access.
   - Ads: no.
   - Content rating: fitness reference app; no to violence, sex, gambling, user interaction and location sharing.
   - Target audience: 18 and over.
   - Data safety: collects no data, shares no data. Backup files go only where the user sends them.
   - Health apps declaration: choose Activity and fitness, and Nutrition and weight management (the app shows calorie targets). Not a medical device. Not clinical.
   - Government, financial and news: no.
   - Advertising ID: not used.
   - Exact alarms, if asked: user-set rest timer during a workout. The app uses `SCHEDULE_EXACT_ALARM`, which the user grants, and not the restricted `USE_EXACT_ALARM`.
4. Testing: personal accounts made after 13 November 2023 need a closed test with at least 12 testers opted in for 14 days in a row before applying for production.
5. Read the pre-launch report. It covers newer Android versions than the Android 11 phone used for testing.

## Moving from the sideloaded app

Play signs with its own key, so the copy on your phone cannot update to the Play version. Save a backup in You, uninstall, install from Play, then restore.

## Checked against

- [Target API level](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en): API 36 since 31 August 2026. The app targets 36. API 37 is announced for August 2027.
- [Sensitive permissions](https://support.google.com/googleplay/android-developer/answer/16558241)
- [Health content](https://support.google.com/googleplay/android-developer/answer/16679511?hl=en) and [health declaration](https://support.google.com/googleplay/android-developer/answer/14738291?hl=en)
- [Testing for new accounts](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- [Graphics](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en-GB)

These were read as search summaries on 2 December 2026. The Console has the final word.
