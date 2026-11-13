# Guided craving actions

Craving mode focuses on the action, using rounded type and the existing cream, peach, and cocoa palette. The breathing bloom uses the existing sage accent, with stronger opacity in dark mode. Teo, his speech bubbles, and mascot-specific copy are removed from the rescue and outcome screens. Home and the shared mascot rig are unchanged.

## Interaction

- Breathe, Sip water, Move, and Ground are visible choices at the top of rescue. They work without a populated replacement-activity library. More ideas retains coffee, work-stress, and social-context routines and the user's enabled replacement activities.
- Breathing opens directly on its guide. A native SwiftUI bloom expands during the existing four-second inhale and contracts during the four-second exhale. The words and bloom follow the same phase. Start, pause, resume, and reset control the session; there are no looping video assets. Reduce Motion keeps the bloom still and updates the words.
- The numbered preparation/practice/check banners are removed. Context routines still offer useful preparation, but quick actions start directly. The user chooses when to check the urge.
- Water has a three-sip control. Taps acknowledge sips; they do not verify drinking or establish a health outcome. Movement gives a smoke-free walking prompt. Grounding offers one observation at a time: see, feel, then hear. Finishing observations opens an urge check, never a smoking outcome.
- Easier returns to the current activity. Same opens the action choices. Stronger offers the system share sheet with an editable support request. Sharing never sends automatically.
- Switching actions keeps the ten-minute timer, including an explicit pause. Returning to breathing starts its visual cycle from the beginning without resetting that timer. Switching from another exercise to breathing brings the guide into view.
- Smoking outcomes remain explicit. Existing recovery/slip save screens, draft retention on save failure, and session-local trigger selection remain. Choosing an activity is separate from reporting what helped.

## Free craving support

The free entry now opens a full-screen exercise in the same visual language: cream background, round action choices, cocoa controls, and the shared sage breathing bloom. Breathe and Sip water replace the numbered instruction cards. Teo is absent in both tiers. The free breathing cue uses the same four-second inhale/exhale phase as the full rescue.

The free pause remains one minute, with start, pause, resume, completion, and repeat controls. Elapsed time comes from the clock, so backgrounding the app does not lose time; explicitly pausing freezes it. Switching between breathing and water preserves the pause. This session is temporary and does not log a smoking outcome. Reduce Motion keeps the bloom still while the words change.

Check-in and the existing quitline link remain available below the exercise. Premium details are disclosed under “More guided support”; the full ten-minute rescue and personalized features retain their existing subscription gate. The shared bloom is reused without video assets or new dependencies.

Free-route UI checks cover the full one-minute cycle, pause/resume, switching actions, background return, repeat, dismissal, check-in, the optional paywall, and the largest accessibility text size. Light and dark simulator captures were reviewed. No phone call was placed during testing.

## Data and limits

Context selection uses the existing trigger fields. Urge feedback is saved as text in the reflection note on recovery, slip, or dismissal. The latest answer per routine is retained within a session; this is not an ordered treatment history or a causal effectiveness metric. No schema migration is needed.

Sip counts, grounding position, and visual breathing phase are transient. A successful save ends the session; errors retain the draft. This design is a product hypothesis, not evidence of cessation efficacy.

## Design references

The visual breathing cue follows the expand/contract pattern described by [Apple Mindfulness](https://support.apple.com/en-mide/guide/watch/apd371dfe3d7/watchos) and [Calm's breathing exercises](https://support.calm.com/hc/en-us/articles/360000069973-Calm-Breathing-Exercises-How-to-Adjust-Speed-Timers-Haptics-Vibrations). The bloom and action composition are TeoPateo's own design. The Appllama reference connector was unavailable.

Water, movement, breathing, and changing activities are also among the general coping ideas in [Smokefree's craving guidance](https://smokefree.gov/challenges-when-quitting/cravings-triggers/how-manage-cravings). The UI makes no guarantee that a particular action will reduce an urge.

## Verification

The native build and seven distinct focused tests pass across the verification runs: breathing-cycle math, pause accounting, breathing and custom-activity switching, the coffee save/history flow, alternatives and support-sheet cancellation, all four visible actions with grounding feedback, and the largest accessibility text size. Dark-mode runs also verify the breathing and alternative-action paths. Reduce Motion was enabled in the simulator; the static bloom retained changing inhale/exhale instructions. Simulator settings were restored afterward.

Light and dark screenshots were inspected. Recorded simulator flows were sampled around transitions; the checks exposed a scroll-position problem when switching to breathing and oversized button-label layout, which were corrected. No new video assets or dependencies were added.

Physical-device performance, a complete VoiceOver walkthrough, an iOS 15 runtime, iPad layout for this revision, uninterrupted full-speed video playback, and cessation effectiveness were not verified.
