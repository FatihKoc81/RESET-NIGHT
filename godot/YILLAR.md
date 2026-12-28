# RESET NIGHT · Yıllar (1.27.0'dan beri)

Bir bölüm bir yılın arınma gecesidir ve gece hep 20 Temmuz'dur. 1. bölüm 20 Temmuz 2025'tir, her bölümde yıl bir artar.

## Tek kaynak: `scripts/purge_years.gd`

- İlk yıl yalnız `FIRST_YEAR` sabitindedir. Menü, görev, sonuç ekranı, kayıt ve ekip oyunu tarihi buradan okur.
- `BUILT`: elle kurulan ilk on yıl. `LATER`: 11. bölümden sonra dönen koşullar. `HARDEST` (20) sonrasında yıl ilerler, zorluk sabit kalır.
- `plan(bölüm)`: o gecenin bütün kuralları (dalga, düşman türleri, hava, elektrik, görev, malzeme, düşmanın gücü).
- Tek sayılı bölümler Karakol, çift sayılı bölümler Liman haritasındadır.
- `load_of(bölüm)`: gecenin toplam yükü. `validate_years.gd` her yılın bir öncekinden ağır olduğunu denetler.

| Bölüm | Gece | Yeni gelen |
|---|---|---|
| 1 | 20 Temmuz 2025, Karakol | Üç dalga, tek lider |
| 2 | 20 Temmuz 2026, Liman | İki pano, feribot |
| 3 | 20 Temmuz 2027, Karakol | Elektrik yok, jeneratör, kalkanlılar |
| 4 | 20 Temmuz 2028, Liman | Fırtına, üçüncü pano, molotofçular |
| 5 | 20 Temmuz 2029, Karakol | Dördüncü dalga, yaralı nöbetçi |
| 6 | 20 Temmuz 2030, Liman | Keskin nişancılar, silahlı lider |
| 7 | 20 Temmuz 2031, Karakol | Sis, koşanlar |
| 8 | 20 Temmuz 2032, Liman | Az fişek, iki parça son saldırı |
| 9 | 20 Temmuz 2033, Karakol | İki lider, karartma |
| 10 | 20 Temmuz 2034, Liman | Fırtına, karartma, iki lider |

## Yeni düşmanlar (hepsi insan)

- **Kalkanlı:** önden gelen saçmanın çoğunu keser. Sopa kalkanı indirir, yan ve arka açıktır.
- **Molotofçu:** düşeceği yer önce yerde kızarır.
- **Keskin nişancı:** kızıl ışık tutar, sonra tek atış yapar. Siper ya da koşmak kurtarır.

## İlerleme

Kazanılan gece bir sonraki yılı açar. Eski sürümde oynamış birinin Liman'ı açık kalır, eski rekorlar korunur. Test sürümünde Ayarlar'daki "TEST • BÜTÜN YILLARI AÇ" düğmesi kilitleri kaldırır; adında `-test` olmayan sürümde düğme görünmez.

## Doğrulama

- `validate_years.gd`: takvim, artan yük, kilit, görevler, düşman kuralları, kayıt (`RN_TEST=1` ister).
- `validate_sim.gd`: bot geceyi gerçek çatışmayla oynar; zorluk ayarı bununla ölçülür.
- `validate_shots.gd`: yıl kartı resimleri (`assets/ui/years/`) ve ekran kareleri.
- `.github/workflows/yil-deneme.yml` hepsini `claude/yil-bolumleri` dalında çalıştırır; imzalı test APK'sı `claude/yil-cikti` dalında `indir/` altındadır.
