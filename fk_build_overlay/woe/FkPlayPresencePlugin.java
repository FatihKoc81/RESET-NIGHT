package com.fk.playpresence;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
@CapacitorPlugin(name="FkPlayPresence")
public final class FkPlayPresencePlugin extends Plugin {
    @PluginMethod public void available(PluginCall call){JSObject r=new JSObject();r.put("available",FkPlayPresence.available());call.resolve(r);}
    @PluginMethod public void showConsent(PluginCall call){
        if(!FkPlayPresence.available()||getActivity()==null){call.reject("Kullanım ölçümü yapılandırılmadı");return;}
        getActivity().runOnUiThread(()->{
            if(getActivity()==null||getActivity().isFinishing()||getActivity().isDestroyed()){call.reject("Ekran kapalı");return;}
            FkPlayPresence.showConsent(getActivity());call.resolve();
        });
    }
}
