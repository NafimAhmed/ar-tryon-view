package com.nafim.ar_tryon_view

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.UseCaseGroup
import androidx.camera.view.transform.CoordinateTransform
import androidx.camera.view.transform.ImageProxyTransformFactory
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.google.mlkit.vision.face.FaceLandmark
import kotlin.math.atan2
import kotlin.math.hypot
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import androidx.annotation.NonNull
import androidx.camera.core.CameraSelector
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.nafim.ar_tryon_view.ar.ArPlacementActivity
import com.nafim.ar_tryon_view.ar.ArFaceActivity
import com.nafim.ar_tryon_view.ar.ArBodyActivity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class ArTryonViewPlugin :
  FlutterPlugin,
  ActivityAware,
  PluginRegistry.ActivityResultListener,
  MethodChannel.MethodCallHandler {

  companion object {
    private const val AR_CHANNEL = "ar_tryon_view/ar"
    private const val PICK_GLB_REQUEST = 4011
  }

  private var activity: Activity? = null
  private var activityBinding: ActivityPluginBinding? = null
  private var arChannel: MethodChannel? = null
  private var pendingPickResult: MethodChannel.Result? = null

  override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
    binding.platformViewRegistry.registerViewFactory(
      "ar_tryon_view/native_view",
      ArTryOnViewFactory(binding.binaryMessenger) { activity }
    )

    arChannel = MethodChannel(binding.binaryMessenger, AR_CHANNEL).also {
      it.setMethodCallHandler(this)
    }
  }

  override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
    arChannel?.setMethodCallHandler(null)
    arChannel = null
    pendingPickResult = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    activity = binding.activity
    activityBinding = binding
    binding.addActivityResultListener(this)
  }

  override fun onDetachedFromActivityForConfigChanges() {
    detachActivity()
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    onAttachedToActivity(binding)
  }

  override fun onDetachedFromActivity() {
    detachActivity()
  }

  private fun detachActivity() {
    activityBinding?.removeActivityResultListener(this)
    activityBinding = null
    activity = null
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "arCoreAvailability" -> {
        val host = activity
        if (host == null) {
          result.error("NO_ACTIVITY", "Android Activity is not available.", null)
        } else {
          com.google.ar.core.ArCoreApk.getInstance().checkAvailabilityAsync(host) { availability ->
            result.success(availability.name)
          }
        }
      }
      "pickGlb" -> pickGlb(result)
      "openAr" -> openAr(call, result)
      "openFaceAr" -> openAr(call, result, face = true)
      "openBodyAr" -> openAr(call, result, body = true)
      else -> result.notImplemented()
    }
  }

  private fun pickGlb(result: MethodChannel.Result) {
    val currentActivity = activity
    if (currentActivity == null) {
      result.error("NO_ACTIVITY", "Android Activity is not available.", null)
      return
    }

    if (pendingPickResult != null) {
      result.error("PICKER_BUSY", "A GLB picker is already open.", null)
      return
    }

    pendingPickResult = result

    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
      addCategory(Intent.CATEGORY_OPENABLE)
      type = "*/*"
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
    }

    try {
      currentActivity.startActivityForResult(intent, PICK_GLB_REQUEST)
    } catch (e: Exception) {
      pendingPickResult = null
      result.error("PICKER_OPEN_FAILED", e.message, null)
    }
  }

  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
    if (requestCode != PICK_GLB_REQUEST) return false

    val result = pendingPickResult
    pendingPickResult = null

    if (result == null) return true

    if (resultCode != Activity.RESULT_OK || data?.data == null) {
      result.success(null)
      return true
    }

    val currentActivity = activity
    if (currentActivity == null) {
      result.error("NO_ACTIVITY", "Android Activity is not available.", null)
      return true
    }

    val uri = data.data!!
    val metadata = readMetadata(currentActivity, uri)
    val name = metadata.first

    if (!name.lowercase().endsWith(".glb")) {
      result.error(
        "INVALID_FILE_TYPE",
        "Only .glb 3D model files are supported.",
        null
      )
      return true
    }

    try {
      currentActivity.contentResolver.takePersistableUriPermission(
        uri,
        Intent.FLAG_GRANT_READ_URI_PERMISSION
      )
    } catch (_: SecurityException) {
      // Some document providers grant only a temporary URI permission.
    }

    result.success(
      mapOf(
        "uri" to uri.toString(),
        "name" to name,
        "sizeBytes" to metadata.second
      )
    )
    return true
  }

  private fun openAr(call: MethodCall, result: MethodChannel.Result, face: Boolean = false, body: Boolean = false) {
    val currentActivity = activity
    if (currentActivity == null) {
      result.error("NO_ACTIVITY", "Android Activity is not available.", null)
      return
    }

    val args = call.arguments as? Map<*, *>
    val modelUri = args?.get("modelUri") as? String
    val modelSizeM = (args?.get("modelSizeM") as? Number)?.toFloat() ?: if (face) 0.15f else 0.55f

    if (!modelSizeM.isFinite() || modelSizeM <= 0f) {
      result.error("INVALID_MODEL_SIZE", "Model size must be positive and finite.", null)
      return
    }

    if (modelUri.isNullOrBlank()) {
      result.error("MODEL_REQUIRED", "Choose a .glb model first.", null)
      return
    }

    val faceArgs = if (face || body) args ?: emptyMap<Any, Any>() else null
    if (faceArgs != null) {
      val keys = listOf("offsetX", "offsetY", "offsetZ", "rotationX", "rotationY", "rotationZ")
      if (keys.any { key -> (faceArgs[key] as? Number)?.toFloat()?.isFinite() == false }) {
        result.error("INVALID_FACE_TRANSFORM", "Face offsets and rotations must be finite.", null)
        return
      }
    }

    // This plugin also owns a CameraX front-camera preview. ARCore needs
    // exclusive access to the camera when the placement Activity starts.
    // Explicitly unbind CameraX first; relying only on Activity lifecycle pause
    // can leave ARCore stuck in Camera: PAUSED on some devices.
    try {
      val providerFuture = ProcessCameraProvider.getInstance(currentActivity)
      providerFuture.addListener({
        try {
          providerFuture.get().unbindAll()
        } catch (cameraReleaseError: Exception) {
          Log.w("ArTryOn", "Could not explicitly release CameraX before AR", cameraReleaseError)
        }

        // Give CameraX a short moment to release the camera device before ARCore
        // opens the rear camera.
        currentActivity.window.decorView.postDelayed({
          launchArActivity(
            currentActivity = currentActivity,
            modelUri = modelUri,
            modelSizeM = modelSizeM,
            result = result,
            faceArgs = faceArgs,
            body = body
          )
        }, 300L)
      }, ContextCompat.getMainExecutor(currentActivity))
    } catch (e: Exception) {
      launchArActivity(
        currentActivity = currentActivity,
        modelUri = modelUri,
        modelSizeM = modelSizeM,
        result = result,
        faceArgs = faceArgs,
        body = body
      )
    }
  }

  private fun launchArActivity(
    currentActivity: Activity,
    modelUri: String,
    modelSizeM: Float,
    result: MethodChannel.Result,
    faceArgs: Map<*, *>? = null,
    body: Boolean = false
  ) {
    try {
      if (currentActivity.isFinishing || currentActivity.isDestroyed) {
        result.error("NO_ACTIVITY", "Android Activity is no longer available.", null)
        return
      }
      val target = if (body) ArBodyActivity::class.java else if (faceArgs != null) ArFaceActivity::class.java else ArPlacementActivity::class.java
      val intent = Intent(currentActivity, target).apply {
        putExtra(ArPlacementActivity.EXTRA_MODEL_URI, modelUri)
        putExtra(ArPlacementActivity.EXTRA_MODEL_SIZE_M, modelSizeM)
        if (faceArgs != null) {
          putExtra("region", faceArgs["region"] as? String ?: "faceCenter")
          if (body) {
            putExtra("target", faceArgs["target"] as? String ?: "leftWrist")
            putExtra("camera", faceArgs["camera"] as? String ?: "rear")
          }
          putExtra("occlusion", faceArgs["occlusion"] as? Boolean ?: false)
          val defaults = mapOf("offsetX" to 0f, "offsetY" to (if (body) 0f else 0.025f), "offsetZ" to (if (body) 0f else 0.06f),
            "rotationX" to 0f, "rotationY" to 0f, "rotationZ" to 0f)
          for ((key, defaultValue) in defaults) {
            putExtra(key, (faceArgs[key] as? Number)?.toFloat() ?: defaultValue)
          }
        }
      }
      currentActivity.startActivity(intent)
      result.success(true)
    } catch (e: Exception) {
      result.error("AR_OPEN_ERROR", e.message, null)
    }
  }

  private fun readMetadata(activity: Activity, uri: Uri): Pair<String, Long> {
    var name = "model.glb"
    var size = -1L

    activity.contentResolver.query(
      uri,
      arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
      null,
      null,
      null
    )?.use { cursor ->
      if (cursor.moveToFirst()) {
        val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
        val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)

        if (nameIndex >= 0) {
          cursor.getString(nameIndex)?.let { name = it }
        }
        if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
          size = cursor.getLong(sizeIndex)
        }
      }
    }

    return name to size
  }
}

private class ArTryOnViewFactory(
  private val messenger: BinaryMessenger,
  private val activityProvider: () -> Activity?
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

  override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
    return ArTryOnPlatformView(context, messenger, viewId, activityProvider,
      (args as? Map<*, *>)?.get("trackFace") == true)
  }
}

private class ArTryOnPlatformView(
  private val context: Context,
  messenger: BinaryMessenger,
  viewId: Int,
  private val activityProvider: () -> Activity?,
  private val trackFace: Boolean
) : PlatformView, MethodChannel.MethodCallHandler {

  private val TAG = "ArTryOn"

  private val container = FrameLayout(context).apply {
    setBackgroundColor(0xFF000000.toInt())
  }

  private val previewView = PreviewView(context).apply {
    scaleType = PreviewView.ScaleType.FILL_CENTER
    implementationMode = PreviewView.ImplementationMode.COMPATIBLE
  }

  private val effectView = ImageView(context).apply {
    visibility = View.GONE
    alpha = 1.0f
    scaleType = if (trackFace) ImageView.ScaleType.MATRIX else ImageView.ScaleType.FIT_CENTER
    setBackgroundColor(0x00000000)
  }

  private val channel = MethodChannel(messenger, "ar_tryon_view/method_$viewId")
  private var cameraProvider: ProcessCameraProvider? = null
  private var preview: Preview? = null
  private var analysis: ImageAnalysis? = null
  private var generation = 0
  private var disposed = false
  private var hasEffect = false
  private var lastPose: FloatArray? = null
  private val mainExecutor = ContextCompat.getMainExecutor(context)
  private val detector = if (trackFace) FaceDetection.getClient(
    FaceDetectorOptions.Builder()
      .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
      .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
      .build()
  ) else null
  private val transformFactory = ImageProxyTransformFactory().apply {
    setUsingRotationDegrees(true)
  }

  init {
    channel.setMethodCallHandler(this)

    container.addView(
      previewView,
      FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.MATCH_PARENT,
        FrameLayout.LayoutParams.MATCH_PARENT
      )
    )

    container.addView(
      effectView,
      FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.MATCH_PARENT,
        FrameLayout.LayoutParams.MATCH_PARENT
      )
    )
  }

  override fun getView(): View = container

  override fun dispose() {
    if (disposed) return
    disposed = true
    channel.setMethodCallHandler(null)
    stopPreview()
    detector?.close()
    effectView.setImageDrawable(null)
    cameraProvider = null
  }

  private fun stopPreview() {
    generation++
    analysis?.clearAnalyzer()
    preview?.let { cameraProvider?.unbind(it) }
    analysis?.let { cameraProvider?.unbind(it) }
    preview = null
    analysis = null
    lastPose = null
    if (trackFace) effectView.visibility = View.GONE
  }

  @androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
  private fun analyzeFace(frame: ImageProxy, token: Int) {
    val mediaImage = frame.image
    val activeDetector = detector
    if (mediaImage == null || activeDetector == null || !hasEffect || disposed || token != generation) {
      frame.close()
      return
    }
    try {
      val source = transformFactory.getOutputTransform(frame)
      val input = InputImage.fromMediaImage(mediaImage, frame.imageInfo.rotationDegrees)
      activeDetector.process(input)
        .addOnSuccessListener(mainExecutor) { faces ->
          if (disposed || token != generation || !hasEffect) return@addOnSuccessListener
          val face = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
          val left = face?.getLandmark(FaceLandmark.LEFT_EYE)?.position
          val right = face?.getLandmark(FaceLandmark.RIGHT_EYE)?.position
          val target = previewView.outputTransform
          if (left == null || right == null || target == null) {
            hideTrackedEffect()
            return@addOnSuccessListener
          }
          try {
            val points = floatArrayOf(left.x, left.y, right.x, right.y)
            CoordinateTransform(source, target).mapPoints(points)
            updateEyewear(points)
          } catch (e: Exception) {
            hideTrackedEffect()
          }
        }
        .addOnFailureListener(mainExecutor) {
          if (token == generation) hideTrackedEffect()
          Log.w(TAG, "Face tracking unavailable", it)
        }
        .addOnCompleteListener(mainExecutor) { frame.close() }
    } catch (e: Exception) {
      frame.close()
      hideTrackedEffect()
    }
  }

  private fun hideTrackedEffect() {
    lastPose = null
    effectView.visibility = View.GONE
  }

  private fun updateEyewear(points: FloatArray) {
    val drawable = effectView.drawable ?: return
    if (drawable.intrinsicWidth <= 0 || drawable.intrinsicHeight <= 0) return
    val a = if (points[0] <= points[2]) 0 else 2
    val b = if (a == 0) 2 else 0
    val dx = points[b] - points[a]
    val dy = points[b + 1] - points[a + 1]
    val width = hypot(dx, dy) * 2.0f
    if (!width.isFinite() || width < 1f) { hideTrackedEffect(); return }
    val pose = floatArrayOf(
      (points[0] + points[2]) / 2f,
      (points[1] + points[3]) / 2f,
      width,
      Math.toDegrees(atan2(dy, dx).toDouble()).toFloat()
    )
    lastPose?.let { old ->
      for (i in pose.indices) pose[i] = old[i] * 0.65f + pose[i] * 0.35f
    }
    lastPose = pose
    val scale = pose[2] / drawable.intrinsicWidth
    effectView.imageMatrix = Matrix().apply {
      postTranslate(-drawable.intrinsicWidth / 2f, -drawable.intrinsicHeight / 2f)
      postScale(scale, scale)
      postRotate(pose[3])
      postTranslate(pose[0], pose[1])
    }
    effectView.visibility = View.VISIBLE
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "start" -> startCamera(result)

      "stop" -> {
        stopPreview()
        result.success(null)
      }


      "setEffectBytes" -> {
        try {
          val bytes = call.arguments as ByteArray
          val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
          if (bmp != null) {
            effectView.setImageBitmap(bmp)
            hasEffect = true
            if (!trackFace) effectView.visibility = View.VISIBLE
            result.success(null)
          } else {
            hasEffect = false
            effectView.setImageDrawable(null)
            effectView.visibility = View.GONE
            result.error("INVALID_IMAGE", "Unable to decode effect image.", null)
          }
        } catch (e: Exception) {
          result.error("EFFECT_BYTES_FAILED", e.message, null)
        }
      }

      "clearEffect" -> {
        hasEffect = false
        effectView.setImageDrawable(null)
        hideTrackedEffect()
        result.success(null)
      }

      "dispose" -> {
        dispose()
        result.success(null)
      }

      else -> result.notImplemented()
    }
  }

  private fun startCamera(result: MethodChannel.Result) {
    Log.d(TAG, "startCamera() called")

    val activity = activityProvider()
    if (activity == null) {
      result.error("NO_ACTIVITY", "Activity is null.", null)
      return
    }

    val lifecycleOwner = activity as? LifecycleOwner
    if (lifecycleOwner == null) {
      result.error("NO_LIFECYCLE", "Activity is not a LifecycleOwner.", null)
      return
    }

    val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
      PackageManager.PERMISSION_GRANTED
    if (!granted) {
      result.error("NO_CAMERA_PERMISSION", "Camera permission not granted.", null)
      return
    }

    if (disposed) {
      result.error("DISPOSED", "Camera view was disposed.", null)
      return
    }
    stopPreview()
    val token = generation
    val future = ProcessCameraProvider.getInstance(context)
    future.addListener({
      try {
        if (disposed || token != generation) {
          result.error("CAMERA_CANCELLED", "Camera start was cancelled.", null)
          return@addListener
        }
        cameraProvider = future.get()

        val useCase = Preview.Builder().build().also {
          it.setSurfaceProvider(previewView.surfaceProvider)
        }

        val selector = CameraSelector.Builder()
          .requireLensFacing(CameraSelector.LENS_FACING_FRONT)
          .build()

        preview = useCase
        if (trackFace) {
          val viewport = previewView.viewPort ?: throw IllegalStateException("Camera preview is not laid out yet; retry start().")
          val imageAnalysis = ImageAnalysis.Builder()
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
            .build()
          analysis = imageAnalysis
          imageAnalysis.setAnalyzer(mainExecutor) { frame -> analyzeFace(frame, token) }
          val group = UseCaseGroup.Builder().setViewPort(viewport)
            .addUseCase(useCase).addUseCase(imageAnalysis).build()
          cameraProvider?.bindToLifecycle(lifecycleOwner, selector, group)
        } else {
          cameraProvider?.bindToLifecycle(lifecycleOwner, selector, useCase)
        }

        result.success(null)
      } catch (e: Exception) {
        stopPreview()
        result.error("CAMERA_START_FAILED", e.message, null)
      }
    }, ContextCompat.getMainExecutor(context))
  }
}
