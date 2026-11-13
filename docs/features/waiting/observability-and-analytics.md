# Observability and Analytics

## Goal

Be able to see crashes and understand whether the product actually helps people quit, without compromising the app's privacy posture.

## Crash and Error Reporting

- No crash reporting exists today. Add a reporter (e.g. Sentry or Crashlytics) to catch field crashes — especially around the craving timer, coach streaming, and the persistence paths that were recently changed.
- Aggregate non-fatal persistence errors; the store already surfaces `persistenceError`, which can feed the reporter.

## Product Analytics

- Add a privacy-respecting analytics layer for the metrics that show whether the product works:
  - **Activation**: onboarding completion, first plan created.
  - **Core value**: craving sessions started vs. completed without smoking.
  - **Retention**: daily check-in rate, return after a slip.
- Avoid sending raw health content; prefer event counts and coarse properties.

## Disclosure

- Whatever is collected must be reflected in the privacy policy and App Privacy answers (see `privacy-policy-and-data-disclosure`).

## Acceptance Criteria

- Crash reporting is live in release builds with symbolication.
- A minimal funnel (activation → craving completion → retention) is visible.
- Analytics are disclosed and, where appropriate, user-controllable.
