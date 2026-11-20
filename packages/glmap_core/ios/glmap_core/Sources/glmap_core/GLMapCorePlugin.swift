import Flutter
import GLMapCore
import GLMapCoreSwift

public final class GLMapCorePlugin: NSObject, FlutterPlugin {
    public static func register(with registrar:FlutterPluginRegistrar) { registrar.publish(GLMapCorePlugin()) }
    public func detachFromEngine(for registrar:FlutterPluginRegistrar) { CoreResources.release(registrar.messenger()) }
}

/// Activates the SDK with the world map, fonts and default style bundled with the Swift package.
@_cdecl("GlobusFlutterCoreActivate")
public func activateCore(_ apiKey: UnsafePointer<CChar>) -> Bool {
    GLMapManager.activate(apiKey: String(cString: apiKey))
}
