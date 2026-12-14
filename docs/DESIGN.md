# Fulcrum design notes

## Colour

**Idea.** A gym's daily program card: white ground, near-black ink, and the day's job sets the colour of its band.

| Token | Light | Dark | Job |
|---|---|---|---|
| Ground | `#F5F3EF` | `#121316` | Background |
| Surface | `#FFFFFF` | `#1A1C20` | Cards and sheets |
| Ink | `#17181B` | `#ECEAE6` | Text |
| Main | `#C83413` | `#FF8E70` | Main action, lifting days |
| Warm | `#E8431F` | `#FF6A45` | Working muscles |
| Glow | `#FFC21A` | `#FFC21A` | Plates, rest, resume, records |
| Green | `#0B7A48` | `#63D39A` | Done, walks |
| Rest | `#6A54D6` | `#6A54D6` | Band on recovery days |
| Red | `#A3123F` | `#FF8FB1` | Remove, avoid |

The bands are the same in both themes and carry white text.

**What the research supports, and what it does not**

- Neither light nor dark mode wins everywhere. NN/g reports a study with no polarity effect by day and better results for light mode at night, so the app follows the phone and lets you choose.
- WCAG AA contrast (4.5:1 for text) applies in both themes. `test/widget_test.dart` computes it for the listed pairs.
- Very saturated colour on dark can strain the eyes, so the dark theme uses lighter, softer versions.
- Evidence that a colour improves training is mixed: one study found green footage lowered perceived effort, another found higher effort in green surroundings. No colour here claims to make you train harder.
- Searches found no study of colour or contrast in gyms, and no verified brand colours for Hevy, Strong, JEFIT or Nike. Only an unofficial Fitbod palette turned up.

Sources: [NN/g on dark mode](https://www.nngroup.com/articles/dark-mode/), [Accessible dark themes](https://smashingmagazine.com/2025/04/inclusive-dark-mode-designing-accessible-dark-themes/), [Green exercise and effort, 2012](https://pubmed.ncbi.nlm.nih.gov/22857379/), [Coloured environments, 2019](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2019.00252/pdf), [Fitbod colours, unofficial](https://colorfyi.com/brands/fitbod). These were read as search summaries, not in full.

## Type

Archivo, one variable family (SIL Open Font License). Headings, days and doses use its narrow cut, like gym signage. Numbers are tabular so they do not shift.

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
