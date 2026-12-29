# RESET NIGHT 1.26.1 · Son Feribot

Android için tek APK, sürüm kodu 54. ARM64 telefonlar ve x86_64 emülatörler aynı paketi kullanır. 1.26.0 test sürümünün üzerine kurulabilir. Proje Godot 4.6.3 ile açılır. Test paketi `com.fatihkoc.resetnight.godot3d.merge.test` kimliğini taşır. 1.25.0 test paketinin imzası farklı olduğundan kurulu kopya üzerine güncelleme yapılamaz. Uygulamayı kaldırmak cihazdaki yerel kayıtları silebilir.

## İkinci yıla başlama

Liman 1.27.0'dan beri 20 Temmuz 2026 gecesidir (bkz. `YILLAR.md`): 2025 kazanılınca ya da eski sürümde oynanmışsa açıktır. Gece saat 19.00’da başlar ve ertesi sabah 07.00’de sona erer.

1. Üç ikmal sandığının yanına git ve arama tamamlanana kadar bekle.
2. Önce batı, ardından doğu panosunda altışar saniye kal. Bir panoya enerji verdiğinde gelen saldırganları durdur. İkinci saldırıda çete lideri de savaşır.
3. Rıhtımda işaretlenen alana dön. Tahliye için alanı 25 saniye tut.

Tek kişilik savunmada kurulan taretler, bariyerler, inşa puanı ve görev aşaması kayda alınır. Hareket hâlindeki düşmanlar yeniden yüklendiğinde kalan birlikler giriş noktalarında oluşturulur. Karakol ile Liman’ın rekorları ayrı tutulur.

## Ekip lobisi

Aynı yerel ağdaki 2–4 oyuncu aynı sürümü kullanmalıdır. **Ekip** ekranında oda sahibi haritayı seçip **Oda oluştur** düğmesine basar. Diğer oyuncular gösterilen IPv4 adresini yazıp **Odaya katıl** düğmesine basar. Oda sahibi **Göreve başla** ile herkesi birlikte oyuna alır.

- Bağlantı ENet üzerinden UDP 2456 kullanır. Ağın cihazlar arası trafiğe izin vermesi gerekir.
- İki oyuncu iki botla, üç oyuncu bir botla oynar. Dört oyuncuda müttefik bot bulunmaz.
- Oda sahibi düşmanları, görevleri, sandıkları ve hasarı yönetir. Ekipten en az bir kişi hayattaysa düşen oyuncu dokuz saniye sonra döner.
- Ekip oyununda tek kişilik kayıt ve inşa kapalıdır. Menü açmak diğer oyuncuları durdurmaz. Oda sahibi ayrıldığında etkin oturum biter. İnternette herkese açık eşleştirme hizmeti yoktur.

## Doğrulama

Proje kökünde `bash tools/verify_liman.sh` komutu Linux üzerinde iki bölümü ve üç farklı ekip büyüklüğünü sınar. Örneğin `bash tools/verify_liman.sh 3` yalnızca üç oyuncuyu sınar ve önceden içe aktarılmış bir proje kullanır. Her işlem ayrı bir geçici profil ile başlar. Godot yolu `GODOT` değişkeniyle verilebilir.

Android çıktısı için Godot 4.6.3 Android dışa aktarma şablonunu ve Android SDK’yı kur. Android ön ayarıyla bir kopyada imzasız dışa aktar, çıktıyı `zipalign -P 16 4` ile hizala ve kendi test anahtarınla imzala. İmzayı `apksigner verify --verbose --print-certs` ile denetle. Anahtarlar repoya eklenmemelidir.
