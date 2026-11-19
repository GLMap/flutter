package software.globus.flutter.glmap;

import globus.glmap.GLMapFileStorage;
import globus.glmap.GLMapRasterTileSource;
import globus.glmap.GLMapStorageFile;
import java.io.File;

/** Raster tile source whose tile URLs come from {x}, {y}, {z} templates picked by tile position. */
public class GLMapFlutterRasterTileSource extends GLMapRasterTileSource {
    private final String[] templates;

    public GLMapFlutterRasterTileSource(String[] urlTemplates, String cachePath) {
        super(cacheFile(cachePath));
        templates = urlTemplates;
    }

    private static GLMapStorageFile cacheFile(String path) {
        if (path == null) return null;
        File file = new File(path);
        File directory = file.getParentFile();
        if (directory == null) return null;
        directory.mkdirs();
        return new GLMapFileStorage(directory).findFile(file.getName(), true);
    }

    @Override
    public String urlForTilePos(int x, int y, int z) {
        if (templates.length == 0) return null;
        String template = templates[Math.floorMod(x + y, templates.length)];
        return template.replace("{x}", Integer.toString(x)).replace("{y}", Integer.toString(y)).replace("{z}", Integer.toString(z));
    }
}
