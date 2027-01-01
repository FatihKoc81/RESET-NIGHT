# RESET NIGHT — Proje Haritası

> İlk harita: 18 Kasım 2026. README ve depo kökü esas alınmıştır. Godot sahne/düğüm bağımlılıkları ayrıca sahne dosyaları üzerinden çıkarılmalıdır.

## Projenin amacı
Mobil hayatta kalma oyunu. Depo README'sinde ilk oynanabilir sürüm tek oyunculu, çevrimdışı gece savunması olarak tanımlanıyor.

## Oynanış akışı
Oyuncu hareketi (sanal joystick/WASD) → karşı fraksiyondan insan AI düşmanlarının üretimi ve takibi → yakın dövüş/ateş → sağlık ve şarjör yönetimi → cihazda rekor saklama.

## Fraksiyon temeli
- SAVUNMA seçildiğinde karşı tarafta SALDIRI fraksiyonuna ait insan AI savaşçıları üretilir.
- SALDIRI seçildiğinde karşı tarafta SAVUNMA fraksiyonuna ait insan AI savaşçıları üretilir.
- Her iki akışta da aynı insan savaşçı AI davranış temeli kullanılır; zombi/undead türleri kullanılmaz.
- Bu temel, iki tarafın karşılıklı AI çatışmasını sağlar; bölge ele geçirme hedefleri ve gerçek oyunculu takım senkronizasyonu ayrı geliştirme işleridir.

## Yıllar (bölümler)
- Bölüm = bir yılın 20 Temmuz arınma gecesi; ilk yıl 2025. Kurallar `godot/scripts/purge_years.gd`, ayrıntı `godot/YILLAR.md`.
- Yeni dosyalar: `purge_years.gd`, `year_screen.gd`, `night_weather.gd`, `validate_years.gd`, `validate_sim.gd`, `validate_shots.gd`, `assets/ui/years/`.

## Gerçekçi görünüm (1.28.0)
- Ayrıntı: `godot/GERCEKCI.md`. Yeni dosyalar: `gercek_harita.gd`, `efekt.gd`, `human_model.gd` (yeniden), `assets/gercek/`, `assets/kisiler/`, `assets/maskeler/`, `assets/silahlar/`, `tools/harita/`.
- Kalkanlar: `city_kit.gd`, `menu_backdrop.gd`, `assets/city`, `assets/vehicles`, `assets/street`, `assets/weapons`.

## Kök dosyalar
- `README.md`: oyun özeti, kontroller ve APK dağıtım bilgisi.
- `CLAUDE.md`, `CLAUDE_TASK.md`: Claude proje bağlamı ve görev notları.
- `GEMINI.md`: Gemini proje yönergeleri.
- `capacitor.config.json`: Capacitor yapılandırması.
- `firebase-config.js`: Firebase istemci yapılandırma dosyası; içeriği ve kullanım amacı ayrıca denetlenmeli.
- `godot-android.yml`: Android derleme iş akışı.
- `.github/`: GitHub Actions ve depo otomasyonu.
- `IMG-20261110-WA0002.jpg`: görsel referans.

## Sabit açılış anonsu (KİLİTLİ)
- `godot/assets/audio/acilis_anonsu.wav`: sahip onaylı açılış anonsu ve müziği; ACİL DURUM YAYINI ekranında `game_director.gd` çalar. Değiştirilmez, işlenmez. Bkz. `godot/assets/audio/README.md`.

## Kontroller
- Sol sanal joystick: hareket
- VUR: yakın dövüş
- ATEŞ: en yakın düşmana ateş
- İLK YARDIM: sağlık yenileme
- DOLDUR: şarjör doldurma
- Klavye: WASD, Space, J, H, R

## Derleme ve dağıtım
- GitHub Actions içindeki RESET NIGHT Android APK iş akışı.
- Başarılı çalışmanın `RESET-NIGHT` artifact'i.
- Oyun adı ve resmî logo korunmalı; rekor cihazda saklanır.

## Mimari doğrulama notu
Proje geçmişinde Godot 4 3D hedefi belirlenmişti; ancak mevcut README tek başına sahnelerin gerçekten 3D olduğunu kanıtlamaz. Sahne ağacı ve proje ayarları incelenmeden 3D mimari tamamlandı denmemelidir.

## Harita güncelleme kuralı
Her yeni sahne, script, oyun modu, faction, kontrol veya export adımı eklendiğinde bu dosyayı güncelle.

## Mavi Ufuk (bağımsız yolcu gemisi görevi)
- `godot/scripts/ship_map.gd`, `godot/shaders/ship_ocean.gdshader`, `godot/assets/ship/`, `godot/GEMI.md`.
- Hikâye ekranındaki ayrı görev düğmesi, ayrı görev kaydı; ilk bölüm ve yıllık kayıt anahtarları korunur.

## 1.33.2 / 83 — Kalite
- `night_quality_atmosphere.gd` / `night_air.gdshader`: bütün harita/yıl varyantları için düşük maliyetli hareketli ortam.
- `night_surface_detail.gd`: özgün, ortak yüzey mikro detayı.
- `graphics_quality.gd`: yerel, isteğe bağlı FPS kamerası; mevcut grafik ayarları ve kontrol eşleşmeleri korunur.
- `validate_quality83.gd`: izole kayıt profili, yerleşik bölüm girişleri, kalite ölçümleri ve ekran yakalama.
