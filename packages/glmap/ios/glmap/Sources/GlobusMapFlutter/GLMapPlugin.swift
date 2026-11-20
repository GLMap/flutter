import Flutter
import UIKit
import GLMap
import GLMapCore
import GLMapSwift
import GLMapFlutterNative

public class GLMapPluginImplementation: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        registrar.register(MapFactory(), withId: "software.globus.glmap/view")
    }
}

private final class MapFactory: NSObject, FlutterPlatformViewFactory {
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        MapPlatformView(frame: frame, id: viewId, params: args as? [String: Any] ?? [:])
    }
}

private final class MapPlatformView: NSObject, FlutterPlatformView {
    private let nativeId: Int64
    private let map: GLMapFlutterView

    init(frame: CGRect, id: Int64, params: [String: Any]) {
        self.nativeId = (params["id"] as? NSNumber)?.int64Value ?? id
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
    }

    func view() -> UIView { map }

    deinit {
        GLMapFlutterNative.setMapView(nil, forId: nativeId)
        map.clearBlocks()
    }
}

@_cdecl("GlobusFlutterMapRegister")
public func registerMapPlugin(_ pointer: UnsafeMutableRawPointer) {
    let registrar = Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() as! FlutterPluginRegistrar
    GLMapPluginImplementation.register(with: registrar)
}
