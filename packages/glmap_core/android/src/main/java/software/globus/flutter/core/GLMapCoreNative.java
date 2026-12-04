package software.globus.flutter.core;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import globus.glmap.GLMapBBox;
import globus.glmap.GLMapDownloadTask;
import globus.glmap.GLMapError;
import globus.glmap.GLMapInfo;
import globus.glmap.GLMapManager;
import globus.glmap.GLMapStyleParser;
import globus.glmap.GLMapTrackData;
import globus.glmap.GLMapVectorObject;
import globus.glmap.GeometryBuilder;
import globus.glmap.MapPoint;
import globus.glmap.SVGRender;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicBoolean;

/** Helpers the Dart layer calls through JNI. Main thread only. */
public final class GLMapCoreNative {
    /** Maps a Flutter asset name to its path inside the APK assets. */
    public interface AssetKeys {
        String key(String asset);
    }

    /** Callbacks implemented in Dart. The SDK calls Java adapters, never the Dart proxies themselves. */
    public interface MapListCallback {
        void call(boolean listUpdated, GLMapError error);
    }

    public interface FloatCallback {
        void call(float value);
    }

    public interface DownloadEvents {
        void progress(long total, long downloaded, double speed);

        void finished(GLMapError error);
    }

    public interface TileCallback {
        void call(long tile, GLMapError error);
    }

    public interface StateEvents {
        void stateChanged(GLMapInfo map);

        /** A download task event: 0 started, 1 progress, 2 finished. */
        void downloadTask(int event, GLMapDownloadTask task);
    }

    private static Context context;
    private static AssetKeys keys;
    private static boolean initialized;

    private GLMapCoreNative() {}

    public static void attach(Context applicationContext, AssetKeys assetKeys) {
        context = applicationContext;
        keys = assetKeys;
    }

    public static boolean initialize(String apiKey) {
        boolean result = GLMapManager.Initialize(context, apiKey, null);
        if (result) initialized = true;
        return result;
    }

    public static boolean isInitialized() { return initialized; }

    /** The file a Flutter asset is copied to. Copies it when asked to and the copy is older than the installed application; null when that fails. */
    public static String assetFile(String asset, boolean copy) {
        try {
            String key = keys.key(asset);
            File root = new File(context.getFilesDir(), "glmap-assets").getCanonicalFile();
            File file = new File(root, key).getCanonicalFile();
            if (!file.getPath().startsWith(root.getPath() + File.separator)) return null;
            if (!copy) return file.getPath();
            long installed = context.getPackageManager().getPackageInfo(context.getPackageName(), 0).lastUpdateTime;
            if (file.isFile() && file.lastModified() >= installed) return file.getPath();
            File directory = file.getParentFile();
            if (!directory.isDirectory() && !directory.mkdirs()) return null;
            File temporary = File.createTempFile("dataset-", ".tmp", directory);
            try (InputStream input = context.getAssets().open(key); OutputStream output = new FileOutputStream(temporary)) {
                byte[] buffer = new byte[65536];
                for (int read; (read = input.read(buffer)) > 0;) output.write(buffer, 0, read);
            } catch (IOException error) {
                temporary.delete();
                return null;
            }
            if (temporary.renameTo(file)) return file.getPath();
            temporary.delete();
            return null;
        } catch (Exception error) {
            return null;
        }
    }

    public static void updateMapList(MapListCallback callback) { GLMapManager.UpdateMapList(callback::call); }

    public static void elevationAtPoint(double lat, double lon, FloatCallback callback) { GLMapManager.ElevationAtPointAsync(lat, lon, callback::call); }

    /** Downloads a data set of a bounding box into a file; returns the task id for GLMapManager.CancelDownloadTask. */
    public static long downloadDataSet(int dataSet, String path, GLMapBBox bbox, DownloadEvents events) {
        return GLMapManager.DownloadDataSet(dataSet, path, bbox, new GLMapManager.DownloadCallback() {
            @Override
            public void onProgress(long totalSize, long downloadedSize, double downloadSpeed) {
                events.progress(totalSize, downloadedSize, downloadSpeed);
            }

            @Override
            public void onFinished(GLMapError error) {
                events.finished(error);
            }
        });
    }

    /** Caches tiles, reporting each one, until the returned flag is passed to cancelTiles. */
    @SuppressWarnings("deprecation")
    public static Object cacheTiles(long[] tiles, TileCallback callback) {
        AtomicBoolean cancelled = new AtomicBoolean();
        GLMapManager.CacheTiles(tiles, new GLMapManager.TileDownloadProgress() {
            @Override
            public boolean onSuccess(long tile) {
                return report(tile, null);
            }

            @Override
            public boolean onError(long tile, GLMapError error) {
                return report(tile, error);
            }

            private boolean report(long tile, GLMapError error) {
                if (cancelled.get()) return false;
                callback.call(tile, error);
                return true;
            }
        });
        return cancelled;
    }

    public static void cancelTiles(Object request) { ((AtomicBoolean)request).set(true); }

    /** Forwards map state and download task events until the returned listener is passed to removeStateListener. */
    public static Object addStateListener(StateEvents events) {
        GLMapManager.StateListener listener = new GLMapManager.StateListener() {
            @Override
            public void onStartDownloading(GLMapDownloadTask task) {
                events.downloadTask(0, task);
            }

            @Override
            public void onDownloadProgress(GLMapDownloadTask task) {
                events.downloadTask(1, task);
            }

            @Override
            public void onFinishDownloading(GLMapDownloadTask task) {
                events.downloadTask(2, task);
            }

            @Override
            public void onStateChanged(GLMapInfo map, int dataSet) {
                events.stateChanged(map);
            }
        };
        GLMapManager.addStateListener(listener);
        return listener;
    }

    public static void removeStateListener(Object listener) { GLMapManager.removeStateListener((GLMapManager.StateListener)listener); }

    /** Java equality, which compares the native objects of SDK wrappers. */
    public static boolean same(Object first, Object second) { return first == second || (first != null && first.equals(second)); }

    public static int hash(Object object) { return object.hashCode(); }

    public static float density() { return context.getResources().getDisplayMetrics().density; }

    public static Bitmap decodeBitmap(byte[] data) { return BitmapFactory.decodeByteArray(data, 0, data.length); }

    /** Creates a bitmap from premultiplied RGBA bytes. */
    public static Bitmap bitmapFromRgba(byte[] rgba, int width, int height) {
        Bitmap bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
        bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba));
        return bitmap;
    }

    public static Bitmap scaleBitmap(Bitmap bitmap, int width, int height) {
        return Bitmap.createScaledBitmap(bitmap, width, height, true);
    }

    public static byte[] encodePng(Bitmap bitmap) {
        ByteArrayOutputStream stream = new ByteArrayOutputStream();
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream);
        return stream.toByteArray();
    }

    /** Renders an SVG Flutter asset; a zero tint keeps the original colours. */
    public static Bitmap renderSvgAsset(String asset, double scale, int tint) {
        return SVGRender.render(context.getAssets(), keys.key(asset), tint == 0 ? SVGRender.transform(scale) : SVGRender.transform(scale, tint));
    }

    /** Copies points [start, start + count) as packed x, y pairs. */
    public static double[] points(GLMapVectorObject object, int start, int count) {
        double[] result = new double[count * 2];
        MapPoint point = new MapPoint();
        for (int i = 0; i < count; i++) {
            object.getPointAtIndex(start + i, point);
            result[i * 2] = point.x;
            result[i * 2 + 1] = point.y;
        }
        return result;
    }

    /** Adds a line from packed x, y pairs in internal map units. */
    public static void addLine(GeometryBuilder builder, double[] xy) {
        MapPoint[] points = new MapPoint[xy.length / 2];
        for (int i = 0; i < points.length; i++) points[i] = new MapPoint(xy[i * 2], xy[i * 2 + 1]);
        builder.addLine(points);
    }

    /** Builds track data from packed pairs: x, y in internal map units, or latitude, longitude when geo is set. A pair that is not finite starts a new segment. */
    public static GLMapTrackData trackData(double[] pairs, int[] colors, boolean geo) {
        return new GLMapTrackData((index, nativePoint) -> {
            double first = pairs[index * 2], second = pairs[index * 2 + 1];
            int color = colors[colors.length == 1 ? 0 : index];
            if (!Double.isFinite(first) || !Double.isFinite(second)) GLMapTrackData.setPointData(nativePoint, -1, -1, color);
            else if (geo) GLMapTrackData.setPointDataGeo(nativePoint, first, second, color);
            else GLMapTrackData.setPointData(nativePoint, (int)first, (int)second, color);
        }, pairs.length / 2);
    }

    /** Ordered resource locations of a style parser. */
    public static final class StyleResources implements GLMapStyleParser.ResourceLoadCallback {
        private final List<String> assets = new ArrayList<>();
        private final List<Boolean> files = new ArrayList<>();

        /** Adds a directory inside the APK assets. */
        public void addApkDirectory(String directory) {
            assets.add(directory);
            files.add(false);
        }

        /** Adds a Flutter asset directory. */
        public void addAssetDirectory(String directory) { addApkDirectory(keys.key(directory)); }

        /** Adds a file system directory. */
        public void addDirectory(String path) {
            assets.add(path);
            files.add(true);
        }

        @Override
        public byte[] loadResource(String name) {
            for (int i = 0; i < assets.size(); i++) {
                try (InputStream stream = files.get(i) ? new FileInputStream(new File(assets.get(i), name)) : context.getAssets().open(assets.get(i) + "/" + name)) {
                    ByteArrayOutputStream result = new ByteArrayOutputStream();
                    byte[] buffer = new byte[16384];
                    for (int read; (read = stream.read(buffer)) > 0;) result.write(buffer, 0, read);
                    return result.toByteArray();
                } catch (IOException ignored) {
                }
            }
            return null;
        }
    }
}
