"""Create exterior-only, stylized fictional game art in Godot scene units.
No mechanical parts, internal geometry, copied brand, or real-world scale.
CC0 1.0 original artwork authored for FK Game.
"""
from pathlib import Path
import struct, json, math
ROOT=Path(__file__).resolve().parents[1]/"godot/assets/quality"
ROOT.mkdir(parents=True,exist_ok=True)
materials=[
 ("Midnight alloy",[0.09,.13,.17,1],.62,.38),
 ("Graphite polymer",[.16,.18,.20,1],.08,.76),
 ("Ceramic panel",[.36,.43,.44,1],.32,.42),
 ("Amber badge",[.7,.35,.08,1],.34,.47),
 ("Oxide accent",[.22,.32,.29,1],.19,.68),
 ("Cold silver",[.46,.49,.51,1],.66,.37)
]
def emit_poly(poly, width, mat, pos, normals, groups):
 # Extrude a stylized 2D outer silhouette with a shallow bevel.
 cy=sum(p[0] for p in poly)/len(poly); cz=sum(p[1] for p in poly)/len(poly)
 n=len(poly)
 rings=[]
 for x,scale in [(-width*.5,.91),(-width*.42,1.),(width*.42,1.),(width*.5,.91)]:
  rings.append([(x,cy+(y-cy)*scale,cz+(z-cz)*scale) for y,z in poly])
 def tri(a,b,c):
  u=[b[i]-a[i] for i in range(3)];v=[c[i]-a[i] for i in range(3)]
  cross=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
  length=math.sqrt(sum(t*t for t in cross)) or 1
  no=tuple(t/length for t in cross)
  groups.setdefault(mat,[]).extend([(a,no),(b,no),(c,no)])
 for ring_a,ring_b in zip(rings,rings[1:]):
  for i in range(n):
   j=(i+1)%n
   tri(ring_a[i],ring_b[j],ring_b[i]);tri(ring_a[i],ring_a[j],ring_b[j])
 for i in range(1,n-1):
  tri(rings[0][0],rings[0][i+1],rings[0][i])
  tri(rings[-1][0],rings[-1][i],rings[-1][i+1])
def rounded(x,y,z,sy,sz,wide,mat,parts):
 # decorative face plate; all units fictional
 a=sy/2;b=sz/2;f=min(a,b)*.28
 poly=[(y-a+f,z-b),(y+a-f,z-b),(y+a,z-b+f),(y+a,z+b-f),(y+a-f,z+b),(y-a+f,z+b),(y-a,z+b-f),(y-a,z-b+f)]
 parts.append((poly,wide,mat,x))
def write(name,parts):
 groups={}
 for poly,width,material,shift in parts:
  tmp={}
  emit_poly(poly,width,material,[],[],tmp)
  for m,verts in tmp.items():groups.setdefault(m,[]).extend([((p[0]+shift,p[1],p[2]),n) for p,n in verts])
 buffer=bytearray(); views=[];accessors=[];primitives=[]
 def pack(vals,target,axis):
  while len(buffer)%4: buffer.append(0)
  off=len(buffer)
  for v in vals: buffer.extend(struct.pack("<fff",*v))
  view=len(views);views.append({"buffer":0,"byteOffset":off,"byteLength":len(buffer)-off,"target":34962})
  a={"bufferView":view,"componentType":5126,"count":len(vals),"type":"VEC3"}
  if axis:
   a["min"]=[min(v[i] for v in vals) for i in range(3)];a["max"]=[max(v[i] for v in vals) for i in range(3)]
  idx=len(accessors);accessors.append(a);return idx
 for m,vs in groups.items():
  p=pack([v[0] for v in vs],34962,True); n=pack([v[1] for v in vs],34962,False)
  primitives.append({"attributes":{"POSITION":p,"NORMAL":n},"material":m})
 data={"asset":{"version":"2.0","generator":"FK Game original fictional prop art"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"name":name,"primitives":primitives}],"materials":[{"name":n,"doubleSided":True,"pbrMetallicRoughness":{"baseColorFactor":c,"metallicFactor":m,"roughnessFactor":r}} for n,c,m,r in materials],"buffers":[{"byteLength":len(buffer)}],"bufferViews":views,"accessors":accessors}
 js=json.dumps(data,separators=(",",":")).encode(); js+=b" "*((-len(js))%4); buffer+=b"\0"*((-len(buffer))%4)
 glb=struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(buffer))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buffer),b"BIN\0")+buffer
 (ROOT/(name+".glb")).write_bytes(glb)
 print(name,len(glb),sum(len(g)//3 for g in groups.values()),"visual triangles")
def shape(p,coords,w,mat,x=0): p.append((coords,w,mat,x))
# Kartal 50: chunky angular prop shell, large dark grip and ceramic side accents.
p=[]
shape(p,[(-.013,-.21),(.048,-.235),(.090,-.20),(.104,-.030),(.080,.055),(.005,.064)],.080,0)
shape(p,[(-.008,-.066),(-.005,.034),(-.025,.055),(-.123,.065),(-.143,.027),(-.122,-.041)],.061,1)
shape(p,[(.011,-.219),(.064,-.219),(.077,-.076),(.055,-.055),(.014,-.076)],.086,2)
for sign in [-1,1]:
 for i in range(4):
  rounded(sign*.045,.047,-.130+i*.025,.020,.011,.003,1,p)
 rounded(sign*.047,.039,-.174,.014,.026,.004,3,p)
 rounded(sign*.031,-.075,.020,.066,.042,.004,4,p)
rounded(0,.094,-.115,.018,.128,.046,5,p)
write("kartal50",p)
# MT-76 Mehmetçik: broad futuristic exterior, sculpted plates and colored bands.
p=[]
shape(p,[(.008,-.52),(.088,-.49),(.109,-.15),(.075,.120),(.02,.10),(-.018,-.08)],.083,0)
shape(p,[(.003,.055),(.060,.11),(.072,.28),(.022,.31),(-.032,.26),(-.022,.11)],.073,1)
shape(p,[(.005,-.04),(-.115,-.042),(-.148,.006),(-.130,.056),(-.020,.047)],.058,1)
shape(p,[(-.015,-.25),(-.120,-.25),(-.135,-.204),(-.04,-.161),(.012,-.164)],.067,4)
shape(p,[(.003,-.49),(.075,-.47),(.092,-.25),(.053,-.22),(.006,-.24)],.096,2)
shape(p,[(.021,-.61),(.070,-.61),(.076,-.49),(.024,-.49)],.061,1)
for sign in [-1,1]:
 for i in range(5):
  rounded(sign*.053,.046,-.447+i*.034,.024,.020,.003,0,p)
 rounded(sign*.052,.045,-.20,.021,.07,.004,3,p)
 rounded(sign*.044,.047,.045,.022,.050,.005,5,p)
rounded(0,.098,-.28,.027,.27,.044,1,p)
write("mt76",p)
