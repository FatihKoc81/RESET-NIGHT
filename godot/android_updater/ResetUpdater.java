package fk.update;

import android.app.Activity;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

public final class ResetUpdater extends GodotPlugin {
    private OneTapUpdater updater;
    public ResetUpdater(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "ResetUpdater"; }
    @UsedByGodot public void enableLandscapeRotation() {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(() -> activity.setRequestedOrientation(android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE));
    }
    @UsedByGodot public boolean isTelevision() {
        Activity activity = getActivity();
        if (activity == null) return false;
        android.content.pm.PackageManager pm = activity.getPackageManager();
        int type = activity.getResources().getConfiguration().uiMode & android.content.res.Configuration.UI_MODE_TYPE_MASK;
        return type == android.content.res.Configuration.UI_MODE_TYPE_TELEVISION || pm.hasSystemFeature("android.software.leanback") || pm.hasSystemFeature("android.hardware.type.television");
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
