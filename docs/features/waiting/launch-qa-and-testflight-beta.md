# Launch QA and TestFlight Beta

## Goal

Ship a release that is verified on real devices and validated by real quitters before public launch.

## Green CI

- One UI test currently fails: `testPlanEditingAddsRuleReasonAndActivity`. Triage whether it is a flake or a real regression from the recent plan/taper changes, and get the suite green.
- Keep the unit suites (persistence, store behavior, models/planner) and the proxy tests passing as a release gate.

## Device and OS Matrix

- The deployment target is iOS 15. Verify the app actually launches and behaves on an iOS 15 device, since it is built against a much newer SDK.
- Test on a range of real iPhone sizes; include iPad only if iPad stays supported (see `ipad-experience`).

## TestFlight Beta

- Run an external TestFlight beta with real users who are trying to quit.
- The background-timer fix for craving mode especially needs real-world validation (phone locked during a 10-minute craving).
- Collect feedback on the coach, slip recovery, and notification timing.

## Acceptance Criteria

- The full test suite is green in CI.
- The app is verified on the minimum supported OS and a representative device set.
- A TestFlight beta cycle is completed and feedback triaged before submission.
