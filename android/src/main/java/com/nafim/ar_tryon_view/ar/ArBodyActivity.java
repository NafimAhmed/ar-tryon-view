package com.nafim.ar_tryon_view.ar;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.webkit.PermissionRequest;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.WebSettings;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.Toast;
import android.view.ViewGroup;
import io.flutter.FlutterInjector;
import org.json.JSONObject;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Collections;

/** Isolated, experimental MediaPipe/Three.js body tracking screen. */
public final class ArBodyActivity extends Activity {
    private static final String ORIGIN = "https://appassets.androidplatform.net";
    private static final String PAGE = ORIGIN + "/tryon/ar.html?mode=body&native=true";
    private static final String MODEL = ORIGIN + "/tryon/model.glb";
    private static final int CAMERA = 4912;
    private WebView web;
    private Uri modelUri;
    private boolean loaded;
    private boolean resumed;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String uri = getIntent().getStringExtra("modelUri");
        if (uri == null) { finish(); return; }
        modelUri = Uri.parse(uri);
        if (!"content".equals(modelUri.getScheme()) && !"file".equals(modelUri.getScheme())) {
            Toast.makeText(this, "Select or download a local GLB first.", Toast.LENGTH_LONG).show();
            finish(); return;
        }
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        Button close = new Button(this);
        close.setText("Close Body AR");
        close.setOnClickListener(v -> finish());
        root.addView(close, new LinearLayout.LayoutParams(-1, -2));
        web = new WebView(this);
        root.addView(web, new LinearLayout.LayoutParams(-1, 0, 1));
        setContentView(root);
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setMediaPlaybackRequiresUserGesture(false);
        web.setWebChromeClient(new WebChromeClient() {
            @Override public void onPermissionRequest(PermissionRequest request) {
                runOnUiThread(() -> {
                    if (resumed && ORIGIN.equals(request.getOrigin().toString().replaceAll("/$", ""))
                            && checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
                        for (String resource : request.getResources()) {
                            if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(resource)) {
                                request.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
                                return;
                            }
                        }
                    }
                    request.deny();
                });
            }
        });
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return request.isForMainFrame() && !PAGE.equals(request.getUrl().toString());
            }
            @Override public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                Uri u = request.getUrl();
                if (!"https".equals(u.getScheme()) || !"appassets.androidplatform.net".equals(u.getHost())) return null;
                try {
                    if ("/tryon/ar.html".equals(u.getPath())) {
                        String key = FlutterInjector.instance().flutterLoader()
                                .getLookupKeyForAsset("web/ar.html", "ar_tryon_view");
                        return response("text/html", "UTF-8", getAssets().open(key));
                    }
                    if ("/tryon/model.glb".equals(u.getPath())) {
                        InputStream in = getContentResolver().openInputStream(modelUri);
                        if (in != null) return response("model/gltf-binary", null, in);
                    }
                } catch (Exception ignored) { }
                return new WebResourceResponse("text/plain", "UTF-8", 404, "Not Found",
                        Collections.emptyMap(), new ByteArrayInputStream(new byte[0]));
            }
            @Override public void onPageFinished(WebView view, String url) {
                if (!PAGE.equals(url) || loaded) return;
                loaded = true;
                JSONObject options = new JSONObject();
                try {
                    options.put("modelUri", MODEL);
                    options.put("target", getIntent().getStringExtra("target"));
                    options.put("camera", getIntent().getStringExtra("camera"));
                    options.put("modelSizeM", getIntent().getFloatExtra("modelSizeM", 0.055f));
                    for (String key : new String[]{"offsetX","offsetY","offsetZ","rotationX","rotationY","rotationZ"}) {
                        options.put(key, getIntent().getFloatExtra(key, 0f));
                    }
                } catch (Exception error) {
                    Toast.makeText(ArBodyActivity.this, "Invalid model parameters", Toast.LENGTH_LONG).show();
                    return;
                }
                view.evaluateJavascript("(function(){let n=0;const data=" + options +
                        ";const timer=setInterval(()=>{if(window.arBodyLoad){clearInterval(timer);window.arBodyLoad(data);}else if(++n>100){clearInterval(timer);document.getElementById('status').textContent='Update Android System WebView and check network access.';}},100);})()", null);
            }
        });
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            web.loadUrl(PAGE);
        } else {
            requestPermissions(new String[]{Manifest.permission.CAMERA}, CAMERA);
        }
    }

    private static WebResourceResponse response(String mime, String encoding, InputStream in) {
        return new WebResourceResponse(mime, encoding, in);
    }

    @Override public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grants) {
        super.onRequestPermissionsResult(requestCode, permissions, grants);
        if (requestCode != CAMERA) return;
        if (grants.length > 0 && grants[0] == PackageManager.PERMISSION_GRANTED) web.loadUrl(PAGE);
        else { Toast.makeText(this, "Camera permission is required.", Toast.LENGTH_LONG).show(); finish(); }
    }

    @Override protected void onResume() {
        super.onResume(); resumed = true;
        if (web != null) web.onResume();
    }

    @Override protected void onPause() {
        resumed = false;
        if (web != null) {
            web.evaluateJavascript("window.arBodyStop && window.arBodyStop()", null);
            web.onPause();
        }
        super.onPause();
    }

    @Override protected void onDestroy() {
        if (web != null) {
            web.evaluateJavascript("window.arBodyDispose && window.arBodyDispose()", null);
            web.stopLoading();
            web.loadUrl("about:blank");
            if (web.getParent() instanceof ViewGroup) ((ViewGroup)web.getParent()).removeView(web);
            web.destroy(); web = null;
        }
        super.onDestroy();
    }
}
