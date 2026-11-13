# Dynamic interactions: reference study and implementation direction

Date: 2026-11-07

The user requested a livelier native experience while retaining the warm palette and the existing Home layout. The Appllama app-design skill was read. Appllama and a browser surface were unavailable, so this study used official App Store screenshot assets and Headspace's published Ebb screen images.

## Evidence inspected

28 image panels were visually inspected: 24 depicted in-app screens, one showed a home-screen widget, and three were brand-only panels. This is not 24 live sessions, nor ten examples of every individual screen type. Published imagery can lag the current app version; some Headspace App Store imagery includes Android chrome. It supports layout observations, not claims about current iOS navigation behavior.

| Official source | Panels / in-app screens | Visible evidence |
| --- | --- | --- |
| [Finch App Store](https://apps.apple.com/us/app/finch-self-care-pet/id1528595748), screenshots 1–6 | 6 / 5 | Companion above goals; short encouragement tied to an action; distinct completion presentation; compact progress rows. |
| [Headspace App Store](https://apps.apple.com/us/app/headspace-sleep-meditation/id493145008), screenshots 1–6 | 6 / 5 | Category choices, focused activity detail, one start action, and concise duration/type metadata. |
| [Reflectly App Store](https://apps.apple.com/us/app/reflectly-journal-ai-diary/id1241229134), screenshots 1–6 | 6 / 4 | Small companion above one question; expressive selected value; slider and Continue; history separate from entry. One panel is a widget and one is brand-only. |
| [Daylio App Store](https://apps.apple.com/us/app/daylio-journal-mood-tracker/id1194023242), screenshots 1–6 | 6 / 6 | Mood and activity selection on separate screens; labelled visual choices; distinct history, chart, and calendar destinations. The first panel contains a cropped calendar screen. |
| [Headspace Ebb](https://www.headspace.com/ai-mental-health-companion), four “How to Ebb” images | 4 / 4 | Compact companion in text chat; open reading space; bottom composer; inline activity recommendation; separate resource overlay. |

The first six screenshot URLs for each app came from Apple's public lookup endpoint, using its App Store ID and US storefront. The image files and source manifests used during this session are under `/tmp/teopateo-design-references/`; these temporary files are not a durable project dependency.

Direct Ebb reference assets:

- [Voice composer](https://static-2.headspace.com/5URSHPYznu2AFze37UKw11/d60ab5ed890202a2d0301b909bc134ad/Ebb-Step-One_2x.webp)
- [Conversation and activity recommendation](https://static-2.headspace.com/4TUGDhTDHTQ7YgB7vZxZJm/21a7c3b2b62190dd017d741889285824/Ebb-Step-Two_2x.webp)
- [Text conversation and composer](https://static-2.headspace.com/6WYgHvFCCN1FlV5Hbv7II1/221f3123157e834412b8fefd9d37ab4f/Ebb-Step-Three_2x.webp)
- [Resource overlay](https://static-2.headspace.com/1gN2snC83VpcxdvG1N870H/f4cc6d799072148cd5b172535446091b/Ebb-Step-Four_2x.webp)

## Application to TeoPateo

- **Home:** retain its composition. A deliberate tap or completed action can produce a brief Teo response; dashboard text stays still.
- **Check-in:** preserve the existing 1–10 inputs. Use one expressive answer and a plain-language description beside the native control. Teo can guide each step without judging the selected answer.
- **Plan:** retain one featured live rule and focused destinations. Activity lists stay concise; detail and explanation belong after selection.
- **Coach:** give the empty state a companion and clear starting prompts. Once chatting, reserve space for messages and keep the composer accessible above the keyboard. Preserve consent, message history, reporting, and free-support paths.

## Proposed motion and verification

No motion, gestures, latency, or frame rate were observed in the reference stills. Proposed behavior is a design decision: brief press feedback, a question transition, and a completion response. Native tab/navigation motion stays native; Reduce Motion removes spatial animation.

Coach auto-follow should operate only near the latest message. Dragging into earlier history must interrupt it; an explicit Latest reply action restores it. Streaming text should not animate its layout or pull a reader away from history. Keyboard placement should use SwiftUI safe areas rather than keyboard-height guesses.

These references do not establish medical effectiveness. Simulator layout, keyboard, accessibility, long-history, failure-state, and full-motion checks remain implementation verification tasks. Hardware frame-rate measurements must not be inferred from screenshots or simulator playback.

## Implemented

- Home keeps the same room, content order, spacing and rescue placement. Teo has an accessible button and a short encouragement response, including a static response with Reduce Motion. Mascot playback has since moved to the shared [native 2D rig](native-teo-motion.md).
- Check-in keeps Teo and navigation steady while the question and answer change together. Back reverses the direction; Reduce Motion uses a fade. Sliders retain their 1–10 values and gain live, non-judgmental descriptions. The completion pose follows a successful save.
- Plan keeps its sparse root and opens lists/settings with native push navigation. Back and edge swipe preserve context; returning from an editor or paywall stays at the originating detail/list. Editors use a separate modal with explicit keep/discard choices for changed drafts.
- Coach has a compact header, open conversation space and a composer pinned above the keyboard. Reading earlier messages pauses following; Latest reply returns to the bottom. Native interactive keyboard dismissal is available on iOS 16 and later.
- Craving support now uses the approved [guided action scene](guided-craving-actions.md): no halo or shaded backdrop, one peach action surface, and context-specific preparation, practice, and urge checks. The existing breathing rhythm and native mascot rig remain. A native menu switches routines and live replacement activities without restarting the timer. Reasons and the personal rescue script are disclosed on demand; browsing an activity stays separate from explicitly recording what helped.
- Primary actions are a compact cocoa pill sized to the label, with the action symbol inside next to the text (revised 2026-11-11: the earlier open text row with a far-right circle read as a detached label plus a separate button). Still no full-width filled capsule. A card is either one button as a whole (Today's next step) or display-only with its own action control, never both. Secondary actions use underlined text. Both shared styles live in `Theme.swift`. Action symbols reflect play/pause, add, save, share, or continue; decorative symbols are hidden from accessibility. Labels wrap, disabled states remain visible, and Reduce Motion removes the press scaling. Home keeps its composition and rescue position. Check-in choices use open rows with explicit selection marks. Rows highlight without scaling. Rescue outcome changes crossfade; failed saves retain the draft, and successful saves dismiss without briefly resetting the visible timer.

## Verification evidence

The open-action revision passed eleven distinct simulator flow tests across light, dark, and Reduce Motion runs: onboarding, tutorial, Home at the largest text size, Check-in back/edit/selection and largest text, Plan editing, the multi-tab walkthrough with Coach consent and rescue saving, free support/paywall navigation, free rescue at the largest text size, and the paid rescue guide/activity paths. Screenshots and recorded transitions were reviewed. No new test-only UI or dependencies were introduced; physical-device performance and a full VoiceOver walkthrough were not checked for this revision.

Native build succeeded with the existing iOS 15 deployment target. Verification ran on an iPhone 17 simulator with iOS 26.5. Across targeted runs, 105 unit tests and 14 distinct UI tests passed after fixes. UI coverage includes Plan CRUD/context/edge-back/draft cancellation/paywalls, Check-in smoke/no-smoke/back/edit/largest text, Coach consent/message sending/long-history navigation, and rescue timer/outcome saving. The new craving guide additionally covers a full inhale/exhale cycle, pause and activity switching without resetting time, explicit selection of what helped, returning to breathing, and the largest accessibility text size.

Light and dark screens were inspected, including XL text; Check-in and the new craving scene also passed the largest accessibility text-size tests. A separate simulator pass enabled Reduce Motion: sequential frame review confirmed the craving halo stays still while the text cues change and countdown advances. The relevant SwiftUI branches were also reviewed. This does not substitute for physical-device accessibility testing.

Recorded workflows were sampled densely around question changes, native navigation, sheets, the keyboard and rescue dismissal. The new craving recording shows a full halo expansion/contraction cycle, stable controls, and a frozen halo after pausing. Frame review caught and led to fixes for a Cancel toolbar leaking onto the underlying Plan screen, a rescue reset visible during dismissal and low-contrast paywall Close text. Timer state labels were additionally made explicit and verified. Some simulator recordings had non-monotonic timestamps; sampled frames were rechecked by sequential decoding rather than relying on input-side seek positions. Long-history automation caught and verified the Coach follow-state fix.

The review did not measure release-build frame rate on physical hardware, run a VoiceOver session, exercise an iOS 15 runtime, or perform uninterrupted full-speed video playback. No 60 fps or complete Appllama benchmark claim is made. Live coach-server latency and injected UI persistence failures were not rerun; existing unit tests cover persistence rollback and coach failure/streaming behavior.
