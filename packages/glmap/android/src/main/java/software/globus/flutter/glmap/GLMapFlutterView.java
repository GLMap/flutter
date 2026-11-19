package software.globus.flutter.glmap;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.view.MotionEvent;
import globus.glmap.GLMapGesturesDetector;
import globus.glmap.GLMapTextureView;
import globus.glmap.GLMapViewRenderer;

/** Map view of the GLMap widget: gesture switches and gesture events on top of GLMapTextureView. */
public class GLMapFlutterView extends GLMapTextureView {
    /** Gesture events of the map, delivered on the main thread. */
    public interface Listener {
        void onTap(float x, float y);

        void onLongPress(float x, float y);

        /** A camera value changed by a gesture: 0 center, 1 zoom, 2 angle, 3 pitch. */
        void onChangedByGesture(int value, boolean isFinal);
    }

    public boolean scrollEnabled = true;
    public boolean zoomEnabled = true;
    public boolean rotateEnabled = true;
    public boolean pitchEnabled = true;

    private final GLMapGesturesDetector gestures;
    private Listener listener;
    private int changed;

    public GLMapFlutterView(Context context) {
        super(context);
        gestures = new GLMapGesturesDetector(renderer, new Handler(Looper.getMainLooper())) {
            @Override
            public void onTap(int numberOfTouches, int numberOfTaps, float x, float y) {
                if (numberOfTouches == 1 && numberOfTaps == 1) {
                    if (listener != null) listener.onTap(x, y);
                } else if (zoomEnabled) {
                    super.onTap(numberOfTouches, numberOfTaps, x, y);
                    report(1);
                }
            }

            @Override
            public void onLongPress(int numberOfTouches, float x, float y) {
                if (listener != null) listener.onLongPress(x, y);
            }

            @Override
            public void onMove(float dx, float dy) {
                if (!scrollEnabled) return;
                super.onMove(dx, dy);
                report(0);
            }

            @Override
            public void onFling(float speedX, float speedY) {
                if (scrollEnabled) super.onFling(speedX, speedY);
            }

            @Override
            public void onZoom(float k, float x, float y) {
                if (!zoomEnabled) return;
                super.onZoom(k, x, y);
                report(1);
            }

            @Override
            public void onRotate(float delta, float x, float y) {
                if (!rotateEnabled) return;
                super.onRotate(delta, x, y);
                report(2);
            }

            @Override
            public void onPitch(float distance) {
                if (!pitchEnabled) return;
                super.onPitch(distance);
                report(3);
            }

            @Override
            public void onEnd() {
                super.onEnd();
                int values = changed;
                changed = 0;
                for (int value = 0; value < 4; value++)
                    if ((values & (1 << value)) != 0 && listener != null) listener.onChangedByGesture(value, true);
            }
        };
    }

    public void setListener(Listener value) { listener = value; }

    public GLMapViewRenderer getRenderer() { return renderer; }

    private void report(int value) {
        changed |= 1 << value;
        if (listener != null) listener.onChangedByGesture(value, false);
    }

    @Override
    public boolean onTouchEvent(MotionEvent event) { return gestures.onTouch(this, event); }
}
