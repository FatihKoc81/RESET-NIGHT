"""Reset Night 3B açılış videosu için ses yatağı (22 sn, 44.1 kHz stereo).
Anons (acilis_anonsu.wav) bu dosyaya karışmaz: oyunda ayrı çalınır, MP4'e ise ffmpeg ile
olduğu gibi (0 dB, işlemsiz) eklenir. Konuşma süresince (0-16.6 sn) yatak alçak tutulur.
Kullanım: python3 audio_v2.py <çıkış.wav>
"""
import sys, wave, numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100; DUR = 22.0; N = int(SR * DUR)
rng = np.random.default_rng(7)
t = np.arange(N) / SR
CUTS = [3.0, 5.72, 9.06, 12.6, 15.3, 17.2]

def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, b], 'band', fs=SR, output='sos'), x)
def env(t0, t1, fi=0.5, fo=0.5):
    e = np.clip((t - t0) / max(fi, 1e-3), 0, 1) * np.clip((t1 - t) / max(fo, 1e-3), 0, 1)
    return e * e * (3 - 2 * e)
def noise(): return rng.standard_normal(N)

L = np.zeros(N); R = np.zeros(N)
def add(x, gain, pan=0.0):
    global L, R
    pan = np.asarray(pan)
    L += x * gain * np.sqrt((1 - pan) / 2); R += x * gain * np.sqrt((1 + pan) / 2)

ir_t = np.arange(int(SR * 1.6)) / SR
IR = rng.standard_normal(len(ir_t)) * np.exp(-ir_t * 3.4); IR[:200] *= np.linspace(0, 1, 200)
IR /= np.abs(IR).sum() ** 0.5 * 8
def verb(x, mix): return x * (1 - mix) + fftconvolve(x, IR)[:N] * mix * 6

def boom(at, g, f=46):
    i = int(at * SR); n = int(2.5 * SR); tt = np.arange(n) / SR
    b = np.sin(2 * np.pi * (f - 14 * tt) * tt) * np.exp(-tt * 2.2) + lp(rng.standard_normal(n), 120) * np.exp(-tt * 3) * 2
    out = np.zeros(N); j = min(N, i + n); out[i:j] = b[:j - i]; return out * g

# Karanlık drone: konuşma altında alçak, başlıkta açılır.
f0 = 73.42
drone = np.zeros(N)
for f, a in [(f0, 1), (f0 * 1.5, 0.5), (f0 * 2.38, 0.3), (f0 * 0.5, 0.8)]:
    saw = 2 * ((f * t) % 1) - 1
    drone += (0.6 * np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 0.11 * t)) + 0.4 * saw) * a
drone = lp(drone, 420) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.13 * t) ** 2)
music = drone * 0.05
# Kalp atışı nabzı: çete yürürken başlar, başlığa doğru hızlanır.
bt = 5.72
while bt < 21.0:
    i = int(bt * SR); n = int(0.35 * SR); tt = np.arange(n) / SR
    hit = np.sin(2 * np.pi * (52 - 20 * tt) * tt) * np.exp(-tt * 11)
    j = min(N, i + n); music[i:j] += hit[:j - i] * 0.13
    bt += 0.9 if bt < 15.3 else 0.62
# Başlıktan önce yükselen gerilim ve büyük vuruş.
riser = bp(noise(), 300, 5000) * np.clip((t - 15.6) / 2.0, 0, 1) ** 2 * (t < 17.6)
music += riser * 0.035
music += boom(17.6, 0.42, 40)
music += lp(noise(), 2500) * np.exp(-np.clip(t - 17.6, 0, None) * 5) * (t >= 17.6) * 0.06
duck = 1 - 0.7 * env(0.0, 16.6, 0.2, 0.6)
add(verb(music, 0.25) * duck, 1.0)

# Sahne geçişlerinde hava süpürmesi ve alçak darbe.
for at in CUTS[:-1]:
    w = bp(noise(), 200, 6000) * np.exp(-((t - at) / 0.16) ** 2)
    add(w, 0.05, pan=np.clip((t - at) * 3, -1, 1) * 0.6)
    add(boom(at, 0.07), 1.0)

# Kent uğultusu ve uzak sirenler (baştan sona, alçak).
add(lp(noise(), 180) * 1.2 + lp(noise(), 900) * 0.25, 0.035)
for t0, t1, ph, p in [(0.0, 14.0, 0.0, -0.6), (6.0, 22.0, 1.7, 0.5)]:
    f = 950 + 300 * np.sin(2 * np.pi * (t / 4.2) + ph)
    s = lp(np.sin(2 * np.pi * np.cumsum(f) / SR), 1400) * env(t0, t1, 2.0, 2.0)
    add(verb(s, 0.6), 0.016, pan=p)
# Cadde: yanan araba çıtırtısı.
crack = np.zeros(N)
for at in rng.uniform(3.0, 5.7, 70):
    i = int(at * SR); n = int(0.03 * SR)
    j = min(N, i + n); crack[i:j] += rng.standard_normal(j - i) * np.exp(-np.arange(j - i) / SR * 120)
add(hp(crack, 1500) + lp(noise(), 400) * env(3.0, 5.72, 0.3, 0.2) * 0.6, 0.05, pan=0.4)
# Çetenin ayak sesleri (yaklaşık saniyede 2 adım, kişi başına).
steps = np.zeros(N)
for k, (ph, g) in enumerate([(0.0, 1.0), (0.27, 0.8), (0.11, 0.9), (0.4, 0.7), (0.19, 0.85)]):
    at = 5.0 + ph
    while at < 9.06:
        if at > 5.72:
            i = int(at * SR); n = int(0.12 * SR); tt = np.arange(n) / SR
            s = bp(rng.standard_normal(n), 300, 2500) * np.exp(-tt * 45) + lp(rng.standard_normal(n), 200) * np.exp(-tt * 30)
            j = min(N, i + n); steps[i:j] += s[:j - i] * g * (0.6 + 0.4 * (at - 5.72) / 3.34)
        at += 0.52
add(steps, 0.045)
# Polis aracı: telsiz cızırtısı ve motor rölantisi.
add(lp(noise(), 90) * (0.7 + 0.3 * np.sin(2 * np.pi * 13 * t)) * env(9.06, 12.6, 0.2, 0.2), 0.06)
for at, p in [(9.6, 0.5), (11.4, -0.3)]:
    seg = env(at, at + 0.8, 0.02, 0.05)
    sq = bp(noise(), 900, 2800) * seg * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 7 * t)))
    add(sq, 0.03, pan=p)
# Karakol içi: jeneratör uğultusu.
hum = sum(np.sin(2 * np.pi * 50 * h * t) / h for h in (1, 2, 3, 4))
add(lp(hum, 400) * env(12.6, 15.3, 0.2, 0.2), 0.012)
# Alarm sireni: projektörler kızardığı anda (15.3) başlar.
f = 650 + 350 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 1.1))
alarm = lp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)), 2200) * env(15.3, 17.7, 0.25, 0.4)
add(verb(alarm, 0.45), 0.03, pan=-0.2)

bed = np.stack([L, R], 1)
bed *= 2.0
bed = np.tanh(bed) * 0.9
bed *= np.clip((DUR - t) / 1.2, 0, 1)[:, None]  # sonda yumuşak kapanış
out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/bed_v2.wav'
w = wave.open(out, 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((np.clip(bed, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()
print('peak', float(np.abs(bed).max()), 'speech-part rms', float(np.sqrt((bed[:int(16.6 * SR)] ** 2).mean())))
