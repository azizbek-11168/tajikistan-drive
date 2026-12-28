"""Tajikistan Drive multiplayer. Ishga tushirish: pip install websockets && python server.py
Muhit: HOST (0.0.0.0), PORT (8765)"""
import asyncio, json, math, os, time, itertools
from websockets.asyncio.server import serve, broadcast

CELL = 0.01            # ~1 km panjara
MAX_SPEED = 90.0       # m/s
players, grid, ids = {}, {}, itertools.count(1)

def cell(p): return (int(p["lat"] // CELL), int(p["lon"] // CELL))
def meters(a, b):
    return math.hypot((a["lat"]-b["lat"])*111320, (a["lon"]-b["lon"])*111320*math.cos(math.radians(a["lat"])))
def valid(m):
    return all(isinstance(m.get(k), (int, float)) and math.isfinite(m[k]) for k in ("lat", "lon", "yaw", "v")) and abs(m["lat"]) < 85 and abs(m["lon"]) <= 180
def move(p, lat, lon):
    grid.get(cell(p), set()).discard(p["id"])
    p["lat"], p["lon"] = lat, lon
    grid.setdefault(cell(p), set()).add(p["id"])
def nearby(p):
    cx, cy = cell(p)
    for x in range(cx-1, cx+2):
        for y in range(cy-2, cy+3):
            for i in grid.get((x, y), ()):
                q = players[i]
                if i != p["id"] and meters(p, q) < 800:
                    yield q

async def handle(ws):
    me = None
    try:
        async for raw in ws:
            m = json.loads(raw)
            if not isinstance(m, dict): continue
            now = time.monotonic()
            if "chat" in m:
                text = str(m["chat"]).strip()[:120]
                if me and text and now - me.get("ct", 0) >= 1:
                    me["ct"] = now
                    out = json.dumps({"type": "chat", "name": me["name"], "text": text})
                    broadcast([p["ws"] for p in players.values()], out)
                continue
            if not valid(m): continue
            if me is None:
                if len(players) >= 50: break
                me = {"id": next(ids), "ws": ws, "name": str(m.get("name", "Haydovchi"))[:16], "car": str(m.get("car", "W124"))[:16],
                      "lat": m["lat"], "lon": m["lon"], "yaw": m["yaw"], "v": 0.0, "t": now}
                players[me["id"]] = me
                move(me, m["lat"], m["lon"])
                await ws.send(json.dumps({"type": "welcome", "id": me["id"]}))
                continue
            dt = max(now - me["t"], 0.05)
            if meters(me, m) > MAX_SPEED * dt + 15:      # teleport yoki juda katta tezlik
                await ws.send(json.dumps({"type": "correct", "lat": me["lat"], "lon": me["lon"]}))
                continue
            me.update(yaw=m["yaw"], v=max(-MAX_SPEED, min(MAX_SPEED, m["v"])), car=str(m.get("car", me["car"]))[:16], t=now)
            move(me, m["lat"], m["lon"])
    except Exception:
        pass
    finally:
        if me:
            grid.get(cell(me), set()).discard(me["id"])
            players.pop(me["id"], None)

async def tick():
    while True:
        await asyncio.sleep(0.1)
        for p in list(players.values()):
            near = [{k: q[k] for k in ("id", "name", "car", "lat", "lon", "yaw", "v")} for q in itertools.islice(nearby(p), 30)]
            try: await asyncio.wait_for(p["ws"].send(json.dumps({"type": "near", "players": near, "online": len(players)})), 0.2)
            except Exception: pass

async def main():
    async with serve(handle, os.getenv("HOST", "0.0.0.0"), int(os.getenv("PORT", "8765")), max_size=2048, ping_interval=10, ping_timeout=20):
        await tick()

if __name__ == "__main__":
    asyncio.run(main())
