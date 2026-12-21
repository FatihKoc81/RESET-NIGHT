# Gece ilerleme listesi (GPT her çalıştırmada ilk boş maddeyi yapar)

Biçim: `- [ ]` yapılacak, `- [x]` bitti (sonuna tek satır not ve tarih/saat).

## Aşama 2 — Karakol haritası
- [ ] `godot/scenes/maps/` altında KARAKOL haritası: beton duvarlar, ana kapı, 2 gözetleme kulesi, kum torbaları, bariyerler, ışıklı direkler, araçlar (kutu modellerle özenli). Mevcut Map3D'yi bozmadan yeni sahne.
- [ ] Karakol haritasında oyuncu doğma noktaları: SAVUNMA içeride, TAARRUZ dışarıda; düşman doğma noktaları karşı tarafta.
- [ ] Bölüm 1 (`_start_map`) karakol haritasını açsın; eski sokak haritası yedek kalsın.
- [ ] Karakolda gezinme ağı (NavigationRegion3D) ve siper noktaları.

## Aşama 3 — TAARRUZ
- [ ] TAARRUZ hedefleri: kapıyı aş, 3 kontrol noktası, kontrol odasını ele geçir (ilerleme çubuğu).
- [ ] TAARRUZ'da müttefik insan askerler (2-3) oyuncuyu takip etsin ve ateş etsin.

## Aşama 4 — SAVUNMA
- [ ] SAVUNMA hazırlık süresi: kum torbası ve bariyer yerleştirme (kredi/malzeme ile), sayaç.
- [ ] Otomatik savunma (taret) yerleştirme, dalga başında saldıranlar kapıya yürüsün.

## Aşama 5 — Yapay zekâ ve çatışma
- [ ] Düşmanlar siper alsın, şarjör değiştirsin, geri tepme ve isabet sapması olsun.
- [ ] Oyuncu ölünce yeniden doğma (bölüm içinde 3 hak).

## Aşama 6 — Bölüm sonu
- [ ] Bölüm sonu ekranı: yıldız (1-3), XP ve kredi özetinin `PlayerProfile.finish_match` ile tutarlı gösterimi.

## Aşama 7 — Mobil
- [ ] Karakol haritasında çizim çağrısını azalt (MultiMesh / birleşik meshler), ışık sayısını sınırla.
