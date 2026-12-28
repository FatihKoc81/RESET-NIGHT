"""Menü simgeleri (kendi çizimimiz): assets/arayuz/menu_ikon.png, 6 sütun, 128 px."""
from ikon import *
I.clear()
@ik
def jeton(im,d): daire(d,50,50,44); daire(d,50,50,36,0,3.2); d.polygon(P((50,26),(56,42),(73,42),(59,53),(64,70),(50,60),(36,70),(41,53),(27,42),(44,42)),fill=0)
@ik
def elmas(im,d):
    d.polygon(P((26,14),(74,14),(96,40),(50,92),(4,40)),fill=255)
    for a,b in(((4,40),(96,40)),((26,14),(36,40)),((36,40),(50,92)),((74,14),(64,40)),((64,40),(50,92)),((50,14),(36,40)),((50,14),(64,40))): d.line(P(a,b),fill=0,width=int(2.6*N/100))
@ik
def kupa(im,d): d.polygon(P((26,10),(74,10),(71,42),(61,56),(39,56),(29,42)),fill=255); yay(d,27,27,17,60,300,6); yay(d,73,27,17,240,120,6); kut(d,45,54,55,76); kut(d,30,74,70,90,3)
@ik
def takvim(im,d):
    kut(d,10,18,90,90,7); kut(d,17,38,83,83,2,0); kut(d,26,8,34,28,3); kut(d,66,8,74,28,3)
    for i in range(3):
        for j in range(2): kut(d,24+i*20,46+j*19,36+i*20,58+j*19,2)
@ik
def kisi(im,d): daire(d,50,28,20); d.pieslice([12*N/100,52*N/100,88*N/100,132*N/100],180,360,fill=255)
@ik
def saat(im,d): daire(d,50,50,42,w=7); cizgi(d,((50,24),(50,52),(68,62)),6.5)
@ik
def kalkan(im,d): d.polygon(P((50,6),(86,18),(84,52),(72,74),(50,94),(28,74),(16,52),(14,18)),fill=255); d.polygon(P((50,17),(50,82),(34,68),(25,50),(24,25)),fill=0)
@ik
def durbun(im,d): daire(d,50,50,40,w=6); cizgi(d,((50,4),(50,96)),3); cizgi(d,((4,50),(96,50)),3); [cizgi(d,((46,60+i*9),(54,60+i*9)),2.4) for i in range(3)]
@ik
def tac(im,d): d.polygon(P((8,28),(30,50),(50,16),(70,50),(92,28),(82,76),(18,76)),fill=255); kut(d,18,80,82,90,2); [daire(d,x,y,5.5) for x,y in((8,26),(50,13),(92,26))]
@ik
def mektup(im,d): kut(d,6,20,94,80,6); d.line(P((8,24),(50,56),(92,24)),fill=0,width=int(5*N/100),joint='curve')
@ik
def muzik(im,d): daire(d,28,78,14); daire(d,74,70,14); kut(d,35,18,42,78); kut(d,81,10,88,70); d.polygon(P((35,18),(88,8),(88,24),(35,34)),fill=255)
@ik
def titresim(im,d): kut(d,32,12,68,88,6); kut(d,37,22,63,74,1,0); [cizgi(d,((x,30),(x+s*7,42),(x,54),(x+s*7,66)),5) for x,s in((21,-1),(79,1))]
@ik
def parmak(im,d): kut(d,40,8,54,64,7); kut(d,54,38,66,66,6); kut(d,66,42,78,68,6); kut(d,78,48,89,72,5); d.polygon(P((40,56),(89,56),(88,78),(78,94),(48,94),(20,64),(27,56),(40,66)),fill=255)
@ik
def oto(im,d): yay(d,50,50,40,-60,230,7); d.polygon(P((66,2),(92,20),(64,32)),fill=255); d.polygon(P((44,30),(56,30),(70,70),(60,70),(57,61),(43,61),(40,70),(30,70)),fill=255); d.polygon(P((50,40),(54.5,53),(45.5,53)),fill=0)
@ik
def konum(im,d): d.polygon(P((17,48),(83,48),(50,96)),fill=255); daire(d,50,38,34); daire(d,50,38,14,0)
@ik
def arti(im,d): cizgi(d,((50,16),(50,84)),14); cizgi(d,((16,50),(84,50)),14)
@ik
def oynat(im,d): d.polygon(P((24,10),(88,50),(24,90)),fill=255)
@ik
def ileri(im,d): cizgi(d,((34,14),(70,50),(34,86)),11)
@ik
def simsek(im,d): d.polygon(P((58,4),(18,56),(46,56),(38,96),(82,40),(53,40)),fill=255)
@ik
def yelek(im,d): d.polygon(P((24,8),(38,8),(42,26),(58,26),(62,8),(76,8),(78,34),(90,48),(88,92),(12,92),(10,48),(22,34)),fill=255); [kut(d,18+i*23,62,36+i*23,82,2,0) for i in range(3)]; kut(d,12,50,88,54,0,0)
@ik
def araba(im,d): d.polygon(P((4,54),(16,48),(30,26),(70,26),(84,48),(96,54),(96,74),(4,74)),fill=255); d.polygon(P((26,48),(35,33),(48,33),(48,48)),fill=0); d.polygon(P((53,33),(66,33),(75,48),(53,48)),fill=0); [ (daire(d,x,74,13,0),daire(d,x,74,9.5)) for x in(25,75)]
@ik
def ag(im,d): [yay(d,50,78,r,225,315,8) for r in(24,44,64)]; daire(d,50,78,8)
@ik
def cikis(im,d): kut(d,12,10,58,90,4); kut(d,22,20,58,80,0,0); kut(d,36,44,74,56); d.polygon(P((70,28),(96,50),(70,72)),fill=255)
@ik
def kalem(im,d): d.polygon(P((12,88),(18,64),(70,12),(88,30),(36,82)),fill=255); d.line(P((60,22),(78,40)),fill=0,width=int(3.4*N/100))
L='jeton elmas kupa takvim kisi saat kalkan durbun tac mektup muzik titresim parmak oto konum arti oynat ileri simsek yelek araba ag cikis kalem'.split(); C=128; A=Image.new('L',(C*6,C*4),0)
for i,a in enumerate(L): A.paste(I[a].resize((C,C),Image.LANCZOS),(C*(i%6),C*(i//6)))
O=Image.new('RGBA',A.size,(255,255,255,0)); O.putalpha(A); O.save(D+'menu_ikon.png'); V=Image.new('RGB',A.size,(40,46,54)); V.paste((255,255,255),(0,0),A); V.save('/tmp/mikon.jpg'); print(L)
