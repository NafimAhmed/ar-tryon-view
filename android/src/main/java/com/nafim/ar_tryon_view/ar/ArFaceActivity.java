package com.nafim.ar_tryon_view.ar;

import android.app.Activity;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.opengl.GLES20;
import android.opengl.GLSurfaceView;
import android.opengl.Matrix;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.TextView;

import com.google.ar.core.ArCoreApk;
import com.google.ar.core.AugmentedFace;
import com.google.ar.core.Camera;
import com.google.ar.core.CameraConfig;
import com.google.ar.core.CameraConfigFilter;
import com.google.ar.core.Config;
import com.google.ar.core.Frame;
import com.google.ar.core.Pose;
import com.google.ar.core.Session;
import com.google.ar.core.TrackingState;

import java.util.List;
import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

/** Independent native 3D face try-on screen; no plane hits or world anchors. */
public final class ArFaceActivity extends Activity implements GLSurfaceView.Renderer {
    private static final String TAG = "ArFaceActivity";
    private GLSurfaceView surface;
    private DisplayRotationHelper rotationHelper;
    private TextView status;
    private Session session;
    private boolean installRequested;
    private volatile boolean running;
    private boolean cameraTextureSet;
    private BackgroundRenderer background;
    private GlbRenderer model;
    private FaceDepthRenderer faceDepth;
    private AugmentedFace selectedFace;
    private String modelUri;
    private String region;
    private float size;
    private volatile float fitScale = 1f;
    private volatile float offsetX, offsetY, offsetZ, rotationX, rotationY, rotationZ;
    private boolean occlusion;
    private final float[] view = new float[16];
    private final float[] projection = new float[16];
    private final float[] poseMatrix = new float[16];
    private volatile String lastStatus = "";

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        modelUri = getIntent().getStringExtra("modelUri");
        region = getIntent().getStringExtra("region");
        size = getIntent().getFloatExtra("modelSizeM", 0.15f);
        offsetX = getIntent().getFloatExtra("offsetX", 0f);
        offsetY = getIntent().getFloatExtra("offsetY", 0.025f);
        offsetZ = getIntent().getFloatExtra("offsetZ", 0.06f);
        rotationX = getIntent().getFloatExtra("rotationX", 0f);
        rotationY = getIntent().getFloatExtra("rotationY", 0f);
        rotationZ = getIntent().getFloatExtra("rotationZ", 0f);
        occlusion = getIntent().getBooleanExtra("occlusion", false);

        rotationHelper = new DisplayRotationHelper(this);
        FrameLayout root = new FrameLayout(this);
        surface = new GLSurfaceView(this);
        surface.setPreserveEGLContextOnPause(true);
        surface.setEGLContextClientVersion(2);
        surface.setEGLConfigChooser(8, 8, 8, 8, 16, 0);
        surface.setRenderer(this);
        surface.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        root.addView(surface, new FrameLayout.LayoutParams(-1, -1));

        status = new TextView(this);
        status.setTextColor(Color.WHITE);
        status.setTextSize(16f);
        status.setPadding(24, 18, 24, 18);
        status.setBackgroundColor(Color.argb(180, 0, 0, 0));
        status.setText("Starting 3D Face AR…");
        FrameLayout.LayoutParams top = new FrameLayout.LayoutParams(-1, -2, Gravity.TOP);
        top.setMargins(16, 30, 16, 0);
        root.addView(status, top);

        Button close = new Button(this);
        close.setText("CLOSE FACE AR");
        close.setOnClickListener(v -> finish());
        FrameLayout.LayoutParams bottom = new FrameLayout.LayoutParams(-2, -2,
                Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        bottom.bottomMargin = 40;
        android.widget.LinearLayout controls = new android.widget.LinearLayout(this);
        controls.setOrientation(android.widget.LinearLayout.VERTICAL);
        controls.setBackgroundColor(Color.argb(175, 0, 0, 0));
        android.widget.LinearLayout row = new android.widget.LinearLayout(this);
        Button fit = new Button(this);
        fit.setText("Fit model");
        row.addView(fit);
        row.addView(close);
        android.widget.LinearLayout panel = new android.widget.LinearLayout(this);
        panel.setOrientation(android.widget.LinearLayout.VERTICAL);
        panel.setVisibility(android.view.View.GONE);
        fit.setOnClickListener(v -> panel.setVisibility(panel.getVisibility() == android.view.View.GONE
                ? android.view.View.VISIBLE : android.view.View.GONE));
        String[] axes = {"Size", "X", "Y", "Z", "Pitch", "Yaw", "Roll"};
        float[] initial = {1f, offsetX, offsetY, offsetZ, rotationX, rotationY, rotationZ};
        android.widget.SeekBar[] bars = new android.widget.SeekBar[axes.length];
        for (int i = 0; i < axes.length; ++i) {
            final int index = i;
            android.widget.LinearLayout line = new android.widget.LinearLayout(this);
            TextView label = new TextView(this);
            label.setTextColor(Color.WHITE);
            label.setWidth((int) (112 * getResources().getDisplayMetrics().density));
            line.addView(label);
            android.widget.SeekBar bar = new android.widget.SeekBar(this);
            bars[i] = bar;
            bar.setMax(200);
            bar.setOnSeekBarChangeListener(new android.widget.SeekBar.OnSeekBarChangeListener() {
                public void onStartTrackingTouch(android.widget.SeekBar v) {}
                public void onStopTrackingTouch(android.widget.SeekBar v) {}
                public void onProgressChanged(android.widget.SeekBar v, int value, boolean user) {
                    float delta = (value - 100) / 100f;
                    float n = initial[index] + delta * (index == 0 ? .8f : index <= 3 ? .1f : 180f);
                    switch (index) {
                        case 0: fitScale = n; break;
                        case 1: offsetX = n; break;
                        case 2: offsetY = n; break;
                        case 3: offsetZ = n; break;
                        case 4: rotationX = n; break;
                        case 5: rotationY = n; break;
                        case 6: rotationZ = n; break;
                    }
                    label.setText(String.format(java.util.Locale.ROOT, "  %s %.3f", axes[index], index == 0 ? size * n : n));
                }
            });
            bar.setProgress(100);
            line.addView(bar, new android.widget.LinearLayout.LayoutParams(0, -2, 1));
            panel.addView(line);
        }
        Button reset = new Button(this);
        reset.setText("Reset");
        reset.setOnClickListener(v -> { for (android.widget.SeekBar bar : bars) bar.setProgress(100); });
        row.addView(reset);
        controls.addView(panel);
        controls.addView(row);
        root.addView(controls, bottom);
        setContentView(root);
    }

    @Override protected void onResume() {
        super.onResume();
        if (!CameraPermissionHelper.hasCameraPermission(this)) {
            CameraPermissionHelper.requestCameraPermission(this);
            return;
        }
        resumeAr();
    }

    private void resumeAr() {
        if (running || isFinishing()) return;
        try {
            if (session == null) {
                if (ArCoreApk.getInstance().requestInstall(this, !installRequested)
                        == ArCoreApk.InstallStatus.INSTALL_REQUESTED) {
                    installRequested = true;
                    showStatus("Install or update Google Play Services for AR.");
                    return;
                }
                session = new Session(this);
                CameraConfigFilter filter = new CameraConfigFilter(session)
                        .setFacingDirection(CameraConfig.FacingDirection.FRONT);
                List<CameraConfig> configs = session.getSupportedCameraConfigs(filter);
                if (configs.isEmpty()) {
                    throw new IllegalStateException("No ARCore front camera configuration available.");
                }
                session.setCameraConfig(configs.get(0));
                Config config = session.getConfig();
                config.setAugmentedFaceMode(Config.AugmentedFaceMode.MESH3D);
                config.setPlaneFindingMode(Config.PlaneFindingMode.DISABLED);
                config.setLightEstimationMode(Config.LightEstimationMode.DISABLED);
                config.setDepthMode(Config.DepthMode.DISABLED);
                config.setInstantPlacementMode(Config.InstantPlacementMode.DISABLED);
                session.configure(config);
            }
            session.resume();
            cameraTextureSet = false;
            selectedFace = null;
            rotationHelper.onResume();
            running = true;
            surface.onResume();
            showStatus("Face AR: look into the front camera.");
        } catch (Exception e) {
            Log.e(TAG, "Unable to start Face AR", e);
            if (session != null) {
                session.close();
                session = null;
            }
            showStatus("Face AR unavailable: " + e.getMessage());
        }
    }

    @Override protected void onPause() {
        if (running) {
            running = false;
            rotationHelper.onPause();
            surface.onPause();
            if (session != null) session.pause();
        }
        super.onPause();
    }

    @Override protected void onDestroy() {
        if (session != null) {
            session.close();
            session = null;
        }
        super.onDestroy();
    }

    @Override public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        if (!CameraPermissionHelper.isCameraPermissionRequest(code)) return;
        if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) {
            resumeAr();
        } else {
            showStatus("Camera permission is required for Face AR.");
        }
    }

    @Override public void onSurfaceCreated(GL10 gl, EGLConfig config) {
        GLES20.glClearColor(0f, 0f, 0f, 1f);
        GLES20.glEnable(GLES20.GL_DEPTH_TEST);
        GLES20.glDepthFunc(GLES20.GL_LEQUAL);
        background = new BackgroundRenderer();
        background.createOnGlThread();
        model = new GlbRenderer();
        try {
            model.createOnGlThread(getContentResolver().openInputStream(Uri.parse(modelUri)), size, true);
        } catch (Exception e) {
            Log.e(TAG, "Cannot open face GLB", e);
            showStatus("Cannot open selected GLB: " + e.getMessage());
        }
        if (occlusion) {
            faceDepth = new FaceDepthRenderer();
            faceDepth.createOnGlThread();
        }
        cameraTextureSet = false;
    }

    @Override public void onSurfaceChanged(GL10 gl, int width, int height) {
        GLES20.glViewport(0, 0, width, height);
        rotationHelper.onSurfaceChanged(width, height);
    }

    @Override public void onDrawFrame(GL10 gl) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT | GLES20.GL_DEPTH_BUFFER_BIT);
        if (!running || session == null || background == null) return;
        try {
            rotationHelper.updateSessionIfNeeded(session);
            if (!cameraTextureSet) {
                session.setCameraTextureName(background.getTextureId());
                cameraTextureSet = true;
            }
            Frame frame = session.update();
            if (frame.getTimestamp() == 0) return;
            background.draw(frame);

            // Front-camera Camera.getTrackingState() is always PAUSED.
            // Track the AugmentedFace itself, never create an Anchor.
            if (selectedFace == null || selectedFace.getTrackingState() != TrackingState.TRACKING) {
                selectedFace = null;
                for (AugmentedFace face : session.getAllTrackables(AugmentedFace.class)) {
                    if (face.getTrackingState() == TrackingState.TRACKING) {
                        selectedFace = face;
                        break;
                    }
                }
            }
            if (model == null || !model.isReady()) {
                showStatus("GLB not ready: " + (model == null ? "loading" : model.getErrorMessage()));
                return;
            }
            if (selectedFace == null) {
                showStatus("Looking for a face… Keep your face visible in good light.");
                return;
            }

            Camera camera = frame.getCamera();
            camera.getViewMatrix(view, 0);
            // ARCore already mirrors front-camera projection and background.
            camera.getProjectionMatrix(projection, 0, 0.01f, 10f);
            if (faceDepth != null) faceDepth.draw(selectedFace, view, projection);

            getFacePose(selectedFace).toMatrix(poseMatrix, 0);
            Matrix.translateM(poseMatrix, 0, offsetX, offsetY, offsetZ);
            Matrix.rotateM(poseMatrix, 0, rotationX, 1f, 0f, 0f);
            Matrix.rotateM(poseMatrix, 0, rotationY, 0f, 1f, 0f);
            Matrix.rotateM(poseMatrix, 0, rotationZ, 0f, 0f, 1f);
            float scale = fitScale;
            Matrix.scaleM(poseMatrix, 0, scale, scale, scale);
            model.drawAtTransform(poseMatrix, view, projection);
            showStatus("Face tracked ✓  Move your head to preview the 3D model.");
        } catch (Exception e) {
            Log.e(TAG, "Face AR frame error", e);
            showStatus("Face AR tracking error: " + e.getMessage());
        }
    }

    private Pose getFacePose(AugmentedFace face) {
        if ("noseTip".equals(region)) return face.getRegionPose(AugmentedFace.RegionType.NOSE_TIP);
        if ("foreheadLeft".equals(region)) return face.getRegionPose(AugmentedFace.RegionType.FOREHEAD_LEFT);
        if ("foreheadRight".equals(region)) return face.getRegionPose(AugmentedFace.RegionType.FOREHEAD_RIGHT);
        return face.getCenterPose();
    }

    private void showStatus(String text) {
        if (text.equals(lastStatus)) return;
        lastStatus = text;
        runOnUiThread(() -> {
            if (!isFinishing() && !isDestroyed() && text.equals(lastStatus)) {
                status.setText(text);
            }
        });
    }
}
