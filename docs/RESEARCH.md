Gym App: Research Summary (Stage 1)
Product decisions (from user)

* Android app. No sign-in; all data on the device.
* Users can build their own plan, or take a ready-made plan generated from weight, height, age, sex, goal, level, equipment and days.
* Exercise demos: animated 3D stick figures, the same movement shown from the front, side and 45° angles.
* Framework: pending user choice (Capacitor recommended; Flutter / React Native are the alternatives).

Features (competitor scan: Hevy, Strong, JEFIT, Fitbod, NTC, StrongLifts, Boostcamp)
MUST:

* Fast logger: previous session's numbers pre-filled, one-tap set done, add/remove sets.
* Auto rest timer: starts on set done, notification and vibration with the screen locked.
* Unlimited routines, history, custom exercises.
* Exercise library: search, filter by muscle and equipment, animated demo, cues.
* Auto PRs (heaviest, estimated 1RM, volume) with a chart per exercise.
* Onboarding: generate a plan and preview it, then start.
* Backup/restore to a JSON file. Critical with no accounts.

SHOULD:

* Plate and warm-up calculators.
* Supersets.
* Optional RIR.
* Notes.
* Body weight and measurement charts.
* Auto progression.
* Swap an exercise for an alternative.
* Streak / calendar.

LATER:

* Muscle heat-map.
* Wear OS.
* Widgets.
* Cloud backup.

UX rules:

1. Pre-fill last time's numbers.
2. Ticking a set starts the timer.
3. Screen stays on during a workout; autosave every change.
4. 48dp targets and ± steppers.
5. At most 2 taps from launch to the first set.
6. Advanced fields hidden by default.
7. Show a plan preview after onboarding; everything editable.
8. Demo one tap away inside the logger.

Avoid:

* Paywalls on basics, ads, account lock-in, data loss.
* Unreliable timers, buggy progression, cluttered navigation.

Onboarding questions:

1. Goal.
2. Experience (never / <6 mo / 6–24 mo / 2y+ / returning after a break).
3. Days per week (2–6).
4. Session length (20/30/45/60).
5. Equipment.
6. Sex, age, height, weight, optional waist.
7. Injuries / areas to avoid.
8. Units. Plus PAR-Q+ health screen.

Science rules (plan generator)
Calories:

* BMR (Mifflin-St Jeor) = 10kg + 6.25cm − 5age + 5 (male) / −161 (female).
* TDEE = BMR × 1.2 / 1.375 / 1.55 / 1.725 / 1.9.
* Fat loss: TDEE −20% (max −750). Recomp: TDEE −0 to 10%. Gain: +10–15% (beginner), +5–10% (intermediate). Fitness: maintenance.
* Floors: 1200 kcal (female) / 1500 kcal (male), never below BMR. Deficit max 1000.
* BMI <18.5: no fat-loss goal.

Macros:

* Protein: 1.6 g/kg (gain, recomp, maintenance); 1.8–2.2 g/kg (fat loss).
* BMI ≥30: use adjusted weight = (current + weight at BMI 25) / 2.
* Fat: ≥20% kcal and ≥0.6 g/kg. Carbs: the rest.
* Fibre: 14 g per 1000 kcal (min 25 g).
* Water: about 35 ml/kg, plus 0.5–1 L per training hour.

Volume (hard sets per muscle per week):

* New or returning: 4–8.
* Beginner: 8–12.
* Intermediate: 10–20.
* Train each muscle ≥2×/week; ≤10 sets per muscle per session.

Reps and effort:

* Reps: compounds 6–12 (strength 3–6); isolation 10–20; novices 8–15.
* RIR: new 3–4; beginner 2–3; intermediate 1–2. No failure on barbell squat or deadlift.
* Rest: compounds 2–3 min; isolation 60–90 s. Supersets for 20–30 min sessions.

Sets per session by length: 20 min ≈ 6–8; 30 min ≈ 9–12; 45 min ≈ 14–16; 60 min ≈ 18–22.
Splits by days per week:

* 2: Full-body A/B.
* 3: Full-body A/B/A.
* 4: Upper/Lower ×2.
* 5: Upper/Lower + Full body.
* 6: Push/Pull/Legs ×2 (best for intermediates; newer lifters who choose 5 or 6 days get shorter sessions).

Progression:

* Double progression within the rep range; when the top of the range is hit on all sets, add load.
* Increments: barbell lower body +5 kg (+2.5 kg intermediate); barbell upper body +2.5 kg; dumbbells next size up; bodyweight: reps → tempo → harder variation.
* Deload: every 8–10 weeks (beginner) / 4–6 weeks (intermediate). Halve the sets, 4+ RIR.
* Stall for 3 sessions: −10% load.
* Returning after a break: wk1 50% volume at 60–70% load; wk2 70%; wk3 85%; wk4 normal. Break >6 months: use the beginner plan.

Cardio: 150–300 min/week moderate activity; steps 7–10k/day (6–8k if age 60+).
Monitoring:

* Weigh 3–7 mornings a week and use the weekly average. Waist every 2 weeks. Wait 2–3 weeks before adjusting.
* Fat loss slower than 0.25%/week → −150–200 kcal or +2000 steps.
* Fat loss faster than 1%/week → +150–200 kcal.
* Gain slower than 0.1%/week → +100–150 kcal.
* Gain faster than 0.5%/week → −100–150 kcal.
* Diet break after 8–12 weeks. Recalculate TDEE every 5 kg of change.

Safety:

* PAR-Q+ 7 questions (heart condition or high blood pressure, chest pain, dizziness/fainting, chronic condition, medication, bone or joint problem, doctor says supervised only). Any "yes" → advise a doctor and a low-intensity plan.
* Also flag pregnancy, under 18, 70+ and inactive, diabetes, kidney disease, eating disorder.
* Stop-exercise red flags: chest pain, unusual breathlessness, palpitations, fainting, sharp joint pain, dark urine.
* BMI bands: <18.5 / 18.5–24.9 / 25–29.9 / 30+ / 40+ (medical supervision).
* Waist-to-height ratio: <0.5 healthy / 0.5–0.59 increased risk / ≥0.6 high risk.

Exercise library (48 exercises, form spec with keyframe joint angles)
Lower body:

* Bodyweight squat, goblet squat, back squat
* Romanian deadlift (RDL), deadlift
* Hip thrust, glute bridge
* Reverse lunge, walking lunge, Bulgarian split squat, step-up
* Leg press, leg extension, leg curl, calf raise

Push:

* Push-up, knee/incline push-up
* DB bench press, barbell bench press, floor press, incline DB press
* Fly, chest dip, bench dip
* DB shoulder press, overhead barbell press
* Lateral raise, rear delt fly

Pull:

* One-arm row, barbell row, cable row
* Pulldown, pull-up, inverted row, face pull

Arms:

* Curl, hammer curl
* Overhead triceps extension, pushdown

Core:

* Plank, side plank
* Dead bug, bird dog
* Crunch, hanging knee raise

Conditioning:

* Mountain climber, farmer carry, jumping jack

Per exercise:

* equipment, primary and secondary muscles
* keyframes with angles (hip, knee, ankle, trunk, shoulder flexion and abduction, elbow), stance and grip
* tempo, 3–4 cues, 2–3 mistakes, regression and progression

Sources: ACE, ExRx, NASM, NSCA.
