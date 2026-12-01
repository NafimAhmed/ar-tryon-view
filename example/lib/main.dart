import 'package:ar_tryon_view/ar_tryon_view.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AR Try-on View',
      theme: ThemeData(useMaterial3: true),
      home: const DemoScreen(),
    );
  }
}

class DemoScreen extends StatefulWidget {
  const DemoScreen({super.key});

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  ArTryOnController? _controller;
  bool _starting = false;

  Future<void> _startCamera() async {
    if (!mounted || _starting) return;
    _starting = true;

    try {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera permission denied')),
        );
        return;
      }

      await _controller?.start();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Camera start failed: $e')),
      );
    } finally {
      _starting = false;
    }
  }

  Future<void> _showPngFace() async {
    try {
      await _controller?.setEffectAsset('assets/glasses_01.png');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PNG overlay failed: $e')),
      );
    }
  }

  Future<void> _placeGlb() async {
    try {
      final file = await ArGlbPlacement.pickGlb();
      if (file == null) return;

      await ArGlbPlacement.open(
        modelUri: file.uri,
        modelSizeM: 0.55,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AR placement failed: $e')),
      );
    }
  }

  Future<void> _placeFaceGlb() async {
    try {
      final file = await ArFacePlacement.pickGlb();
      if (file == null || !mounted) return;
      await ArFacePlacement.open(modelUri: file.uri);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Face AR failed: $e')),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AR Try-on View'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: ArTryOnView(
              trackFace: ArTryOnView.supportsFaceTracking,
              onCreated: (controller) {
                _controller = controller;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _startCamera();
                });
              },
            ),
          ),
          Flexible(
            child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    ArTryOnView.supportsFaceTracking
                        ? '1. Experimental eyewear tracking'
                        : '1. PNG camera overlay',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _showPngFace,
                          child: const Text('Show PNG'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _controller?.clearEffect(),
                          child: const Text('Clear PNG'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '2. GLB floor placement',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: ArGlbPlacement.isSupported ? _placeGlb : null,
                    icon: const Icon(Icons.view_in_ar),
                    label: const Text('Choose .glb and place in AR'),
                  ),
                  const SizedBox(height: 14),
                  const Text('3. Native 3D Face AR',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                  FilledButton.icon(
                    onPressed: ArFacePlacement.isSupported ? _placeFaceGlb : null,
                    icon: const Icon(Icons.face_retouching_natural),
                    label: const Text('Choose .glb and apply to face'),
                  ),
                  OutlinedButton(
                    onPressed: ArTryOnView.isSupported ? _startCamera : null,
                    child: const Text('Resume camera preview'),
                  ),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }
}
