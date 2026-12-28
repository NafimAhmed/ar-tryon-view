# Device validation

A CI build only checks compilation. Record platform, OS, device, commit, lighting and network state. Use a physical device for camera, thermal, tracking and plane tests. Run the example in profile mode for measurements.

| Check | Expected behavior |
| --- | --- |
| Deny camera, retry after granting access | Visible error followed by a working preview |
| Show PNG, tilt head, leave frame, return | Image follows the eyes, hides, then reappears |
| Clear PNG, switch apps, resume, reopen 5 times | No retained frame or second active camera |
| Open 3D glasses, change fit, reset | Adjustments affect the model only. Reset restores the starting transform |
| Select wrist and rotate hand, then remove it | Check handedness and disappearance. Record mismatches |
| Scan a textured floor and tap two locations | The same stool moves to the second location |
| Unsupported hardware or denied browser permission | Visible error, working close action and recoverable camera |
| Reuse a versioned public GLB, disconnect, clear cache | Native cache works until expiry or eviction. A cleared file requires network |
| Browser on localhost and HTTPS under a subpath | Camera permission prompt, asset load and close all work |
| iOS face and floor on compatible hardware | Each loads a local USDZ. Close returns control to the preview |

## Measure performance

Use the same model and device for each comparison. Record three 60-second runs after a 10-second warmup. Keep raw frames off shared issue trackers. For native Android rendering use Android Studio System Trace, for iOS use Instruments, and for browser rendering use the Performance panel. Flutter DevTools alone misses native AR rendering.

| Device and mode | Cold start to model | Median FPS | p95 frame time | Peak memory | Lost tracking events |
| --- | --- | --- | --- | --- | --- |
| Android face | Pending | Pending | Pending | Pending | Pending |
| Android wrist | Pending | Pending | Pending | Pending | Pending |
| iOS Vision | Pending | Pending | Pending | Pending | Pending |
| iOS ARKit | Pending | Pending | Pending | Pending | Pending |
| Mobile browser | Pending | Pending | Pending | Pending | Pending |

For a public demo, record consenting participants only. Show the unedited tracking result including reacquisition and reset. Label the phone, OS and commit.
