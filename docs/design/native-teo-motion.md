# Native Teo motion

Teo uses native Core Animation throughout the app. Home keeps its existing room, layout, tap behavior and seated character.

| Place | Behavior |
| --- | --- |
| Home | Seated breathing, occasional tail wag, greeting on tap |
| Plan | Walk off the left screen edge, wait out of sight for three seconds, enter from the right, then sleep |
| Check-in | Raised-paw listening pose, attentive nods and a response when the question changes; celebration after saving |
| Insights | Low, head-tilted pose on his forepaws; curious head turns with a short hold |
| Coach | Resting on his paws, slow breathing and blinks |
| Craving rescue | Breathing follows the guide; movement activities use the walk-and-rest sequence |
| Onboarding | Contextual listening, walking, resting and happy behaviors |

## Walk and lie down

Walking uses one drawing: the standing pose at the start of the approved lying-down sheet. Four textured legs bend independently through a deterministic four-beat gait. A supporting paw holds its world position while the body passes over it; a lifted paw follows one forward arc. Its shape stays constant. A small body rise follows the steps. The body accelerates and slows down, and every paw lands before the lying-down sequence begins.

Plan gives him a separate 76-point-high lane below the section label. Its drawing viewport extends across the actual window width, beyond the content padding. He starts near the right side, walks fully past the left edge, remains offscreen for three seconds, then starts outside the right edge and walks back to his resting spot. There is one character and one crossing; no simultaneous copy appears on the opposite edge. The offscreen hold is part of the native animation timeline, so cancellation also cancels re-entry.

The long crossing keeps a constant walking speed between a short acceleration and slowdown. Cruise textures repeat every stride; only the starting and stopping steps need individual frames. Narrower walking expressions in rescue and onboarding retain their bounded walk. Body position and artwork always share frame times, avoiding sliding between texture updates.

Once he arrives, a separate 16-pose sequence takes 1.35 seconds to lower his haunches, fold his forelegs, lower his chest and rest his head. He keeps the same side profile and remains in the final sleeping pose. There is no fade to a different resting drawing. Gentle breathing begins after the sequence completes.

The lying-down atlas is decoded and registered to a common ground baseline once. Walking textures are rendered with Core Graphics before playback and cached for the most recent gait at 320 pixels per frame. The long crossing reuses its thirty cruise textures across strides, keeping the number of unique textures below 160 even on wider windows. The renderer deforms the original fur around the leg joints and translates each entire paw without reshaping it. Native Core Animation plays the prepared frames; no images are decoded or rendered during playback. The source PNG remains unchanged. Source artwork and generation prompts are documented in [teo-pose-assets.md](teo-pose-assets.md).

Check-in's listening expression uses the existing `TeoPlaying` artwork; Insights' curious expression uses `TeoWaiting`. Both have their own head, eye, tail and neck-overlap geometry, animated by the existing native rig. They retain distinct silhouettes with Reduce Motion enabled. No new generated artwork or video is needed. These expressions also carry through to their existing onboarding callers.

Other expressions retain their lightweight layered head, eyes, body and tail motion. Outside onboarding there is no video player, generated video dependency, third-party animation runtime, timer-driven frame decoding or per-frame image rendering. Existing video source references remain excluded from app resources.

## Onboarding clip exception (2026-11-13)

Onboarding is the one place Teo plays video. One generated clip ships as a looping HEVC-with-alpha movie: `TeoPateo/Resources/teo-relaxed.mov`, keyed from the lossless relaxed render. It plays on the question stage and the cheer page. Infographic pages (cost, craving wave) and the plan-building screen show no mascot. `TeoClipView` plays the clip muted through `AVPlayerLayer` and `AVPlayerLooper`, pauses in the background, and shows the `TeoClipRelaxed` poster under Reduce Motion or if the movie is missing. The rest of the app keeps the native rig.

A second clip, `TeoPateo/Resources/teo-head-turn.mov` (2026-11-20), is bundled and registered as `TeoClip.headTurn` with the `TeoClipHeadTurn` poster, but no screen plays it yet. It was chroma-keyed from a green-screen render (ProRes 4444, then `avconvert` `PresetHEVCHighestQualityWithAlpha`). ffmpeg's `hevc_videotoolbox` alpha output does not decode in AVFoundation.

## Lifecycle and accessibility

Reduce Motion uses a static sleeping pose for the walking expression. Hidden/backgrounded views cancel all motion, including pending phase completions. Returning to an active tab starts the short journey again. Ordinary SwiftUI updates preserve the current phase and destination; stale callbacks cannot change the pose in another tab. Pausing rescue still holds its guided breathing position.

## Verification

Eight mascot tests cover planted contacts, forward-only swing arcs, at least two supporting paws, continuous foot trajectories, all feet landing at the destination, matching body/pose cadence, bounded travel, window-edge clipping, a fully hidden three-second wait, one return from the right, texture reuse, settling, tab changes, cancellation, reduced-motion inputs, guided breathing, distinct listening/curious artwork and restoration of Home’s original pose. Wrap geometry is exercised at 320-, 402- and 768-point window widths, including inset content.

The previous independently drawn walk changed paw placement inconsistently between frames. It has been removed; walking derives every frame from the same source drawing and foot trajectories.

All eight mascot tests and the final simulator build passed. Light and dark recordings were inspected for the new tab poses and clean neck/tail joins. Manual checks advanced Check-in to the next question and selected an Insights day. The Plan recording verifies the exit, offscreen hold, right-edge return and settling sequence. Light appearance was restored.

Previews in the chat's visualization folder: `teo-checkin-insights-poses.mp4` and `teo-edge-walk-pause.mp4`.

Physical-device frame rate and energy use, an iOS 15 runtime, and a VoiceOver session are not measured by the simulator checks.
