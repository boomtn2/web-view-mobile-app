package com.example.webview

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity (là một FlutterActivity) để nghe truyện chạy nền dùng chung Flutter engine.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Giọng ViFastTts cần đường dẫn thật tới ONNX Runtime của sherpa-onnx (libonnxruntime.so).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "webview/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "nativeLibraryDir" -> result.success(applicationInfo.nativeLibraryDir)
                else -> result.notImplemented()
            }
        }
    }
}
