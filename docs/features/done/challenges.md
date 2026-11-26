# Challenges

Source: the approved "TeoPateo Progress Mode" design, row 2 (Pick, Details, In progress, Complete, Not this time).

## What changes

- Progress gets a **Challenges** row under Badges. It's Premium, behind the same paywall as Your patterns (open decision 2 on the canvas).
- One challenge at a time, opt-in. The row opens the running challenge, a result not seen yet, or the picker.
- Counted automatically from check-ins, cravings and slips. Nothing to tick off.
- Unfinished means "not this time." No penalty; try again any time. Runs and milestones never change because of a challenge.

## Challenges

| Challenge | Length | Goal | Counts |
|---|---|---|---|
| *Trigger* without a cigarette | 7 days | 5 | A smoke-free check-in on a day with no slip or smoked craving |
| Get through *peak hour* | 4 days | 3 | Same as above |
| Smoke-free weekend | Sat–Sun | 2 | Same as above; starts on the next Saturday |
| Evening check-ins | 7 days | 6 | Any check-in |
| Stay the full 10 minutes | 7 days | 3 | A handled craving whose timer ran the full 10 minutes |
| 3 new activities | 7 days | 3 | A handled craving with an activity not used before the challenge |

- The picker leads with the user's triggers from their last 50 cravings (plan triggers when nothing is logged), as chips, most common first. The peak-hour tile shows when one hour has at least 2 cravings.
- A challenge completes as soon as the goal is reached. It ends as "not this time" when the last day passes, when the goal is out of reach, or when the user leaves it (with a confirmation).
- Length and goal are saved with each challenge, so later tuning never changes an old one.

## Reminder

One reminder at the evening check-in time, the evening before the last day. It is only scheduled while evening check-in reminders are on.

## Built

- `ChallengeEngine` (pure rules, suggestions and copy) and `ChallengeViews` (screens).
- Saved in the `challenges` table (migration v13) and in backups.
- The store settles the running challenge after each save and when Challenges opens.

## Not in this pass

- "4 of 5 work days" for work stress: every trigger challenge is 5 of 7 days.
- No full-screen moment when a challenge completes; the result shows the next time Challenges opens.
