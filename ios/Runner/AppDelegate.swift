import Flutter
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NetworkEvents") {
      FlutterEventChannel(name: "webview/network", binaryMessenger: registrar.messenger())
        .setStreamHandler(NetworkEvents())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: KoreanOcr.channelName) {
      KoreanOcr.register(with: registrar.messenger())
    }
  }
}

private final class NetworkEvents: NSObject, FlutterStreamHandler {
  private var monitor: NWPathMonitor?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    let path = NWPathMonitor()
    monitor = path
    path.pathUpdateHandler = { status in events(status.status == .satisfied) }
    path.start(queue: .main)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    monitor?.cancel()
    monitor = nil
    return nil
  }
}
