# Fulcrum design notes

## Colour

**Idea.** A pool at dusk: teal water, coral skin-warmth, a peach horizon. Each colour has one job.

| Token | Light | Dark | Job |
|---|---|---|---|
| Ground | `#E6F1EF` | `#09262C` | Background |
| Surface | `#FCFFFE` | `#10343B` | Cards and sheets |
| Ink | `#0C2E33` | `#EAF7F3` | Text |
| Main | `#0B666C` | `#82E0D1` | Main action |
| Warm | `#EE5A49` | `#FF8A75` | Working muscles |
| Glow | `#FFBE7D` | `#FFC890` | Time and records: rest, resume, loaded weight |
| Green | `#3C7417` | `#B4DF7E` | Done |
| Red | `#AF1D57` | `#FF9FBF` | Remove, avoid |
| Sky | `#BFE4DF` to `#FFE0CF` | `#123E4A` to `#5A3D4B` | The stage behind a figure |

**What the research supports, and what it does not**

- Neither light nor dark mode wins everywhere. NN/g reports a study with no polarity effect by day and better results for light mode at night, so the app follows the phone and lets you choose.
- WCAG AA contrast (4.5:1 for text) applies in both themes. `test/widget_test.dart` computes it for the listed pairs.
- Very saturated colour on dark can strain the eyes, so the dark theme uses lighter, softer versions.
- Evidence that a colour improves training is mixed: one study found green footage lowered perceived effort, another found higher effort in green surroundings. No colour here claims to make you train harder.
- Searches found no study of colour or contrast in gyms, and no verified brand colours for Hevy, Strong, JEFIT or Nike. Only an unofficial Fitbod palette turned up.

Sources: [NN/g on dark mode](https://www.nngroup.com/articles/dark-mode/), [Accessible dark themes](https://smashingmagazine.com/2025/04/inclusive-dark-mode-designing-accessible-dark-themes/), [Green exercise and effort, 2012](https://pubmed.ncbi.nlm.nih.gov/22857379/), [Coloured environments, 2019](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2019.00252/pdf), [Fitbod colours, unofficial](https://colorfyi.com/brands/fitbod). These were read as search summaries, not in full.

## Type

Archivo, one variable family (SIL Open Font License). Headings and numbers use its wide cut, like lettering cast into plates. Numbers are tabular so they do not shift.

## Logo

An F beside a fulcrum. Every slanted edge shares one slope, 5 across to 9 down. It rocks and settles on the welcome and workout-saved screens. `tool/gen_logo.py` writes the icons and store graphics; `LogoPainter` in `lib/ui/figure.dart` draws the same shape.

## Where the app departs from the spec

Contact with the floor, bench or bar wins over a listed angle.

- **RDL start:** K15 and A3 with flat feet need H12, not H0.
- **Reverse lunge:** H is derived from the planted feet.
- **Chest dip:** 20° of lean plus 40° of shoulder extension leaves the upper arm 60° from vertical, not parallel to the floor. Hands stay on the bars.
- **Inverted row:** with the body 35° from the floor, vertical arms need about SF125, not SF75. (The same rule gives SF120 for the incline press, as listed.)
- **Knee push-up** is its own exercise (the 49th), because it needs no bench. #17 is now the incline version only.
- **Weekly volume:** sets count for a muscle only when it is a primary mover. The upper limit beats the session length, so a new lifter's 60-minute session can be shorter. When time or equipment makes a target impossible, the plan preview says which muscles miss it.
- **Calorie floor:** the "never below BMR" rule wins over the 20% deficit. A sedentary person at −20% lands at 0.96 × BMR, so their deficit is smaller.
- **No calorie cut** under 18, below BMI 18.5, or with any health flag.

## Figure and performance

The body is drawn live from a joint rig. Use gradients for shading, not clips or blurs: on a Motorola One Fusion+ the clip and blur version ran at 12 frames a second and the gradient version at 60. Figures that do not move go through `StillMotion`, which draws once to an image, because Impeller keeps no raster cache.
