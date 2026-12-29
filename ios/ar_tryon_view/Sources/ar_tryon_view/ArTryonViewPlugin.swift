import Flutter
import UIKit
import AVFoundation
import Vision

public class ArTryonViewPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let placement = FlutterMethodChannel(name: "ar_tryon_view/ios", binaryMessenger: registrar.messenger())
    placement.setMethodCallHandler { call, result in
      IosPlacement.handle(call, result: result)
    }
    let factory = ArTryOnViewFactory(messenger: registrar.messenger())
    registrar.register(factory, withId: "ar_tryon_view/native_view")
  }
}

// MARK: - Factory

final class ArTryOnViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
  withFrame frame: CGRect,
  viewIdentifier viewId: Int64,
  arguments args: Any?
  ) -> FlutterPlatformView {
    ArTryOnPlatformView(frame: frame, viewId: viewId, messenger: messenger,
      trackFace: (args as? [String: Any])?["trackFace"] as? Bool ?? false)
  }
}

// MARK: - View container (keeps preview layer resized)

final class ArTryOnContainerView: UIView {
  var previewLayer: AVCaptureVideoPreviewLayer?

  override func layoutSubviews() {
    super.layoutSubviews()
    previewLayer?.frame = bounds
  }
}

// MARK: - PlatformView

final class ArTryOnPlatformView: NSObject, FlutterPlatformView, AVCaptureVideoDataOutputSampleBufferDelegate {
  private let trackFace: Bool
  private let captureQueue = DispatchQueue(label: "ar.tryon.camera")
  private let visionQueue = DispatchQueue(label: "ar.tryon.eyes")
  private var lastFrame = CMTime.invalid
  private var active = false
  private var disposed = false
  private let container: ArTryOnContainerView
  private let effectView: UIImageView

  private let channel: FlutterMethodChannel

  private let session = AVCaptureSession()
  private var isConfigured = false

  init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger, trackFace: Bool) {
    self.trackFace = trackFace
    container = ArTryOnContainerView(frame: frame)
    effectView = UIImageView(frame: frame)

    // ✅ per-view channel like Android: ar_tryon_view/method_<id>
    channel = FlutterMethodChannel(
      name: "ar_tryon_view/method_\(viewId)",
      binaryMessenger: messenger
    )

    super.init()

    container.backgroundColor = .black

    effectView.isHidden = true
    effectView.alpha = 1.0
    effectView.contentMode = .scaleAspectFit
    effectView.backgroundColor = .clear
    effectView.translatesAutoresizingMaskIntoConstraints = false

    container.addSubview(effectView)
    if !trackFace {
      NSLayoutConstraint.activate([
      effectView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      effectView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      effectView.topAnchor.constraint(equalTo: container.topAnchor),
      effectView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
      ])
    }

    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  func view() -> UIView { container }

  deinit { disposeInternal() }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      startCamera(result: result)

    case "stop":
      stopCamera()
      captureQueue.async { DispatchQueue.main.async { result(nil) } }

    case "setEffectBytes":
      // Flutter Uint8List -> FlutterStandardTypedData
      guard let typed = call.arguments as? FlutterStandardTypedData else {
        result(FlutterError(code: "EFFECT_BYTES_FAILED",
          message: "Expected Uint8List (FlutterStandardTypedData).",
          details: nil))
        return
      }

      let data = typed.data
      if let img = UIImage(data: data) {
        effectView.image = img
        effectView.isHidden = trackFace
      } else {
        effectView.image = nil
        effectView.isHidden = true
      }
      result(nil)

    case "clearEffect":
      effectView.image = nil
      effectView.isHidden = true
      result(nil)

    case "dispose":
      disposeInternal()
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Camera

  private func startCamera(result: @escaping FlutterResult) {
    let status = AVCaptureDevice.authorizationStatus(for: .video)

    switch status {
    case .authorized:
      configureAndStart(result: result)

    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
        DispatchQueue.main.async {
          guard let self, !self.disposed else {
            result(FlutterError(code: "DISPOSED", message: "Preview removed.", details: nil))
            return
          }
          if granted {
            self.configureAndStart(result: result)
          } else {
            result(FlutterError(code: "NO_CAMERA_PERMISSION",
              message: "Camera permission not granted.",
              details: nil))
          }
        }
      }

    case .denied, .restricted:
      result(FlutterError(code: "NO_CAMERA_PERMISSION",
        message: "Camera permission denied/restricted.",
        details: nil))

    @unknown default:
      result(FlutterError(code: "NO_CAMERA_PERMISSION",
        message: "Unknown camera permission state.",
        details: nil))
    }
  }

  private func configureAndStart(result: @escaping FlutterResult) {
    if !isConfigured {
      do {
        try configureSession()
        isConfigured = true
      } catch {
        result(FlutterError(code: "CAMERA_CONFIG_FAILED",
          message: error.localizedDescription,
          details: nil))
        return
      }
    }

    active = true
    captureQueue.async { [session] in
      if !session.isRunning { session.startRunning() }
      DispatchQueue.main.async { result(nil) }
    }
  }

  // Vision receives unmirrored portrait frames. Mirror the eye centers only
  // after projecting them into the aspect-filled front-camera preview.
  func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                     from connection: AVCaptureConnection) {
    let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
    if lastFrame.isValid && CMTimeGetSeconds(time - lastFrame) < 1.0 / 20 { return }
    lastFrame = time
    guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    let width = CGFloat(CVPixelBufferGetWidth(buffer))
    let height = CGFloat(CVPixelBufferGetHeight(buffer))
    let request = VNDetectFaceLandmarksRequest()
    let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up, options: [:])
    try? handler.perform([request])
    guard let face = request.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }),
          let left = face.landmarks?.leftEye, let right = face.landmarks?.rightEye,
          left.pointCount > 0, right.pointCount > 0 else {
      DispatchQueue.main.async { [weak self] in self?.effectView.isHidden = true }
      return
    }
    func center(_ eye: VNFaceLandmarkRegion2D) -> CGPoint {
      let points = eye.normalizedPoints
      let x = points.reduce(CGFloat.zero) { $0 + $1.x } / CGFloat(points.count)
      let y = points.reduce(CGFloat.zero) { $0 + $1.y } / CGFloat(points.count)
      let box = face.boundingBox
      return CGPoint(x: (1 - box.minX - x * box.width) * width,
                     y: (1 - box.minY - y * box.height) * height)
    }
    let a = center(left), b = center(right)
    DispatchQueue.main.async { [weak self] in
      guard let self, self.active, let image = self.effectView.image else { return }
      let bounds = self.container.bounds
      let scale = max(bounds.width / width, bounds.height / height)
      let span = hypot(a.x - b.x, a.y - b.y) * scale * 2.25
      self.effectView.bounds = CGRect(x: 0, y: 0, width: span,
        height: span * image.size.height / image.size.width)
      self.effectView.center = CGPoint(x: bounds.midX + (a.x + b.x - width) * scale / 2,
                                       y: bounds.midY + (a.y + b.y - height) * scale / 2)
      let angle = a.x < b.x ? atan2(b.y-a.y, b.x-a.x) : atan2(a.y-b.y, a.x-b.x)
      self.effectView.transform = CGAffineTransform(rotationAngle: angle)
      self.effectView.isHidden = false
    }
  }

  private func configureSession() throws {
    session.beginConfiguration()
    session.sessionPreset = .high

    // remove old inputs
    for input in session.inputs { session.removeInput(input) }

    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
      session.commitConfiguration()
      throw NSError(domain: "ArTryOn", code: -1,
        userInfo: [NSLocalizedDescriptionKey: "Front camera not available."])
    }

    let input: AVCaptureDeviceInput
    do { input = try AVCaptureDeviceInput(device: device) }
    catch { session.commitConfiguration(); throw error }
    guard session.canAddInput(input) else {
      session.commitConfiguration()
      throw NSError(domain: "ArTryOn", code: -2,
        userInfo: [NSLocalizedDescriptionKey: "Cannot add camera input."])
    }
    session.addInput(input)
    if trackFace {
      let frames = AVCaptureVideoDataOutput()
      frames.alwaysDiscardsLateVideoFrames = true
      guard session.canAddOutput(frames) else {
        session.commitConfiguration()
        throw NSError(domain: "ArTryOn", code: -3,
          userInfo: [NSLocalizedDescriptionKey: "Vision camera output unavailable."])
      }
      session.addOutput(frames)
      if let link = frames.connection(with: .video) {
        if link.isVideoOrientationSupported { link.videoOrientation = .portrait }
        if link.isVideoMirroringSupported {
          link.automaticallyAdjustsVideoMirroring = false
          link.isVideoMirrored = false
        }
      }
      frames.setSampleBufferDelegate(self, queue: visionQueue)
    }
    session.commitConfiguration()

    // preview layer
    let previewLayer = AVCaptureVideoPreviewLayer(session: session)
    previewLayer.videoGravity = .resizeAspectFill
    previewLayer.frame = container.bounds

    // mirror selfie preview
    if let connection = previewLayer.connection, connection.isVideoMirroringSupported {
      connection.automaticallyAdjustsVideoMirroring = false
      connection.isVideoMirrored = true
    }

    // insert below overlay
    container.layer.sublayers?.removeAll(where: { $0 is AVCaptureVideoPreviewLayer })
    container.layer.insertSublayer(previewLayer, at: 0)
    container.previewLayer = previewLayer
  }

  private func stopCamera() {
    active = false
    if trackFace { effectView.isHidden = true }
    captureQueue.async { [session] in
      if session.isRunning { session.stopRunning() }
    }
  }

  private func disposeInternal() {
    disposed = true
    channel.setMethodCallHandler(nil)
    stopCamera()
    container.previewLayer?.removeFromSuperlayer()
    container.previewLayer = nil
    effectView.image = nil
    effectView.isHidden = true
  }
}