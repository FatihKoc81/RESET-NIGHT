package fk.update;

import android.app.Activity;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

public final class ResetUpdater extends GodotPlugin {
    private OneTapUpdater updater;
    public ResetUpdater(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "ResetUpdater"; }
    @UsedByGodot public void check() {
        Activity activity = getActivity();
        if (activity == null) return;
        activity.runOnUiThread(() -> {
            if (updater == null) updater = new OneTapUpdater(activity, "RESET-NIGHT", "godot-android-internet-latest", "RESET-NIGHT-GODOT-Android.apk", true);
            updater.check();
        });
    }
    @Override public void onMainResume() {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(() -> { if (updater != null) updater.resume(); });
    }
}
