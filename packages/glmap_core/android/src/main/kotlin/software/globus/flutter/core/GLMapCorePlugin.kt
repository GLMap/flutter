package software.globus.flutter.core
import io.flutter.embedding.engine.plugins.FlutterPlugin
class GLMapCorePlugin: FlutterPlugin {
    override fun onAttachedToEngine(binding:FlutterPlugin.FlutterPluginBinding) {
        val assets=binding.flutterAssets
        GLMapCoreNative.attach(binding.applicationContext) { assets.getAssetFilePathByName(it) }
    }
    override fun onDetachedFromEngine(binding:FlutterPlugin.FlutterPluginBinding) { CoreResources.release(binding.binaryMessenger) }
}
