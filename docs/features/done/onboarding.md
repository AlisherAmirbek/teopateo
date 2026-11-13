# Onboarding

## Goal

Capture the user's baseline smoking context and turn it into the first version of their quit plan.

## Inputs

- Cigarettes per day.
- Main triggers.
- Quit date.
- Quit approach.
- Reasons for quitting.

## App Impact

The onboarding flow populates the quit plan, initial dashboard metrics, trigger rules, replacement activities, and primary reason.

## Implemented Scope

- First-run full-screen onboarding presentation.
- Skip-for-now path from onboarding and Today.
- Baseline cigarettes/day and pack cost capture.
- Quit date and taper/cold-turkey approach capture.
- Trigger selection from a structured catalog.
- Primary quit reason capture.
- Plan creation through `TeoPateoStore.completeOnboarding`.
- Persisted onboarding completion state.
- Tests covering completion persistence and generated plan data.

## Flow (2026-11-13 redesign)

Three chapters, each with its own scene behind Teo: you (morning), your triggers (evening), your plan (garden). Question pages share the scene stage with a speech bubble over a sheet; payoff pages between them are full-screen:

- Chapter 1: name (with the medical boundary notice), path status, cigarettes a day (slider), reason, yearly cost, before/after shift.
- Chapter 2: craving times (required), craving wave, places and people (optional), feelings (optional), "sounds like you?" swipe card (sets previous attempts), swaps (required), triggers covered by swaps.
- Chapter 3: quit day (two-week strip, another date, help me choose, already quit), approach, confidence 1–10, building, ready plan, cheer, signed pact. Confirming the pact creates the plan and opens the subscription offer.

The Breathe and Welcome screens from the draft are out of scope for now. The signature is not stored.
