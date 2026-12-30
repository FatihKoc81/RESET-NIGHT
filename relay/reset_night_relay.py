"""Private room relay for RESET NIGHT. Opaque engine packets only.
Deploy behind an authorized TLS reverse proxy at /reset-night.
Local development listener defaults to 127.0.0.1, never creates accounts.
"""
import asyncio, json, secrets, struct, time, os
from dataclasses import dataclass, field
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
HEADER = struct.Struct("<iBB")
GRACE = 30
ROOM_TTL = 7200
MAX_PACKET = 65536
MAX_ROOMS = 100
MAX_BYTES_PER_SECOND = 4 * 1024 * 1024

@dataclass
class Member:
    peer_id: int
    token: str
    ws: object | None = None
    generation: int = 0
    rate_start: float = field(default_factory=time.monotonic)
    rate: int = 0

@dataclass
class Room:
    code: str
    members: dict[int, Member] = field(default_factory=dict)
    locked: bool = False
    created: float = field(default_factory=time.monotonic)

rooms: dict[str, Room] = {}

def code_new():
    while True:
        code = "".join(secrets.choice(ALPHABET) for _ in range(10))
        if code not in rooms:
            return code

def peer_new(room):
    while True:
        pid = secrets.randbelow(2**30 - 2) + 2
        if pid not in room.members:
            return pid

async def send(ws, message):
    if ws is None: return False
    try:
        await ws.send(message if isinstance(message, bytes) else json.dumps(message,separators=(",",":")))
        return True
    except ConnectionClosed:
        return False

async def notify(room, message, omit=0):
    for pid, m in list(room.members.items()):
        if pid != omit: await send(m.ws,message)

async def close_room(room):
    if rooms.get(room.code) is not room: return
    rooms.pop(room.code,None)
    for m in list(room.members.values()):
        if m.ws:
            await send(m.ws,{"type":"closed"})
            await m.ws.close(code=1000,reason="room ended")

async def remove_member(room, member):
    if rooms.get(room.code) is not room or room.members.get(member.peer_id) is not member: return
    if member.peer_id == 1:
        await close_room(room)
    else:
        room.members.pop(member.peer_id,None)
        await notify(room,{"type":"leave","id":member.peer_id})

async def expire(room, member, generation):
    await asyncio.sleep(GRACE)
    if member.generation == generation and member.ws is None:
        await remove_member(room,member)

async def error(ws,msg):
    await send(ws,{"type":"error","message":msg})
    await ws.close(code=1008,reason="room unavailable")

async def connection(ws):
    if ws.request.path != "/reset-night":
        await ws.close(code=1008,reason="namespace not found"); return
    room = member = None
    try:
        raw = await asyncio.wait_for(ws.recv(),timeout=7)
        if not isinstance(raw,str) or len(raw)>512: return await error(ws,"Geçersiz oda isteği.")
        try: req=json.loads(raw)
        except (ValueError,TypeError): return await error(ws,"Geçersiz oda isteği.")
        if not isinstance(req,dict) or req.get("protocol") != 1:
            return await error(ws,"Oyun sürümü uyumsuz.")
        action=req.get("type")
        if action=="create":
            if len(rooms)>=MAX_ROOMS: return await error(ws,"Sunucu meşgul, daha sonra dene.")
            room=Room(code_new()); rooms[room.code]=room
            member=Member(1,secrets.token_urlsafe(32)); room.members[1]=member
        elif action in ("join","resume"):
            code=req.get("code")
            if not isinstance(code,str) or len(code)!=10 or any(c not in ALPHABET for c in code):
                return await error(ws,"Oda kodu hatalı.")
            room=rooms.get(code)
            if room is None or time.monotonic()-room.created>ROOM_TTL:
                return await error(ws,"Oda bulunamadı veya kapandı.")
            if action=="join":
                if room.locked or len(room.members)>=4 or room.members[1].ws is None:
                    return await error(ws,"Oda dolu veya kapalı.")
                member=Member(peer_new(room),secrets.token_urlsafe(32))
                room.members[member.peer_id]=member
            else:
                pid, token=req.get("id"),req.get("token")
                if not isinstance(pid,int) or not isinstance(token,str) or pid not in room.members:
                    return await error(ws,"Oda yeniden bağlanamadı.")
                member=room.members[pid]
                if not secrets.compare_digest(member.token,token) or member.ws is not None:
                    member=None
                    return await error(ws,"Oda yeniden bağlanamadı.")
        else:
            return await error(ws,"Geçersiz oda isteği.")
        member.ws=ws
        member.generation+=1
        await send(ws,{"type":"welcome","id":member.peer_id,"code":room.code,"token":member.token,
                       "peers":[p for p in room.members if p!=member.peer_id],"resumed":action=="resume"})
        if action=="join": await notify(room,{"type":"join","id":member.peer_id},member.peer_id)
        async for message in ws:
            if isinstance(message,str):
                if len(message)>256: break
                try: ctl=json.loads(message)
                except (ValueError,TypeError): break
                if not isinstance(ctl,dict): break
                if ctl.get("type")=="lock" and member.peer_id==1:
                    room.locked=bool(ctl.get("locked",True))
                elif ctl.get("type")=="leave":
                    await remove_member(room,member); return
                elif ctl.get("type")=="kick" and member.peer_id==1:
                    pid=ctl.get("id")
                    if isinstance(pid,int) and pid!=1 and pid in room.members:
                        target=room.members[pid]
                        if target.ws: await target.ws.close(code=1008,reason="room removed")
                        await remove_member(room,target)
                else: break
                continue
            if len(message)<HEADER.size or len(message)>MAX_PACKET: break
            now=time.monotonic()
            if now-member.rate_start>=1:
                member.rate_start=now; member.rate=0
            member.rate+=len(message)
            if member.rate>MAX_BYTES_PER_SECOND: break
            target,channel,mode=HEADER.unpack_from(message)
            if channel>16 or mode>2 or target==member.peer_id: continue
            packet=HEADER.pack(member.peer_id,channel,mode)+message[HEADER.size:]
            for pid,dest in list(room.members.items()):
                if pid==member.peer_id: continue
                if target==0 or target==pid or (target<0 and pid!=-target):
                    await send(dest.ws,packet)
    except (ConnectionClosed,asyncio.TimeoutError):
        pass
    finally:
        if member and member.ws is ws and room and rooms.get(room.code) is room:
            member.ws=None
            asyncio.create_task(expire(room,member,member.generation))

async def main():
    host=os.getenv("RN_RELAY_BIND","127.0.0.1")
    port=int(os.getenv("PORT","8765"))
    async with serve(connection,host,port,max_size=MAX_PACKET,max_queue=16,ping_interval=15,ping_timeout=15):
        print(f"RESET NIGHT relay ready {host}:{port}/reset-night",flush=True)
        await asyncio.Future()
if __name__=="__main__": asyncio.run(main())
