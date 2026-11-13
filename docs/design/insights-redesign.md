# Insights: a weekly snapshot and one next step

Date: 2026-11-07

The root screen now contains a seven-day interactive craving chart, one observed pattern, one suggested plan adjustment, and a progress destination. History is available from the navigation bar. The warm palette and Home layout are unchanged.

- Selecting a day reveals its exact count and opens that day's history. Selecting it again restores the week total. Counts exclude rescues saved without an outcome, matching the existing insights calculation. A day without a log is not presented as a smoke-free day.
- Patterns open with native push navigation. A native segmented control switches between triggers and times; counts remain grounded in saved records. The screen calls these observations, with explicit context for sparse data.
- Plan changes are reviewed before applying the existing store action. An unsuccessful save retains the current screen and exposes the error.
- Progress, milestones, and the 28-day calendar move into a detail screen. Calendar dates open their history. History stays editable and deletable through the existing record sheet.
- Daily history uses craving start dates to match the chart, including sessions that finish after midnight. The complete history retains its existing chronological behavior.
- There are no new dependencies or persistence-schema changes. The additional rich-history fixture is confined to the existing DEBUG UI-test path.

## References

The Appllama skill was applied. Its MCP was unavailable, so the earlier official screenshot study in `dynamic-interactions.md` was reused. Three Daylio App Store panels (history, chart details, and year grid) were re-inspected alongside six chart-detail images from [Daylio's official statistics documentation](https://daylio.net/faq/docs/daylio-faq/about/activity-and-mood-statistics/). The useful patterns were a clear period, exact counts, tap-to-explore charts, and separation of overview from details. These are nine reference panels, not ten full live screens or a completed benchmark study.

## Verification

The final native build succeeds with the iOS 15 deployment target. On the iPhone 17 / iOS 26.5 simulator, six targeted unit tests and four distinct UI tests passed. These cover sparse/rich data, the midnight boundary, saved plan suggestions, history persistence, day selection, filtered daily history, the older-date calendar, native Back and edge-swipe navigation, tab context, empty state, largest accessibility text size, and history editing/deletion. The navigation/history tests also passed in dark appearance with XL text.

Light, dark, empty and largest-text screenshots were inspected. Native navigation, selection and record-sheet flows were recorded and sampled by sequential decoding. The source recording contained one timestamp reset; the shared short preview comes from a later monotonic segment. It uses sample data and precedes the final small wording clarification distinguishing week counts from overall counts. The still preview reflects that clarification.

Home's layout is unchanged. Rows reuse Plan's existing pressed-background treatment, now shared in the theme; chart/card press feedback respects Reduce Motion, and day selection removes its animation when Reduce Motion is enabled. That branch was reviewed in code but not rerun with the device preference enabled during this pass.

Physical-device frame rate, VoiceOver behavior, an iOS 15 runtime and uninterrupted full-speed playback were not checked; no hardware-performance or complete skill-benchmark claim is made. Injected UI storage failures were not exercised; error banners and save/delete failure guards retain the history editor or record sheet on failure.
