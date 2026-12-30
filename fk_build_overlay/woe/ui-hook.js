  // Optional store-only telemetry. Web code never supplies data, identity, endpoint or authorization.
  const fk=window.Capacitor&&window.Capacitor.Plugins&&window.Capacitor.Plugins.FkPlayPresence;
  if(fk&&typeof fk.available==="function"){
    const row=document.createElement("button");row.type="button";row.className="btn koyu";row.textContent="İsteğe bağlı anonim kullanım ölçümü";
    row.addEventListener("click",()=>{if(row.isConnected)fk.showConsent().catch(()=>{});});
    const target=ana().querySelector(".icerik");
    fk.available().then(r=>{if(r&&r.available===true&&target&&target.isConnected)target.insertBefore(row,target.querySelector("p.bos"));}).catch(()=>{});
  }
