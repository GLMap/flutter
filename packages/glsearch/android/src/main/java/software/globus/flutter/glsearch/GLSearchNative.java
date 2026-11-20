package software.globus.flutter.glsearch;

import android.util.SparseArray;
import globus.glmap.GLMapBBox;
import globus.glmap.GLMapError;
import globus.glmap.GLMapLocaleSettings;
import globus.glmap.GLMapValue;
import globus.glmap.GLMapVectorObject;
import globus.glmap.GLMapVectorObjectList;
import globus.glmap.GLMapVectorRelation;
import globus.glmap.GLMapViewState;
import globus.glmap.MapGeoPoint;
import globus.glmap.MapPoint;
import globus.glsearch.GLSearch;
import globus.glsearch.GLSearchFilter;
import globus.glsearch.GLSearchRequest;
import java.util.Arrays;

/** Helpers the Dart layer calls through JNI. Main thread only. */
public final class GLSearchNative {
    /** Callback implemented in Dart. The SDK calls Java adapters, never the Dart proxy itself. */
    public interface ResultsCallback {
        void call(GLMapVectorObjectList objects, GLMapError error);
    }

    /** The tags that put an object into its category: hashes[i] is the hash of the tag with values[i]. */
    public static final class MatchedTags {
        public final int[] hashes;
        public final GLMapValue[] values;

        MatchedTags(SparseArray<GLMapValue> tags) {
            hashes = new int[tags.size()];
            values = new GLMapValue[tags.size()];
            for (int i = 0; i < hashes.length; i++) {
                hashes[i] = tags.keyAt(i);
                values[i] = tags.valueAt(i);
            }
        }
    }

    private GLSearchNative() {}

    /** Creates a search with the locale settings of the system, as the iOS SDK does; the engine cannot rank without any. */
    public static GLSearch createSearch() {
        GLSearch search = new GLSearch();
        GLMapLocaleSettings settings = new GLMapLocaleSettings();
        search.setLocaleSettings(settings);
        settings.dispose();
        return search;
    }

    public static void setCenter(GLSearch search, double x, double y) { search.setCenter(new MapPoint(x, y)); }

    public static void setBBox(GLSearch search, double x, double y, double width, double height) { search.setBBox(new GLMapBBox(x, y, width, height)); }

    public static void searchAsync(GLSearch search, ResultsCallback callback) { search.searchAsync(objects -> callback.call(objects, null)); }

    /** Starts a search request and returns its id for GLSearchRequest.cancel; center is null or {lat, lon}, visibleArea is null or {x, y, width, height}. */
    public static long startRequest(
        boolean online, int type, String text, double[] center, int limit, String[] locales, String[] categories, double[] visibleArea, ResultsCallback callback) {
        GLSearchRequest request = new GLSearchRequest(
            type, text, center == null ? null : new MapGeoPoint(center[0], center[1]), limit, locales, categories,
            visibleArea == null ? null : new GLMapBBox(visibleArea[0], visibleArea[1], visibleArea[2], visibleArea[3]));
        GLSearchRequest.ResultsCallback adapter = new GLSearchRequest.ResultsCallback() {
            @Override
            public void onResult(GLMapVectorObjectList objects) {
                callback.call(objects, null);
            }

            @Override
            public void onError(GLMapError error) {
                callback.call(null, error);
            }
        };
        return online ? request.startOnline(adapter) : request.startOffline(adapter);
    }

    /** Creates a text filter; a negative tagSetMask stands for the default tag sets. */
    public static GLSearchFilter filterWithQuery(String query, int tagSetMask) {
        return tagSetMask < 0 ? GLSearchFilter.createWithQuery(query) : GLSearchFilter.createWithQuery(query, tagSetMask);
    }

    public static GLMapVectorObject nearest(double lat, double lon, double maxDistance, GLSearchFilter[] filters) {
        return GLSearch.Nearest(lat, lon, maxDistance, filters == null ? null : Arrays.asList(filters));
    }

    public static GLMapVectorRelation[] relationsNearPoint(GLMapViewState state, double x, double y, double maxDistance, GLSearchFilter[] filters) {
        return GLSearch.RelationsNearPoint(state, new MapPoint(x, y), maxDistance, filters);
    }

    public static GLMapVectorRelation findRelationNearPoint(double x, double y, long osmID) { return GLSearch.FindRelationNearPoint(new MapPoint(x, y), osmID); }

    /** The result of GLSearch.MatchedCategoryTags, or null when the object has no category. */
    public static MatchedTags matchedCategoryTags(GLMapVectorObject object) {
        SparseArray<GLMapValue> tags = GLSearch.MatchedCategoryTags(object);
        return tags == null ? null : new MatchedTags(tags);
    }
}
