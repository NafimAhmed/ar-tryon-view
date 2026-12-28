import ARKit
import AVFoundation
import Flutter
import SceneKit
import UIKit

final class IosPlacement: UIViewController, ARSCNViewDelegate {
  private let scene = ARSCNView(frame: .zero)
  private let model = SCNNode()
  private let hint = UILabel()
  private var completion: FlutterResult?
  private var faceMode = false
  private static weak var current: IosPlacement?

  static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any], let face = args["face"] as? Bool else {
      result(FlutterError(code: "BAD_ARGUMENT", message: "Specify a placement mode.", details: nil))
      return
    }
    let available = face ? ARFaceTrackingConfiguration.isSupported : ARWorldTrackingConfiguration.isSupported
    if call.method == "available" { result(available); return }
    guard call.method == "open" else { result(FlutterMethodNotImplemented); return }
    guard available else {
      result(FlutterError(code: "UNSUPPORTED", message: "ARKit mode unavailable.", details: nil))
      return
    }
    guard let path = args["path"] as? String, let size = args["size"] as? NSNumber,
          path.hasPrefix("/"), path.lowercased().hasSuffix(".usdz"), size.floatValue.isFinite,
          size.floatValue > 0, FileManager.default.fileExists(atPath: path) else {
      result(FlutterError(code: "INVALID_MODEL", message: "Expected a readable USDZ file.", details: nil))
      return
    }
    AVCaptureDevice.requestAccess(for: .video) { allowed in
      DispatchQueue.main.async {
        guard allowed else {
          result(FlutterError(code: "NO_CAMERA_PERMISSION", message: "Camera access denied.", details: nil))
          return
        }
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
          .filter { $0.activationState == .foregroundActive }
          .flatMap { $0.windows }.first { $0.isKeyWindow }
        guard let host = window?.rootViewController, host.presentedViewController == nil, current == nil else {
          result(FlutterError(code: "BUSY", message: "Close the current screen first.", details: nil))
          return
        }
        do {
          let content = try SCNScene(url: URL(fileURLWithPath: path), options: nil)
          let controller = IosPlacement()
          let object = content.rootNode.clone()
          let (lo, hi) = object.boundingBox
          let dimension = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
          guard dimension.isFinite, dimension > 0 else {
            result(FlutterError(code: "EMPTY_MODEL", message: "Empty model bounds.", details: nil))
            return
          }
          object.pivot = SCNMatrix4MakeTranslation((lo.x + hi.x)/2, face ? (lo.y + hi.y)/2 : lo.y, (lo.z + hi.z)/2)
          let scale = size.floatValue / dimension
          object.scale = SCNVector3(scale, scale, scale)
          if face { object.position = SCNVector3(0, 0.025, 0.06) }
          controller.model.addChildNode(object)
          controller.faceMode = face
          controller.completion = result
          controller.modalPresentationStyle = .fullScreen
          current = controller
          host.present(controller, animated: true)
        } catch {
          result(FlutterError(code: "LOAD_FAILED", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    scene.frame = view.bounds
    scene.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scene.autoenablesDefaultLighting = true
    scene.delegate = self
    view.addSubview(scene)
    let close = UIButton(type: .system)
    close.setTitle("Close AR", for: .normal)
    close.addTarget(self, action: #selector(finish), for: .touchUpInside)
    close.tintColor = .white
    hint.textColor = .white
    hint.numberOfLines = 0
    hint.text = faceMode ? "Look at the camera. Pinch to resize." : "Scan the floor and tap to place. Pinch to resize."
    let bar = UIStackView(arrangedSubviews: [hint, close])
    bar.backgroundColor = UIColor.black.withAlphaComponent(0.7)
    bar.spacing = 16
    bar.isLayoutMarginsRelativeArrangement = true
    bar.layoutMargins = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
    bar.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: view.trailingAnchor)
    ])
    scene.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(resize(_:))))
    if faceMode {
      scene.session.run(ARFaceTrackingConfiguration())
    } else {
      scene.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(place(_:))))
      let config = ARWorldTrackingConfiguration()
      config.planeDetection = [.horizontal]
      scene.session.run(config)
    }
  }

  func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
    guard faceMode, anchor is ARFaceAnchor else { return nil }
    return model
  }

  func session(_ session: ARSession, didFailWithError error: Error) {
    DispatchQueue.main.async { [weak self] in self?.hint.text = error.localizedDescription }
  }

  @objc private func place(_ tap: UITapGestureRecognizer) {
    guard let query = scene.raycastQuery(from: tap.location(in: scene), allowing: .existingPlaneGeometry, alignment: .horizontal),
          let hit = scene.session.raycast(query).first else { hint.text = "Keep scanning for a horizontal surface."; return }
    let p = hit.worldTransform.columns.3
    model.position = SCNVector3(p.x, p.y, p.z)
    if model.parent == nil { scene.scene.rootNode.addChildNode(model) }
    hint.text = "Tap to move. Pinch to resize."
  }

  @objc private func resize(_ pinch: UIPinchGestureRecognizer) {
    let scale = max(0.25, min(4, model.scale.x * Float(pinch.scale)))
    model.scale = SCNVector3(scale, scale, scale)
    pinch.scale = 1
  }

  @objc private func finish() {
    scene.session.pause()
    let callback = completion
    completion = nil
    dismiss(animated: true) { callback?(nil) }
  }
}
