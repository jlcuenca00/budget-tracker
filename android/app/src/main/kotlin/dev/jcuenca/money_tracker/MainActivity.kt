package dev.jcuenca.money_tracker

import android.content.Intent
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val backupDocuments = BackupDocuments(this)
    private var soundPool: SoundPool? = null
    private val sounds = mutableMapOf<String, Int>()
    private val ready = mutableSetOf<Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        backupDocuments.register(MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "money_tracker/documents"
        ))
        val pool = SoundPool.Builder().setMaxStreams(4)
            .setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            .build()
        soundPool = pool
        pool.setOnLoadCompleteListener { _, id, status ->
            if (status == 0) ready.add(id)
        }
        val loader = FlutterInjector.instance().flutterLoader()
        for (event in listOf("tap", "expense", "income")) {
            try {
                val asset = loader.getLookupKeyForAsset("assets/audio/$event.wav")
                assets.openFd(asset).use { descriptor ->
                    sounds[event] = pool.load(descriptor, 1)
                }
            } catch (_: Exception) {
                // Optional feedback must never prevent opening the ledger.
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "money_tracker/feedback")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val id = sounds[call.arguments as? String]
                    if (id != null && ready.contains(id)) {
                        soundPool?.play(id, 0.65f, 0.65f, 1, 0, 1f)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!backupDocuments.receive(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        sounds.clear()
        ready.clear()
        super.onDestroy()
    }
}
