import sys;sys.path.insert(0,'/home/claude/at')
import kap,esya,cc0
import yapi
ph=sorted({k['a'] for k in kap.K.values() if 'a' in k and 'ambientcg' not in cc0.IXD[k['a']]}|{v[0] for v in esya.L.values()}|{'rusty_metal_04'}); ac=sorted({k['a'] for k in kap.K.values() if 'a' in k and 'ambientcg' in cc0.IXD[k['a']]})
open('/home/claude/reset-night/godot/assets/gercek/LICENSE.txt','w').write(f"""HARİTA, ARAÇ, EŞYA VE EFEKTLER - KAYNAK VE LİSANS
================================================
CC BY 4.0: https://creativecommons.org/licenses/by/4.0/   CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/

ARAÇLAR (araclar/)
  "Generic passenger car pack" - Comrade1280, CC BY 4.0
  https://sketchfab.com/3d-models/generic-passenger-car-pack-20f9af9b8a404d5cb022ac6fe87f21f5
  Değişiklikler: yeniden boyandı (polis, devriye, taksi, kir, yanık), tepe lambası, plaka ve yazılar
  eklendi, dokular tek dosyada toplandı. Plakalar ve yazılar kurgudur.

ÇEVRE BİNALARI (harita/*.glb içinde c_... malzemeleri)
  "Downtown Buildings Set - Low Poly model" - Daniel Zhabotinsky, CC BY 4.0
  "Industrial Buildings Set - Low poly models" - Daniel Zhabotinsky, CC BY 4.0
  https://sketchfab.com/DanielZhabotinsky
  Değişiklikler: görünmeyen yüzler çıkarıldı, gece pencereleri ve kabartma eklendi, ışık haritası pişirildi.

KAPLAMALAR VE KÜÇÜK EŞYALAR
  Poly Haven (https://polyhaven.com), CC0 1.0:
    {', '.join(ph)}
  ambientCG (https://ambientcg.com), CC0 1.0:
    {', '.join(ac)}
  Renkleri ve boyutları değiştirildi, eşyalar sadeleştirildi.

KENDİ ÜRETİMİMİZ
  Karakol, liman, vinç, feribot, kule, duvar, konteyner, taret, jeneratör ve barikat şekilleri; tabelalar,
  pencereler, dikenli tel ve afişler; gece ve şafak göğü; alev, duman, namlu ve kan görüntüleri; ışık haritaları.
  Üreten araçlar: tools/harita
""")
print(len(ph),len(ac))
