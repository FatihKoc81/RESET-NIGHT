# Mavi Ufuk – bağımsız gemi görevi

Mevcut hikâye menüsünde “MAVİ UFUK • GEMİ” seçeneği. 2025– ve sonraki yılların bölüm numaraları, puanları, kilitleri ve kayıt dosyası aynıdır.
Yeni görev `save_ship.dat`, `ship_score`, `ship_done`, `ship_stars` kullanır; yılları açmaz. Gemi kaydı varsa ayrıca “GEMİ KAYDI” düğmesi çıkar.
Bölümün üç ikmal sandığı, dalga ve mevcut komuta alanı kuralı korunur. Kamera gemide birinci şahıstır; mevcut kolun sağ çubuk dönüşü, tuşlar, envanter, atış animasyonları değiştirilmez; sadece mevcut oyun modelinin görüntüsü kameraya taşınır.
Ayrıntılar: atriyumda simetrik rampalı merdivenler, üst galeri, kabin koridoru ve 8 kabin, restoran/mutfak, dış güverte, cankurtaran tekneleri, hareketli deniz, harita ve özgün malzemeler. Tüm yeni geometri/dokular öz üretim. Malzemeler parlak/metaliktir; gerçek zamanlı ayna/ekran uzayı yansıma yoktur.
Düşük/Orta: alan ve materyal bazlı MultiMesh grupları, az gölgeli gerçek zamanlı lamba, düşük segmentli detaylar. Paket yeni varlıkları yaklaşık 300 KB (sıkıştırılmadan).
Gerçek görsel/ölçüm denetimi: `validate_ship.gd`; ayrı profilde yalnız sentetik test ve gerçek Godot masaüstü render. Fiziksel Android performansı kesinleşmeden 30/60 FPS iddiası yok. İmzasız **compile-only** AAB, bağlı üretim sunucu yapılandırması olmayan derleme.
