import asyncio, json, ssl
from websockets.asyncio.client import connect
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
async def join(lat):
    w = await connect("wss://xuss.net:20127", ssl=ctx, open_timeout=20)
    await w.send(json.dumps(dict(lat=lat, lon=68.78, yaw=0, v=0, name="test", car="W124")))
    return w
async def main():
    a = await join(38.5700); b = await join(38.5701)
    for _ in range(20):
        m = json.loads(await asyncio.wait_for(a.recv(), 10))
        if m.get("type") == "near" and m["players"]:
            print(ssl.get_server_certificate(("xuss.net", 20127)))   # ochiq sertifikat, maxfiy emas
            print("OK: shifrlangan aloqada ikki klient bir-birini ko'rdi"); return
    raise SystemExit("ko'rinmadi")
asyncio.run(main())
