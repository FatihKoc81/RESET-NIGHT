import asyncio,json,struct,sys
from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed
URL=sys.argv[1]
async def cmd(ws,data):
    await ws.send(json.dumps({"protocol":1,**data}))
async def recv(ws):
    return json.loads(await ws.recv())
async def expect_error(data):
    async with connect(URL) as ws:
        await cmd(ws,data)
        assert (await recv(ws))["type"]=="error"
async def main():
    host=await connect(URL)
    await cmd(host,{"type":"create"}); h=await recv(host); assert h["id"]==1
    await expect_error({"type":"join","code":"AAAAAAAAAA"})
    guests=[]
    for i in range(3):
        g=await connect(URL)
        await cmd(g,{"type":"join","code":h["code"]}); w=await recv(g)
        assert w["id"]!=1 and w["type"]=="welcome"; guests.append((g,w))
        for client in [host]+[x[0] for x in guests[:-1]]:
            n=await recv(client); assert n["type"]=="join" and n["id"]==w["id"]
    await expect_error({"type":"join","code":h["code"]})
    # Relay must stamp actual source ID, cannot be spoofed by packet sender.
    guest,w=guests[0]; await guest.send(struct.pack("<iBB",1,0,2)+b"opaque")
    p=await host.recv(); assert struct.unpack_from("<iBB",p)==(w["id"],0,2) and p[6:]==b"opaque"
    await guest.close()
    await expect_error({"type":"resume","code":h["code"],"id":w["id"],"token":"wrong"})
    resumed=await connect(URL)
    await cmd(resumed,{"type":"resume","code":h["code"],"id":w["id"],"token":w["token"]})
    r=await recv(resumed); assert r["id"]==w["id"] and r["resumed"]
    await host.send(json.dumps({"type":"lock","locked":True}))
    await resumed.send(json.dumps({"type":"leave"}))
    for client in [host]+[x[0] for x in guests[1:]]:
        n=await recv(client); assert n["type"]=="leave" and n["id"]==w["id"]
    await expect_error({"type":"join","code":h["code"]})
    await host.send(json.dumps({"type":"leave"}))
    for client,_ in guests[1:]:
        n=await recv(client); assert n["type"]=="closed"
    print("PASS private room code, capacity 4, isolated/authenticated reconnect, source identity, lock and host closure")
asyncio.run(main())
