package com.example.luma_mobile

import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var previewPlayer: MediaPlayer? = null
    private lateinit var previewChannel: MethodChannel

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        previewChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "luma/audio_preview")
        previewChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("invalid_path", "No recording was selected.", null)
                    } else {
                        try {
                            releasePreview()
                            val player = MediaPlayer()
                            previewPlayer = player
                            player.setDataSource(path)
                            player.setOnCompletionListener {
                                releasePreview()
                                previewChannel.invokeMethod("completed", null)
                            }
                            player.prepare()
                            player.start()
                            result.success(null)
                        } catch (error: Exception) {
                            releasePreview()
                            result.error("playback_failed", "This audio could not be played.", null)
                        }
                    }
                }
                "stop" -> {
                    releasePreview()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun releasePreview() {
        previewPlayer?.release()
        previewPlayer = null
    }

    override fun onDestroy() {
        releasePreview()
        super.onDestroy()
    }
}
