import Flutter
import GLMapCore

/// Engine-scoped ownership/handoff of existing native SDK resources. Main queue only.
public final class CoreResources {
    private static var engines:[ObjectIdentifier:CoreResources]=[:]
    public static func forMessenger(_ messenger:FlutterBinaryMessenger)->CoreResources {
        let key=ObjectIdentifier(messenger as AnyObject)
        if let value=engines[key] { return value }
        let value=CoreResources(); engines[key]=value; return value
    }
    public static func release(_ messenger:FlutterBinaryMessenger) {
        engines.removeValue(forKey:ObjectIdentifier(messenger as AnyObject))?.clear()
    }
    private var nextId:Int64=0
    private var tracks:[Int64:(GLMapColor)->GLMapTrackData?]=[:]
    public func addTrackSource(_ source:@escaping (GLMapColor)->GLMapTrackData?)->Int64 {
        nextId += 1; tracks[nextId]=source; return nextId
    }
    public func removeTrackSource(_ id:Int64) { tracks.removeValue(forKey:id) }
    public func trackData(_ id:Int64,color:GLMapColor)->GLMapTrackData? { tracks[id]?(color) }
    public func containsTrack(_ id:Int64)->Bool { tracks[id] != nil }
    private func clear() { tracks.removeAll() }
}
