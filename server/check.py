import asyncio, json
from websockets.asyncio.client import connect
async def join(name, lat):
    w = await connect("ws://xuss.net:20127", open_timeout=20)
    await w.send(json.dumps(dict(lat=lat, lon=68.78, yaw=0, v=0, name=name, car="W124")))
    return w
async def main():
    a = await join("A", 38.5700); b = await join("B", 38.5701)
    for _ in range(20):
        m = json.loads(await asyncio.wait_for(a.recv(), 10))
        if m.get("type") == "near" and any(p["name"] == "B" for p in m["players"]):
            print("OK: internet orqali ikki klient bir-birini ko'rdi"); return
    raise SystemExit("B ko'rinmadi")
asyncio.run(main())
