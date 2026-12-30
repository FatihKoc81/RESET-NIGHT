package com.fk.presence;

import android.app.Activity;
import android.view.View;
import java.lang.ref.WeakReference;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Godot V2 singleton. Only the optional test metric settings call crosses into native. */
public final class FkPresencePlugin extends GodotPlugin {
    private static final String SLUG = "__SLUG__";
    private WeakReference<Activity> host = new WeakReference<>(null);
    public FkPresencePlugin(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "FkPresence"; }
    @Override public View onMainCreate(Activity activity) {
        if (activity != null) {
            host = new WeakReference<>(activity);
            FkPresenceAndroid.install(activity, SLUG);
        }
        return null;
    }
    @Override public void onMainResume() { FkPresenceAndroid.foreground(true); }
    @Override public void onMainPause() { FkPresenceAndroid.foreground(false); }
    @Override public void onMainDestroy() { FkPresenceAndroid.foreground(false); host.clear(); }
    @UsedByGodot public boolean available() { return FkPresenceAndroid.available(); }
    @UsedByGodot public void showConsent() {
        Activity a=host.get();
        if(a!=null && !a.isFinishing() && !a.isDestroyed()) a.runOnUiThread(() -> {
            if (!a.isFinishing() && !a.isDestroyed() && FkPresenceAndroid.available()) FkPresenceAndroid.showConsent(a);
        });
    }
}
