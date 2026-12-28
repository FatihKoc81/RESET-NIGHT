"""APK içindeki sıkıştırılmamış doku ve sahneleri sıkıştırır; indirme boyu küçülür.
Zipalign ve imzadan ÖNCE çalışır. Kütüphane, video ve ses olduğu gibi kalır.
Kullanım: python3 apk_sikistir.py girdi.apk cikti.apk"""
import sys, zipfile
g, c = sys.argv[1:3]
with zipfile.ZipFile(g) as a, zipfile.ZipFile(c, "w") as b:
    for i in a.infolist():
        k = i.compress_type
        if i.filename.endswith((".ctex", ".scn", ".fontdata")):
            k = zipfile.ZIP_DEFLATED
        y = zipfile.ZipInfo(i.filename, (1980, 1, 1, 0, 0, 0))
        y.external_attr = i.external_attr
        b.writestr(y, a.read(i), k, 9 if k else None)
print(sum(i.compress_size for i in zipfile.ZipFile(c).infolist()) / 1e6, "MB")
