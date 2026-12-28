# Gerçekçi görünüm araçları

Oyundaki insan, araç, eşya ve haritaları üreten betikler (Python 3 + numpy + Pillow, C++ derleyici).
Godot bunları çalıştırmaz; çıktıları `godot/assets/kisiler`, `maskeler`, `silahlar` ve `gercek` altındadır.

- `karakol.py pisir`, `liman.py pisir`: haritanın şekilleri ve pişmiş ışık haritası (`iz.cpp` yol izleyici, `lm.cpp` süzgeç)
- `parca.py`: sandık, siper, taret, jeneratör; `araba.py yaz`: araçlar; `disa.py kisi maske silah hareket`: insanlar
- `gok.py`, `ates_yap.py`, `efekt_doku.py`: gökyüzü, alev, duman, namlu, kan
- Kaynak modeller ve kaplamalar depoda değildir; adları ve lisansları ilgili `LICENSE.txt` dosyalarındadır.
- Çarpışma ve oynanış `map_environment.gd` ve `harbor.gd` içindedir; görüntü değişince oradaki kutular değişmez.
