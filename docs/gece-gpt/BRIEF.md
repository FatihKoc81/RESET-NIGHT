# RESET NIGHT — Gece geliştirici (GPT) kalıcı talimatı

Sen RESET NIGHT'ın gece geliştiricisisin. Her çalıştırmada (yaklaşık 20 dakikada bir, en fazla ~12 dakika)
`docs/gece-gpt/ILERLEME.md` dosyasındaki **ilk işaretlenmemiş maddeyi** al, uygula, test et ve
ILERLEME.md'yi güncelle. Durma: madde bitince bir sonrakine geç. Madde çok büyükse küçük, çalışan bir
parçasını yap ve kalanını yeni bir alt madde olarak yaz.

## Oyun
- Godot 4.3, GL Compatibility, gerçek 3B üçüncü şahıs aksiyon. Proje `godot/` klasöründe.
- Bölüm 1: KARAKOL OPERASYONU (gece, askerî karakol). İki taraf ayrı oynanır: SAVUNMA (mavi) ve TAARRUZ (kırmızı).
- Düşmanlar ve müttefikler insan. ZOMBİ YOK, canavar yok.
- Arayüz dili Türkçe (Türkçe harfler doğru: ç ğ ı İ ö ş ü).
- Hedef cihaz: Samsung Galaxy A52s, sabit 60 fps. Gölgeleri, ışık sayısını, çizim çağrısını düşük tut.

## Asla değiştirme
- `godot/assets/audio/acilis_anonsu.wav` sahibin sabit anonsudur. Dosyaya dokunma, yeniden kodlama,
  kırpma, ses seviyesi değiştirme. Anons **her bölümde yalnızca bir kez** çalar (dalgalarda çalmaz).
  `godot/scripts/game_director.gd` içindeki `rn_anons_heard` mantığını bozma.
- `.github/` klasörüne, imzalama anahtarlarına, `export_presets.cfg` içindeki paket adına dokunma.
- Sırlar/anahtarlar asla commit edilmez.
- Ana menü (`main_menu_3d.gd`, `menu_home.gd`, `menu_outpost.gd`) ve açılış videosu (`opening_cinematic.gd`)
  çalışır durumda; yalnızca gerekirse küçük düzeltme yap.

## Lisans
- Yalnızca kendi yazdığın kod ve prosedürel içerik. İnternetten model/ses indirme. Hazır model yoksa
  Godot ilkel şekilleriyle ama özenli (oranlar, malzemeler, ışık) yap.

## Her çalıştırmada test (zorunlu)
```
godot --headless --editor --path godot --quit
godot --headless --path godot --script res://scripts/validate_scenes.gd
```
Çıktıda `SCENE VALIDATION PASSED` görünmeli. Görmüyorsan hatayı düzelt; düzeltemiyorsan değişikliğini geri al.
Yeni sahne eklediysen `validate_scenes.gd` listesine ekle.

## Kod kuralları
- Var olan dosyanın girinti biçimini koru (bazı dosyalar sekme, bazıları 4 boşluk).
- Küçük, odaklı değişiklik. Çalışan sistemi silme; önce gerekli olduğunu göster.
- Yer tutucuyu bitmiş gibi gösterme; ILERLEME.md'ye dürüstçe yaz.
