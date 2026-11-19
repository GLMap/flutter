package software.globus.flutter.core;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import globus.glmap.GLMapStyleParser;
import globus.glmap.GLMapTrackData;
import globus.glmap.GLMapVectorObject;
import globus.glmap.GeometryBuilder;
import globus.glmap.MapPoint;
import globus.glmap.SVGRender;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;

/** Helpers the Dart layer calls through JNI. Main thread only. */
public final class GLMapCoreNative {
    /** Maps a Flutter asset name to its path inside the APK assets. */
    public interface AssetKeys {
        String key(String asset);
    }

    private static Context context;
    private static AssetKeys keys;

    private GLMapCoreNative() {}

    public static void attach(Context applicationContext, AssetKeys assetKeys) {
        context = applicationContext;
        keys = assetKeys;
    }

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

    /** Builds track data from packed pairs: x, y in internal map units, or latitude, longitude when geo is set. */
    public static GLMapTrackData trackData(double[] pairs, int[] colors, boolean geo) {
        return new GLMapTrackData((index, nativePoint) -> {
            int color = colors[colors.length == 1 ? 0 : index];
            if (geo) GLMapTrackData.setPointDataGeo(nativePoint, pairs[index * 2], pairs[index * 2 + 1], color);
            else GLMapTrackData.setPointData(nativePoint, (int)pairs[index * 2], (int)pairs[index * 2 + 1], color);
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
