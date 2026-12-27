package iq.maksaab.play_integrity

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class PlayIntegrityPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "iq.maksaab/play_integrity")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "requestToken") return result.notImplemented()
        val nonce = call.argument<String>("nonce")
        val project = call.argument<Number>("project")?.toLong()
        if (nonce == null || project == null) return result.error("bad_args", "nonce and project required", null)
        val request = IntegrityTokenRequest.builder()
            .setNonce(nonce)
            .setCloudProjectNumber(project)
            .build()
        IntegrityManagerFactory.create(context)
            .requestIntegrityToken(request)
            .addOnSuccessListener { result.success(it.token()) }
            .addOnFailureListener { result.error("integrity_failed", it.message, null) }
    }
}
