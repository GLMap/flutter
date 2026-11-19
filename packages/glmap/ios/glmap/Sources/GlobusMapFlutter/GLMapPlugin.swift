import Flutter
import UIKit
import GLMap
import GLMapCore
import GLMapSwift
import GLMapFlutterNative
import glmap_core

public class GLMapPluginImplementation: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        registrar.register(MapFactory(messenger: registrar.messenger()), withId: "software.globus.glmap/view")
    }
}

private final class MapFactory: NSObject, FlutterPlatformViewFactory {
    let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        MapPlatformView(frame: frame, id: viewId, messenger: messenger, params: args as? [String: Any] ?? [:])
    }
}

private final class MapPlatformView: NSObject, FlutterPlatformView {
    private let resources: CoreResources
    private let id: Int64
    private let nativeId: Int64
    private let map: GLMapFlutterView

    init(frame: CGRect, id: Int64, messenger: FlutterBinaryMessenger, params: [String: Any]) {
        self.id = id
        self.nativeId = (params["id"] as? NSNumber)?.int64Value ?? id
        self.resources = CoreResources.forMessenger(messenger)
        map = GLMapFlutterView(frame: frame)
        super.init()
        map.isAccessibilityElement = true
        map.accessibilityIdentifier = "GLMap canvas"
        map.accessibilityLabel = "GLMap canvas"
        if let path = GLMapManager.shared.resourcesBundle.path(forResource: "DefaultStyle", ofType: "bundle"),
           let style = try? GLMapStyleParser(paths: [path]).parseFromResources() {
            map.setStyle(style)
        }
        if let center = params["center"] as? [NSNumber], center.count == 2 {
            map.mapGeoCenter = GLMapGeoPoint(lat: center[0].doubleValue, lon: center[1].doubleValue)
        }
        if let zoom = params["zoom"] as? NSNumber { map.mapZoomLevel = zoom.doubleValue }
        GLMapFlutterNative.setMapView(map, forId: nativeId)
        resources.registerMap(id) { [weak map] reply in
            guard let map, map.window != nil else { reply(.failure(NSError(domain: "map_unavailable", code: 1))); return }
            map.captureState { reply(.success($0)) }
        }
    }

    func view() -> UIView { map }

    deinit {
        GLMapFlutterNative.setMapView(nil, forId: nativeId)
        resources.unregisterMap(id)
        map.clearBlocks()
    }
}

@_cdecl("GlobusFlutterMapRegister")
public func registerMapPlugin(_ pointer: UnsafeMutableRawPointer) {
    let registrar = Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() as! FlutterPluginRegistrar
    GLMapPluginImplementation.register(with: registrar)
}
