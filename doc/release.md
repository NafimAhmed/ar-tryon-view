# 0.0.11 release preparation

## Candidate release notes

Try the included glasses, watch and stool without sourcing your own models. The example supports live fitting on Android and web. The experimental iOS preview adds Vision eyewear and ARKit face and horizontal placement using USDZ. Native callers can opt into caching public GLB files. The web bridge now supports Wasm builds.

Upgrade requirements include Flutter 3.44+, Android API 24+ and iOS 13+. Android and web GLB APIs remain separate from the new iOS USDZ API. Test on supported hardware before shipping.

## Preflight

- Review the [device checklist](testing.md). Record actual results and a camera clip before making accuracy or speed claims.
- Run `flutter pub get`, `flutter analyze`, `flutter test` and `dart pub publish --dry-run` from the project root. Run the example tests separately. Check all three CI builds.
- Remove candidate-specific installation instructions from README when releasing. Verify that the standard Apache license is recognized by pub.dev after publication. Keep the copyright in NOTICE.
- Confirm publisher ownership in the pub.dev account. Use a verified publisher only after its domain has been verified by its owner.
- After approval, tag the reviewed commit, publish from a clean tree and add the release notes above to GitHub Releases.
- To host the demo after merge, select GitHub Actions in Settings → Pages and run **Publish web example** from master. Check camera behavior on the hosted HTTPS page before sharing it.

## Repository listing

Suggested About text

> Flutter virtual try-on for glasses, watches and accessories, with camera tracking, GLB placement on Android and web, and experimental iOS USDZ previews.

Suggested topics

`flutter` `dart` `augmented-reality` `virtual-try-on` `arcore` `arkit` `mediapipe` `face-tracking` `hand-tracking` `glb` `usdz` `ecommerce`

Use the package URL as the homepage until a hosted demo is verified.

## Community announcement draft

I’m testing a new version of ar_tryon_view for Flutter. The example includes glasses, a watch and a stool so you can try camera overlays and 3D placement without finding a model first. I’d appreciate feedback on face alignment, wrist tracking and returning to the camera after closing AR. Please include your device, OS and Flutter version with any issue.

https://github.com/NafimAhmed/ar-tryon-view

## Tutorial recording outline

1. Show the finished camera preview and the device model.
2. Run the Flutter example and grant camera access.
3. Switch from a PNG to the included 3D glasses, adjust the fit and reset.
4. Try the wristwatch on Android or web and the floor model on a compatible phone.
5. Show how to replace a bundled model, then review platform requirements and known limitations.
