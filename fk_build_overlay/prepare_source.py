#!/usr/bin/env python3
"""Apply the optional Play measurement surface only to isolated exact current game source.
No config, no build, no production deployment. Keep Play package conversion separate and audited."""
from pathlib import Path
import argparse, shutil
BASE=Path(__file__).resolve().parent
PKG={'derbi':'com.derbi.mobile','resetnight':'com.fatihkoc.resetnight.godot3d','fspeed':'com.fatihkoc.fspeed','empires':'com.fatihkoc.akinci'}
def repl(s,a,b):
 assert s.count(a)==1,'Exact source anchor mismatch: '+a[:80]
 return s.replace(a,b,1)
def apply(slug,root):
 root=root.resolve()
 if slug=='empires':
  f=root/'www/js/ui.js';s=f.read_text()
  old='    <p class="bos">World of Empires • sürüm ${window.AKINCI_SURUM||""}</p></div>`;\n};'
  s=repl(s,old,old[:-2]+(BASE/'woe/ui-hook.js').read_text()+'};')
  f.write_text(s)
  f=root/'araclar/android-ek.sh';s=f.read_text()
  s=repl(s,'public class MainActivity extends BridgeActivity {','''public class MainActivity extends BridgeActivity {
    @Override public void onCreate(android.os.Bundle saved) {
        registerPlugin(com.fk.playpresence.FkPlayPresencePlugin.class);
        super.onCreate(saved);
        com.fk.playpresence.FkPlayPresence.install(this,"empires","com.fatihkoc.akinci");
    }''')
  s=repl(s,'    @Override public void onPause() {','    @Override public void onPause() {\n        com.fk.playpresence.FkPlayPresence.foreground(false);')
  s=repl(s,'    @Override public void onResume() {\n        super.onResume();','    @Override public void onResume() {\n        super.onResume();\n        com.fk.playpresence.FkPlayPresence.foreground(true);')
  s=repl(s,'    @Override public void onDestroy() {','    @Override public void onDestroy() {\n        com.fk.playpresence.FkPlayPresence.foreground(false);')
  f.write_text(s)
  dest=root/'fk_play_presence'
 else:
  project=root/('native' if slug=='derbi' else 'godot')
  f=project/'scripts'/('main_menu_3d.gd' if slug=='resetnight' else 'main_menu.gd');s=f.read_text()
  if slug=='derbi':
   old='\tif OS.has_feature("play"):\n\t\tupdate_btn.visible = false'
   s=repl(s,old,old+'\n\t\tif preload("res://fk_play_presence/FkPlayPresence.gd").available():\n\t\t\t_button(vb2, "İSTEĞE BAĞLI KULLANIM ÖLÇÜMÜ", preload("res://fk_play_presence/FkPlayPresence.gd").show_consent, 720, 74, 23)')
  elif slug=='resetnight':
   old='\t_button(tools, "EMEĞİ GEÇENLER", _show_credits, "celik", Vector2(0, 58), "yildiz")'
   s=repl(s,old,old+'\n\tif preload("res://fk_play_presence/FkPlayPresence.gd").available():\n\t\t_button(tools, "İSTEĞE BAĞLI KULLANIM ÖLÇÜMÜ", preload("res://fk_play_presence/FkPlayPresence.gd").show_consent, "celik",Vector2(0,52),"yildiz")')
  else:
   old='\tbrow.add_child(back)'
   s=repl(s,old,old+'\n\tif preload("res://fk_play_presence/FkPlayPresence.gd").available():\n\t\tvar usage := _g_btn("KULLANIM ÖLÇÜMÜ", 22, Vector2(320,70), Color(0.35,0.6,1.0))\n\t\tusage.pressed.connect(preload("res://fk_play_presence/FkPlayPresence.gd").show_consent)\n\t\tbrow.add_child(usage)')
  f.write_text(s)
  dest=project/'fk_play_presence'
 assert not dest.exists()
 dest.mkdir()
 for k in ('shared','godot','woe'):
  shutil.copytree(BASE/k,dest/k)
  (dest/k/'.gdignore').touch()
 shutil.copyfile(BASE/'patch_generated.py',dest/'patch_generated.py')
 if slug!='empires':shutil.copyfile(BASE/'godot/FkPlayPresence.gd',dest/'FkPlayPresence.gd')

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('slug',choices=PKG);p.add_argument('isolated_checkout',type=Path);a=p.parse_args();apply(a.slug,a.isolated_checkout)
