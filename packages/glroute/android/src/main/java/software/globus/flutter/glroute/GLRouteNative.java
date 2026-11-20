package software.globus.flutter.glroute;

import globus.glmap.GLMapBBox;
import globus.glmap.GLMapError;
import globus.glmap.GLMapVectorLine;
import globus.glmap.GLMapVectorObject;
import globus.glmap.MapGeoPoint;
import globus.glmap.MapPoint;
import globus.glroute.CostingOptions;
import globus.glroute.GLRoute;
import globus.glroute.GLRouteBuilder;
import globus.glroute.GLRouteElevation;
import globus.glroute.GLRoutePoint;
import globus.glroute.GLRouteRequest;
import globus.glroute.GLRouteTracker;

/** Helpers the Dart layer calls through JNI. */
public final class GLRouteNative {
    /** Callbacks implemented in Dart. The SDK calls Java adapters, never the Dart proxies themselves. */
    public interface RouteCallback {
        void call(GLRoute route, GLMapError error);
    }

    public interface ElevationCallback {
        void call(GLRouteElevation elevation, GLMapError error);
    }

    private GLRouteNative() {}

    public static GLRouteRequest createRequest() { return new GLRouteRequest(); }

    public static void addPoint(GLRouteRequest request, double lat, double lon, double heading, int type) {
        request.addPoint(new GLRoutePoint(lat, lon, heading, type));
    }

    public static void addExcludeLocation(GLRouteRequest request, double lat, double lon, double heading, int type) {
        request.addExcludeLocation(new GLRoutePoint(lat, lon, heading, type));
    }

    /** Adds the exterior ring of an area to avoid; latLon holds latitude, longitude pairs. */
    public static void addExcludePolygon(GLRouteRequest request, double[] latLon) {
        MapGeoPoint[] points = new MapGeoPoint[latLon.length / 2];
        for (int i = 0; i < points.length; i++) points[i] = new MapGeoPoint(latLon[2 * i], latLon[2 * i + 1]);
        request.addExcludePolygon(points);
    }

    /** Sets a travel mode, a GLRoute.Mode value, with the default costing options. */
    public static void setModeWithDefaultOptions(GLRouteRequest request, int mode) {
        switch (mode) {
        case GLRoute.Mode.AUTO:
            request.setAutoWithOptions(new CostingOptions.Auto());
            break;
        case GLRoute.Mode.BICYCLE:
            request.setBicycleWithOptions(new CostingOptions.Bicycle());
            break;
        case GLRoute.Mode.PEDESTRIAN:
            request.setPedestrianWithOptions(new CostingOptions.Pedestrian());
            break;
        case GLRoute.Mode.STRAIGHT:
            request.setStraightWithOptions(new CostingOptions.Straight());
            break;
        case GLRoute.Mode.BUS:
            request.setBusWithOptions(new CostingOptions.Auto());
            break;
        case GLRoute.Mode.BIKESHARE:
            request.setBikeshareWithOptions(new CostingOptions.Bicycle());
            break;
        case GLRoute.Mode.TRUCK:
            request.setTruckWithOptions(new CostingOptions.Truck());
            break;
        case GLRoute.Mode.TAXI:
            request.setTaxiWithOptions(new CostingOptions.Auto());
            break;
        case GLRoute.Mode.MOTORSCOOTER:
            request.setMotorScooterWithOptions(new CostingOptions.MotorScooter());
            break;
        case GLRoute.Mode.MOTORCYCLE:
            request.setMotorcycleWithOptions(new CostingOptions.Motorcycle());
            break;
        default:
            throw new IllegalArgumentException("Unknown route mode " + mode);
        }
    }

    /** Starts a request, online when config is null, and returns its id for GLRouteRequest.cancel; 0 means it has been answered without a task. */
    public static long start(GLRouteRequest request, String config, RouteCallback callback) {
        GLRouteRequest.ResultsCallback adapter = new GLRouteRequest.ResultsCallback() {
            @Override
            public void onResult(GLRoute route) {
                callback.call(route, null);
            }

            @Override
            public void onError(GLMapError error) {
                callback.call(null, error);
            }
        };
        return config == null ? request.startOnline(adapter) : request.startOffline(config, adapter);
    }

    /** The points of a route as x, y pairs in internal map units, without the separators between legs. */
    public static double[] points(GLRoute route) {
        int[] raw = route.getTrackCoordinates();
        if (raw == null) return new double[0];
        int count = 0;
        for (int i = 0; i < raw.length; i += 2)
            if (raw[i] != -1 || raw[i + 1] != -1) count += 2;
        double[] result = new double[count];
        count = 0;
        for (int i = 0; i < raw.length; i += 2) {
            if (raw[i] == -1 && raw[i + 1] == -1) continue;
            result[count++] = raw[i];
            result[count++] = raw[i + 1];
        }
        return result;
    }

    /** The box around the points of a route; empty for a route without points. */
    public static GLMapBBox bbox(GLRoute route) {
        GLMapBBox result = new GLMapBBox();
        int[] raw = route.getTrackCoordinates();
        if (raw == null) return result;
        for (int i = 0; i < raw.length; i += 2)
            if (raw[i] != -1 || raw[i + 1] != -1) result.addPoint(raw[i], raw[i + 1]);
        return result;
    }

    public static GLRouteTracker createTracker(GLRoute[] routes, int currentRoute) { return new GLRouteTracker(routes, currentRoute); }

    public static boolean didPassPoint(GLRouteTracker tracker, double lat, double lon, double maxDistance) {
        return tracker.didPassPoint(new MapGeoPoint(lat, lon), maxDistance);
    }

    public static GLMapBBox bboxForSegment(GLRouteTracker tracker, double length) { return tracker.bboxForSegment(length); }

    /** Requests the heights of a route, from the downloaded data when offline, and returns the id for GLRouteElevation.cancelRequest; 0 means nothing started. */
    public static long requestHeight(GLRoute route, boolean offline, boolean allowPartial, ElevationCallback callback) {
        GLRouteElevation.ResultsCallback adapter = new GLRouteElevation.ResultsCallback() {
            @Override
            public void onResult(GLRouteElevation elevation) {
                callback.call(elevation, null);
            }

            @Override
            public void onError(GLMapError error) {
                callback.call(null, error);
            }
        };
        return offline ? GLRouteElevation.requestOfflineHeightForRoute(route, allowPartial, adapter) : GLRouteElevation.requestHeightForRoute(route, adapter);
    }

    public static GLRouteBuilder createBuilder() { return new GLRouteBuilder(); }

    public static void addTargetPoint(GLRouteBuilder builder, double lat, double lon, double heading, int type) {
        builder.addTargetPoint(new GLRoutePoint(lat, lon, heading, type));
    }

    /** Adds a maneuver; xy holds x, y pairs in internal map units, heights is null or holds one height per point. */
    public static void addManeuver(GLRouteBuilder builder, int type, double[] xy, float[] heights) {
        MapPoint[] points = new MapPoint[xy.length / 2];
        for (int i = 0; i < points.length; i++) points[i] = new MapPoint(xy[2 * i], xy[2 * i + 1]);
        builder.addManeuver(type, points, heights);
    }

    /** Adds the lines of a vector object as maneuvers; false when the object is not a line. */
    public static boolean addLine(GLRouteBuilder builder, GLMapVectorObject line) {
        if (!(line instanceof GLMapVectorLine)) return false;
        builder.addLine((GLMapVectorLine)line);
        return true;
    }
}
