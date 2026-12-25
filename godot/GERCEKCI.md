# RESET NIGHT 1.28.0 · Gerçekçi görünüm

Oynanış, görevler, yıllar, çarpışma kutuları ve açılış anonsu 1.27.0 ile aynıdır; değişen yalnız görüntüdür.

| Ne | Nerede | Nasıl |
|---|---|---|
| İnsanlar | `assets/kisiler`, `scripts/human_model.gd` | 11 gerçekçi insan, ortak iskelet, hareket yakalama kayıtları |
| Maske, silah, kalkan | `assets/maskeler`, `assets/silahlar` | Dokulu modeller |
| Araçlar | `assets/gercek/araclar` | Gerçek ölçüde sivil, polis, devriye ve yanmış araçlar |
| Eşya ve savunma | `assets/gercek/parcalar` | Sandık, siper, taret, jeneratör, barikat, varil |
| Karakol, liman | `assets/gercek/harita`, `scripts/gercek_harita.gd` | Şekil + pişmiş ışık haritası |
| Ateş, duman, namlu, kan | `assets/gercek/efekt`, `scripts/efekt.gd` | Kare dizisi dokular |

## Işık
- Sabit yüzeylerin ışığı önceden hesaplanır (yol izleyici, `tools/harita`). `*_lmA`: gök ve ateş (hep açık), `*_lmB`: elektrikli lambalar; karartma yıllarında `guc` ile söner. Alfa kanalı ay gölgesidir.
- Kodlama küp köküdür: A 0-2, B 0-6. Değişirse `harita.py` (`kod`), `gercek_harita.gd` (`ac`, `ac_a`) ve `harbor.gd` (su) birlikte değişir.
- Sabit yüzeyler 2. görüntü katmanındadır. Pişmiş lambaların canlı eşleri (`lamps()`) yalnız insan ve araçları aydınlatır; fener, namlu, polis lambası ve arama ışığı her şeyi aydınlatır.

## Dikkat
- Çarpışma `map_environment.gd` ve `harbor.gd` içindedir. Bir duvarın yerini değiştiren hem orayı hem `tools/harita/karakol.py` ya da `liman.py` dosyasını değiştirir ve ışığı yeniden pişirir.
- Doku ayarları `.import` dosyalarındadır ve depodadır; `godot/.gitignore` bunları dışarıda bırakmamalıdır.
- Kaynak ve lisanslar: `assets/kisiler`, `assets/maskeler`, `assets/silahlar`, `assets/gercek` klasörlerindeki `LICENSE.txt`. CC BY kaynaklar oyunda Ayarlar altındaki "Emeği geçenler" bölümünde de yazar.

## Denetim
`.github/workflows/gercekci.yml`, `claude/gercekci-gorunum` dalında commit etiketleriyle çalışır: `[denetim] [sim] [resim] [apk] [sinema] [hiz]`. Çıktı `claude/gercek-cikti` dalındadır. İmzasız APK orada 45 MB'lık parçalar hâlindedir; `cat imzasiz.parca-*` ile birleşir, depoda olmayan test anahtarıyla imzalanır. İmzalı test APK'sı 100 MB'tan büyük olduğu için `claude/gercek-indir` dalında Git LFS ile durur.

`tools/apk_sikistir.py` dokuları APK içinde sıkıştırır (281 MB → 163 MB). Yeni bir doku eklerken kabartma ve orm haritalarında `process/size_limit` değerini gerektiği kadar tut.
