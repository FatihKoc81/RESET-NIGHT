import hashlib, io, sys, zipfile, re, subprocess, xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image, ImageChops, ImageStat
apk, aapt = sys.argv[1:3]
assets = Path('godot/assets')
expected = {'reset_night_icon.png':'acf04376ef8253a16d4ce08ee1d30d9fad2b79f22590a580e1e4816943d6d3ad',
'reset_night_adaptive_foreground.png':'5ef7a323c5c237ce6c0d6d49e42c3646fe3cec5982952604a375f5fb6a902b22',
'reset_night_adaptive_background.png':'804f3b63300c9a6fb7ea715b23d5871e97930b36ad3d83ed6d83038f5aae2035',
'reset_night_adaptive_monochrome.png':'84ee4b2962e002fe18bf1e8fa390a9b484f24a4bb8c1d22e9d78cec9b0a8e445',
'reset_night_tv_banner.png':'70ee417256493cfa372fa8746b5d40d277de300e60fc207b1bed87354a08366d'}
for n,h in expected.items():assert hashlib.sha256((assets/n).read_bytes()).hexdigest()==h,n
manifest=subprocess.check_output([aapt,'dump','xmltree',apk,'AndroidManifest.xml'],text=True)
assert 'android.intent.category.LEANBACK_LAUNCHER' in manifest and 'android.intent.category.LAUNCHER' in manifest
assert 'android:banner' in manifest
for name in ['android.software.leanback','android.hardware.touchscreen']:
 m=re.search(r'E: uses-feature[^\n]*\n([^\n]*\n){0,1}[^\n]*'+re.escape(name)+r'[^\n]*\n[^\n]*android:required[^\n]*0x0\b',manifest)
 assert m, (name,manifest)
resources=subprocess.check_output([aapt,'dump','resources',apk],text=True)
assert 'drawable/reset_night_tv_banner' in resources
with zipfile.ZipFile(apk) as z:
 ns=z.namelist()
 candidates=[n for n in ns if re.search(r'res/drawable-xhdpi[^/]*/reset_night_tv_banner\.(png|webp)$',n)]
 assert len(candidates)==1,candidates
 banner=Image.open(io.BytesIO(z.read(candidates[0]))).convert('RGB')
 ref=Image.open(assets/'reset_night_tv_banner.png').convert('RGB')
 assert banner.size == (320,180) and ImageChops.difference(banner,ref).getbbox() is None
 for basename, candidate in [('reset_night_icon.png','icon'),('reset_night_adaptive_foreground.png','icon_foreground'),('reset_night_adaptive_background.png','icon_background'),('reset_night_adaptive_monochrome.png','icon_monochrome')]:
  paths=[n for n in ns if re.search(r'res/mipmap-xxxhdpi[^/]*/'+candidate+r'\.(png|webp)$',n)]
  assert len(paths)==1,paths
  image=Image.open(io.BytesIO(z.read(paths[0]))).convert('RGBA')
  ref=Image.open(assets/basename).convert('RGBA').resize(image.size,Image.Resampling.LANCZOS)
  # Export uses Godot's WebP encoding; compare visible premultiplied pixels rather than lossy file bytes.
  def composite(im):
   bg=Image.new('RGBA',im.size,(0,0,0,255));return Image.alpha_composite(bg,im).convert('RGB')
  rms=ImageStat.Stat(ImageChops.difference(composite(image),composite(ref))).rms
  assert max(rms)<25,(basename,image.size,rms)
  if candidate=='icon_foreground':
   assert image.size==(432,432) and image.getchannel('A').getextrema()==(255,255),'Adaptive mask must no longer show an empty black border'
  print('Verified exact approved image represented in actual APK:',candidate,image.size,'RMS',rms)
 assert 'res/mipmap-anydpi-v26/icon.xml' in ns
print('PASS actual APK normal and LEANBACK launcher, optional TV/touchscreen, exact 320x180 banner pixels and matching launcher icons')
