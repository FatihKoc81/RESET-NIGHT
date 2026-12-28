package fk.update;

import android.app.Activity;
import java.util.Collections;
import java.util.Set;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

public final class ResetUpdater extends GodotPlugin {
    private OneTapUpdater updater;
    private static volatile ResetUpdater active;
    private volatile boolean padBridgeReady;
    private static final SignalInfo PAD_CONTROL = new SignalInfo("nativePadControl", Integer.class, Integer.class, Boolean.class);
    public ResetUpdater(Godot godot) { super(godot); active = this; }
    @Override public Set<SignalInfo> getPluginSignals() { return Collections.singleton(PAD_CONTROL); }
    @UsedByGodot public void enableNativePadBridge() { padBridgeReady = true; }
    @Override public void onMainDestroy() { padBridgeReady = false; if (active == this) active = null; }
    public static boolean emitCanonicalPadButton(int device, int button, boolean pressed) {
        ResetUpdater plugin = active;
        if (plugin == null || !plugin.padBridgeReady) return false;
        plugin.emitSignal(PAD_CONTROL, device, button, pressed);
        return true;
    }
    @Override public String getPluginName() { return "ResetUpdater"; }
    @UsedByGodot public void enableLandscapeRotation() {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(() -> activity.setRequestedOrientation(android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE));
    }
    @UsedByGodot public void check() {
        Activity activity = getActivity();
        if (activity == null) return;
        activity.runOnUiThread(() -> {
            if (updater == null) updater = new OneTapUpdater(activity, "RESET-NIGHT", "godot-android-internet-latest", "RESET-NIGHT-Test.apk", true);
            updater.check();
        });
    }
    @Override public void onMainResume() {
        enableLandscapeRotation();
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(() -> { if (updater != null) updater.resume(); });
    }
}
