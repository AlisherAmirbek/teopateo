# Progress tab: runs, records, milestones, badges

Source: the approved "TeoPateo Progress Mode" design, row 1 (Progress tab, Runs, Personal records, Milestones, Milestone detail, Milestone earned, Badges, run hero states, free tier).

## What changes

- The Insights tab becomes **Progress**. Its root is free for everyone. Patterns and "One thing to try" stay one tap deeper and stay Premium. History stays in the navigation bar.
- Runs, records and milestone progress are calculated from existing logs. Earned milestones are the only new storage.
- Milestones are saved with the date they were earned, so deleting a log never takes one away.
- Each milestone earns a costume badge for Teo. Earned moments: the badge, one success haptic, no confetti or sound. This supersedes the "no badges" line in `docs/features/done/minimalist-ui-and-experience-refinement.md`, at the user's request.

## Rules

**Smoke-free run**
- A smoking day is a day with a smoked check-in, a slip, or a craving that ended in smoking.
- The first run starts on the first smoke-free check-in. After a smoking day, the next run starts the next day.
- Missing a check-in never breaks a run. A run counts calendar days, today included.
- A slip ends the run, not progress: total smoke-free days never reset.
- Taper mode before the quit date shows the on-plan run: check-in days in a row within the daily target.

**Rescue run**: handled cravings in a row since the last craving that ended in smoking. Dismissed sessions are ignored.

**Records**
- Cravings handled in a row, and longest smoke-free run, shown as best vs now.
- Calm stretch: the longest gap between two cravings.
- Calmest week: the fewest cravings in a finished week with at least 3 check-ins.
- Best week saved: the most money saved in one week.
- Recently broken: the last three times a record was beaten.

**Milestones**
- Smoke-free days (total): 1, 3, 7, 14, 21, 30, 60, 90, 365.
- Cravings handled (total): 1, 10, 25, 50, 100.
- Money saved: $50, $250, $500.
- Practice and recovery: quit plan made, first reason of your own, 7 check-ins, back after a slip, 10 rescue timers, 5 activities tried.
- Triggers: 5 handled cravings with the same trigger, for triggers in your plan that have a badge.
- New milestones are evaluated after each save. One that crosses on a save shows the full-screen earned moment. Milestones found in older history on first launch are saved quietly.

## Badges

Teo costume art from `images/Glossy`, all cropped to one shared frame so Teo is the same size in each (the after-meals chef uses `teo-3d-chef-v8`). Badges without art yet use plain Teo until the art is drawn: cravings 10, 25, 50; first reason; 7 check-ins; 10 rescue timers.

## Not in this pass

- Challenges (row 2), next.
- A user-set savings goal amount: there is no amount stored, so money milestones use fixed tiers.
- Share renders text only.

## Built

- `ProgressEngine` (pure calculations) and `ProgressViews` (screens); earned milestones live in the `earned_milestones` table (migration v12) and in backups.
- The plan and first-reason badges from onboarding are saved quietly so the earned moment never covers the tutorial.
- The earned moment waits until onboarding, craving mode, the free rescue and the paywall are closed. UI tests launch with `-teopateo-ui-quiet-milestones` so it never blocks them.
- "How you got here" shows only for tiered milestones (days, cravings, money).
