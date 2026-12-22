package hit.coder.ttsaudioquanhonngontinh

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel

class NetworkEvents : FlutterPlugin, EventChannel.StreamHandler {
    private lateinit var channel: EventChannel
    private lateinit var manager: ConnectivityManager
    private val main = Handler(Looper.getMainLooper())
    private var callback: ConnectivityManager.NetworkCallback? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        manager = binding.applicationContext.getSystemService(ConnectivityManager::class.java)
        channel = EventChannel(binding.binaryMessenger, "webview/network")
        channel.setStreamHandler(this)
    }

    @android.annotation.TargetApi(24)
    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val listener = object : ConnectivityManager.NetworkCallback() {
            fun update() {
                main.post {
                    if (callback !== this) return@post
                    val caps = manager.getNetworkCapabilities(manager.activeNetwork)
                    events.success(caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true)
                }
            }
            override fun onLost(network: Network) = update()
            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = update()
        }
        manager.registerDefaultNetworkCallback(listener)
        callback = listener
        listener.update()
    }

    override fun onCancel(arguments: Any?) {
        callback?.let { manager.unregisterNetworkCallback(it) }
        callback = null
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        onCancel(null)
        channel.setStreamHandler(null)
    }
}
