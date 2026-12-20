# Sabit açılış anonsu ve müziği — DEĞİŞTİRME

`acilis_anonsu.wav`, RESET NIGHT'ın **sahip tarafından onaylanmış, kalıcı** açılış anonsu ve müziğidir (onay: 19 Aralık 2026).

- Bu dosyayı değiştirme, silme, başka bir sesle değiştirme.
- Sese hiçbir işlem uygulama: EQ, ses seviyesi/normalize, kırpma, hızlandırma, yeniden kodlama yok.
- Godot içe aktarma ayarı varsayılan PCM (sıkıştırmasız) kalmalı; `.import` ile sıkıştırma, kırpma veya normalize açma.
- Kaynak: sahibin gönderdiği kayıttaki ses izi, kodek kodu çözülerek bire bir PCM WAV'a çıkarıldı (17,05 sn, 44,1 kHz, stereo).
- SHA-256: `6428d92fa8609ab9ebc279a705b69fb209c36aa9e6ca526f85fb7ba696a88edd`

Oyun bu sesi `game_director.gd` içinde ACİL DURUM YAYINI ekranı açılınca çalar. Anons sürerken oyunun kendi siren, telsiz, uyarı tonu ve korna efektleri susturulur.

Sahip isteği (19 Aralık 2026, 22:40): bu anons **her bölümün başında** aynı sesle çalar. Bölüm sahnesi her açıldığında (yeni oyun, TEKRAR DENE, kayıtlı oyuna devam, yeni bölümler) ACİL DURUM YAYINI ekranıyla birlikte çalınır. Sahibin 22:40'ta gönderdiği videodaki ses izi bu dosyayla örnek örnek aynıdır (doğrulandı).

Güncelleme (19 Aralık 2026, 22:47): sahip anonsun devam eden RESET NIGHT'ta açılışta **ve her dalganın başında** çalmasını istedi. `game_director.gd` her dalga başlarken aynı dosyayı baştan, işlemsiz çalar (o an korna efekti çalınmaz).

Güncelleme (20 Aralık 2026): sahip "Anons iki kere değil. Bir kere her bölümde." dedi. Anons artık dalga başlarında çalmaz (dalgalarda korna). Açılış videosu (`scenes/ui/OpeningCinematic.tscn`) anonsu bu dosyadan, işlemsiz ve videodan ayrı bir ses kanalında çalar; anons videoda sonuna kadar duyulduysa hemen ardından başlayan bölüm onu tekrar çalmaz (`Engine` meta `rn_anons_heard`). Bölüm her yeniden başladığında (yeni oyun, TEKRAR DENE, kayıtlı oyuna devam) anons bir kez çalar.
