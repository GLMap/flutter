package software.globus.flutter.glmap

import android.content.Context
import android.graphics.SurfaceTexture
import android.view.TextureView
import android.view.View
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import software.globus.flutter.core.CoreResources

class GLMapPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        binding.platformViewRegistry.registerViewFactory("software.globus.glmap/view", Factory(binding.binaryMessenger))
    }
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}

    companion object {
        /** Returns the native map view of a Dart GLMapController by its nativeId, or null once the widget is removed. Main thread only. */
        @JvmStatic fun mapView(nativeId: Long): GLMapFlutterView? = GLMapNative.mapView(nativeId)
    }

    private class Factory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
            MapPlatformView(context, viewId, messenger, args as? Map<*, *>)
    }
}

private class MapPlatformView(context: Context, private val id: Int, messenger: BinaryMessenger, params: Map<*, *>?) : PlatformView {
    private val resources = CoreResources.forMessenger(messenger)
    private val map = GLMapFlutterView(context)
    private val nativeId = (params?.get("id") as? Number)?.toLong() ?: id.toLong()
    private var disposed = false

    init {
        // Texture composition needs invalidation even while the map is stationary.
        map.surfaceTextureListener = object : TextureView.SurfaceTextureListener by map.renderer {
            override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {
                map.renderer.onSurfaceTextureUpdated(surface)
                map.invalidate()
            }
        }
        map.contentDescription = "GLMap canvas"
        map.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        (params?.get("center") as? List<*>)?.let {
            map.renderer.setMapGeoCenterLatLon((it[0] as Number).toDouble(), (it[1] as Number).toDouble())
        }
        (params?.get("zoom") as? Number)?.let { map.renderer.mapZoom = it.toDouble() }
        GLMapNative.setMapView(nativeId, map)
        resources.registerMap(id, context.resources.displayMetrics.density.toDouble()) { reply ->
            if (!map.isAvailable || disposed) reply(Result.failure(IllegalStateException("map_unavailable")))
            else map.renderer.captureState { reply(Result.success(it)) }
        }
    }

    override fun getView(): View = map

    override fun dispose() {
        if (disposed) return
        disposed = true
        GLMapNative.setMapView(nativeId, null)
        resources.unregisterMap(id)
        // Callbacks may belong to a Dart isolate that no longer exists.
        map.setListener(null)
        map.renderer.setMapDidMoveCallback(null)
        map.renderer.setVisibleTilesChangedCallback(null)
        map.renderer.setCenterTileStateChangedCallback(null)
        map.dispose()
    }
}
