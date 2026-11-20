package software.globus.flutter.core

import globus.glmap.GLMapTrackData
import io.flutter.plugin.common.BinaryMessenger
import java.util.WeakHashMap

/** Core-only protocol: a provider owns its source; callers own the returned track wrapper. */
interface NativeTrackSource { fun trackData(color: Int): GLMapTrackData }

/** Engine-scoped handoff of existing SDK resources, not a second geometry model. Main thread only. */
class CoreResources private constructor() {
    companion object {
        private val engines = WeakHashMap<BinaryMessenger, CoreResources>()
        fun forMessenger(messenger: BinaryMessenger) = engines.getOrPut(messenger) { CoreResources() }
        fun release(messenger: BinaryMessenger) { engines.remove(messenger)?.clear() }
    }
    private var nextId = 0L
    private val tracks = mutableMapOf<Long, NativeTrackSource>()
    fun addTrackSource(source:NativeTrackSource):Long { val id=++nextId; tracks[id]=source; return id }
    fun containsTrack(id:Long) = tracks.containsKey(id)
    fun removeTrackSource(id:Long) { tracks.remove(id) }
    fun trackData(id:Long,color:Int):GLMapTrackData =
        (tracks[id] ?: throw IllegalStateException("route_closed")).trackData(color)
    private fun clear() { tracks.clear() }
}
