# Run the product preview

From this directory, run `flutter pub get`, then `flutter run` on a physical phone or `flutter run -d chrome` for web. Use a recent stable Flutter SDK.

- **Show PNG** uses the bundled glasses image. On the web, press Start camera first.
- **3D glasses** opens the sample face model. On Android and web, expand Fit model to adjust the alignment. On iOS, pinch to adjust the size.
- **Left wrist watch** uses the rear camera and needs the whole hand in frame. Available on Android and web.
- **Place stool** requires a detected horizontal plane. Aim at a textured floor in good light, then tap.
- Use the picker or a direct HTTPS GLB URL to try your own models on Android and web.

The models are generated with `python3 tool/models.py` from the repository root. The iOS demo uses the USDZ files. No separate downloads are required for sample models. Tracking libraries may require a network connection.
