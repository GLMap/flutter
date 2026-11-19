package software.globus.flutter.glmap;

import android.graphics.Bitmap;
import globus.glmap.GLMapAnimation;
import globus.glmap.GLMapDrawObject;
import globus.glmap.GLMapMarkerLayer;
import globus.glmap.GLMapVectorObject;
import globus.glmap.GLMapViewRenderer;
import globus.glmap.MapPoint;
import java.util.HashMap;
import software.globus.flutter.core.GLMapCoreNative;

/** Helpers the Dart layer calls through JNI. Main thread only. */
public final class GLMapNative {
    /** Callbacks implemented in Dart. The SDK calls Java adapters, never the Dart proxies themselves. */
    public interface IntCallback {
        void call(int value);
    }

    public interface BoolCallback {
        void call(boolean value);
    }

    public interface ObjectCallback {
        void call(Object value);
    }

    private static final HashMap<Long, GLMapFlutterView> views = new HashMap<>();

    private GLMapNative() {}

    /** Returns the native map view of a GLMap widget by the nativeId of its controller. */
    public static GLMapFlutterView mapView(long nativeId) { return views.get(nativeId); }

    static void setMapView(long nativeId, GLMapFlutterView view) {
        if (view == null) views.remove(nativeId);
        else views.put(nativeId, view);
    }

    public static void captureState(GLMapViewRenderer renderer, ObjectCallback callback) { renderer.captureState(callback::call); }

    public static void captureFrame(GLMapViewRenderer renderer, ObjectCallback callback) { renderer.captureFrameWhenFinish(callback::call); }

    public static void setMapDidMoveCallback(GLMapViewRenderer renderer, Runnable callback) {
        renderer.setMapDidMoveCallback(callback == null ? null : callback::run);
    }

    public static void setCenterTileStateChangedCallback(GLMapViewRenderer renderer, Runnable callback) {
        renderer.setCenterTileStateChangedCallback(callback == null ? null : callback::run);
    }

    public static void setVisibleTilesChangedCallback(GLMapViewRenderer renderer, ObjectCallback callback) {
        renderer.setVisibleTilesChangedCallback(callback == null ? null : callback::call);
    }

    public static void setCompletion(GLMapAnimation animation, BoolCallback callback) { animation.setCompletion(callback::call); }

    public static GLMapDrawObject.UpdateCompletion updateCompletion(IntCallback callback) { return callback::call; }

    /** Renders an SVG Flutter asset; a zero tint keeps the original colours. */
    public static Bitmap renderSvgAsset(String asset, double scale, int tint) { return GLMapCoreNative.renderSvgAsset(asset, scale, tint); }

    /** Vector objects of a marker layer near a point; maxDistance is in screen points. */
    public static GLMapVectorObject[] objectsNearPoint(GLMapMarkerLayer layer, GLMapViewRenderer renderer, double x, double y, double maxDistance) {
        Object[] found = layer.objectsNearPoint(renderer, new MapPoint(x, y), maxDistance);
        if (found == null) return new GLMapVectorObject[0];
        GLMapVectorObject[] result = new GLMapVectorObject[found.length];
        for (int i = 0; i < found.length; i++) result[i] = (GLMapVectorObject)found[i];
        return result;
    }
}
