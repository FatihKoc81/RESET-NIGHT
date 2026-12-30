package com.fk.playpresence;
import android.app.Activity;
import android.view.View;
import java.lang.ref.WeakReference;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
public final class FkPlayPresencePlugin extends GodotPlugin {
    private static final String SLUG="__SLUG__", PACKAGE="__PACKAGE__";
    private WeakReference<Activity> host=new WeakReference<>(null);
    public FkPlayPresencePlugin(Godot godot){super(godot);}
    @Override public String getPluginName(){return "FkPlayPresence";}
    @Override public View onMainCreate(Activity a){if(a!=null){host=new WeakReference<>(a);FkPlayPresence.install(a,SLUG,PACKAGE);}return null;}
    @Override public void onMainResume(){FkPlayPresence.foreground(true);}
    @Override public void onMainPause(){FkPlayPresence.foreground(false);}
    @Override public void onMainDestroy(){FkPlayPresence.foreground(false);host.clear();}
    @UsedByGodot public boolean available(){return FkPlayPresence.available();}
    @UsedByGodot public void showConsent(){Activity a=host.get();if(a!=null&&!a.isFinishing()&&!a.isDestroyed())a.runOnUiThread(()->{if(!a.isFinishing()&&!a.isDestroyed()&&FkPlayPresence.available())FkPlayPresence.showConsent(a);});}
}
