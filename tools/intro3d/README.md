# Reset Night 3B açılış videosu

`intro_cine.gd`: oyunun karakol haritasını (Map3D) ve oyunun kendi karakterlerini kullanan 22 sn'lik
sinematik. Godot Movie Maker ile kare kare kaydedilir (bkz. dosya başı). Kamera planları ve altyazılar
anonsun cümle zamanlarına göre kesilir.

`audio_v2.py`: müzik ve efekt yatağı (22 sn). Anons (`godot/assets/audio/acilis_anonsu.wav`) hiçbir
zaman değiştirilmez: oyunda ayrı çalınır, MP4'e ise 0 dB olduğu gibi karıştırılır.

Çıktılar:
- `godot/assets/video/reset_night_intro.ogv` (oyun içi, 1280x576, sessiz)
- `godot/assets/audio/intro_bed.ogg` (oyun içi yatak)
- `RESET_NIGHT_INTRO_3D_20x9.mp4` (2400x1080, H.264 + AAC, anons + yatak)

Kullanılan varlıkların hepsi oyunun kendi varlıklarıdır; kaynak ve lisanslar `godot/assets/kisiler`,
`gercek`, `silahlar` ve `maskeler` klasörlerindeki LICENSE.txt dosyalarındadır.
Kareler `.github/workflows/gercekci.yml` içindeki `[sinema]` işiyle çıkar.
