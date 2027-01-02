"""Tajikistan Drive multiplayer. Ishga tushirish: pip install websockets && python server.py
Muhit: HOST (0.0.0.0), PORT (8765)"""
import ssl, subprocess
import sqlite3, hashlib, hmac, secrets
import asyncio, json, math, os, time, itertools
from websockets.asyncio.server import serve, broadcast

CELL = 0.01            # ~1 km panjara
MAX_SPEED = 90.0       # m/s
players, grid, ids = {}, {}, itertools.count(1)

# Akkauntlar: parol xeshlanadi, balans faqat serverda o'zgaradi
db = sqlite3.connect(os.getenv("DB", os.path.join(os.path.dirname(os.path.abspath(__file__)), "game.db")))
os.umask(0o077)
db.execute("CREATE TABLE IF NOT EXISTS u(name TEXT PRIMARY KEY COLLATE NOCASE, salt BLOB, hash BLOB, token TEXT, data TEXT)")
db.execute("CREATE TABLE IF NOT EXISTS f(a TEXT COLLATE NOCASE, b TEXT COLLATE NOCASE, PRIMARY KEY(a,b))")
CARS = {"W124":0,"hatch79":300,"compact84":500,"coupe72":900,"sedan76":1200,"saloon68":1800,"wagon79":2200,"suv90":3000,"cargovan75":1500}
GUNS = {"Pistolet":500,"Ov miltig'i":1500,"AK-74":2500,"SVD":4000,"MP5":1800,"Pulemyot":6000}
SKINS = {"Male_Adult_05":800,"Female_Adult_04":800,"Business_Male_01":1800,"Business_Female_01":1800,
         "blocky_01_hero":1000,"blocky_03_knight":2000,"blocky_05_wizard":2000,"blocky_06_pirate":2200,
         "blocky_07_astronaut":3500,"blocky_08_robot":4000,"blocky_09_zombie":1200,"blocky_19_princess":3500}
# qurol: (zarar, masofa m, oraliq s)
WEAPONS = {"Pistolet":(20,45,.4),"Ov miltig'i":(45,25,.9),"AK-74":(15,70,.18),"SVD":(60,160,1.2),"MP5":(11,40,.11),"Pulemyot":(14,80,.12)}
ARMOR = 300
fails, conns, regs = {}, {}, {}
HERE = os.path.dirname(os.path.abspath(__file__))
def th(token): return hashlib.sha256(str(token).encode()).hexdigest()

def tls():
    # maxfiy kalit faqat serverda yaratiladi va serverdan chiqmaydi
    d = os.getenv("CERT_DIR", HERE)
    crt, key = os.path.join(d, "cert.pem"), os.path.join(d, "key.pem")
    if not os.path.exists(key):
        subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-nodes","-days","1825","-subj","/CN=xuss.net",
                        "-addext","subjectAltName=DNS:xuss.net","-keyout",key,"-out",crt], check=True, capture_output=True)
        os.chmod(key, 0o600)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    ctx.load_cert_chain(crt, key)
    return ctx

def reply(name, data, token=None, error=""):
    return json.dumps({"type":"acc","ok":not error,"error":error,"name":name,"token":token, **data})
def bad(error): return json.dumps({"type":"acc","ok":False,"error":error})
def digest(pw, salt): return hashlib.pbkdf2_hmac("sha256", pw.encode(), salt, 100_000)
def find(token):
    return db.execute("SELECT name,data FROM u WHERE token=? AND json_extract(data,'$.exp')>?", (th(token), time.time())).fetchone() if token else None

def social(name, m):
    # a -> b yozuvi so'rov; ikki tomonlama yozuv do'stlik
    op, other, error = m.get("social"), str(m.get("who", ""))[:16], ""
    if op in ("add", "remove"):
        row = db.execute("SELECT name FROM u WHERE name=?", (other,)).fetchone()
        if not row or row[0].lower() == name.lower(): error = "Bunday o'yinchi topilmadi"
        elif op == "add":
            if db.execute("SELECT COUNT(*) FROM f WHERE a=?", (name,)).fetchone()[0] >= 100: error = "Ro'yxat to'lgan"
            else: db.execute("INSERT OR IGNORE INTO f VALUES(?,?)", (name, row[0]))
        else: db.execute("DELETE FROM f WHERE (a=? AND b=?) OR (a=? AND b=?)", (name, row[0], row[0], name))
        db.commit()
    online = {p["name"].lower() for p in players.values()}
    def people(sql): return [{"name": r[0], "online": r[0].lower() in online} for r in db.execute(sql, (name,))]
    top = db.execute("SELECT name, json_extract(data,'$.money')+IFNULL(json_extract(data,'$.dep'),0)-IFNULL(json_extract(data,'$.loan'),0) w FROM u ORDER BY w DESC, name LIMIT 20")
    return json.dumps({"type": "social", "ok": not error, "error": error,
        "friends": people("SELECT x.b FROM f x JOIN f y ON y.a=x.b AND y.b=x.a WHERE x.a=?"),
        "incoming": people("SELECT a FROM f x WHERE b=? AND NOT EXISTS(SELECT 1 FROM f y WHERE y.a=x.b AND y.b=x.a)"),
        "sent": people("SELECT b FROM f x WHERE a=? AND NOT EXISTS(SELECT 1 FROM f y WHERE y.a=x.b AND y.b=x.a)"),
        "top": [{"name": r[0], "money": r[1]} for r in top]})

async def account(m, ip):
    if "auth" in m:
        name, pw = str(m.get("user","")).strip(), str(m.get("pass",""))
        if not (3 <= len(name) <= 16 and name.replace("_","").isalnum()): return bad("Login: 3-16 harf yoki raqam")
        if not 6 <= len(pw) <= 64: return bad("Parol kamida 6 belgi")
        row = db.execute("SELECT salt,hash,data,name FROM u WHERE name=?", (name,)).fetchone()
        token = secrets.token_hex(24)
        if m["auth"] == "register":
            if row: return bad("Bu login band")
            recent = [t for t in regs.get(ip, []) if time.time() - t < 3600]
            if len(recent) >= 5: return bad("Juda ko'p ro'yxatdan o'tish. Keyinroq urining")
            regs[ip] = recent + [time.time()]
            salt = os.urandom(16)
            data = {"money":0,"owned":["W124"],"guns":[],"fuel":100.0,"damage":0.0,"exp":time.time()+30*86400}
            h = await asyncio.to_thread(digest, pw, salt)
            try: db.execute("INSERT INTO u VALUES(?,?,?,?,?)", (name,salt,h,th(token),json.dumps(data)))
            except sqlite3.IntegrityError: return bad("Bu login band")
        else:
            key, now = name.lower(), time.monotonic()
            tries = [t for t in fails.get(key, []) if now - t < 60]
            if len(tries) >= 8: return bad("Ko'p urinish. 1 daqiqa kuting")
            if not row or not hmac.compare_digest(row[1], await asyncio.to_thread(digest, pw, row[0])):
                fails[key] = tries + [now]
                return bad("Login yoki parol xato")
            data, name = json.loads(row[2]), row[3]
            data["exp"] = time.time() + 30*86400
            db.execute("UPDATE u SET token=?, data=? WHERE name=?", (th(token), json.dumps(data), name))
        db.commit()
        return reply(name, data, token)
    row = find(m.get("token"))
    if not row: return bad("token")
    name, data = row[0], json.loads(row[1])
    if "social" in m: return social(name, m)
    error, now = "", time.time()
    d = m.get("delta", 0)
    if isinstance(d, int):
        if d > 0:   # daromad cheklangan: zaxira 3000, sekundiga 10
            room = min(3000, data.get("room", 3000) + (now - data.get("at", now)) * 10)
            d = min(d, int(room))
            data["room"], data["at"] = room - d, now
        data["money"] = max(0, data["money"] + d)
    for k in ("fuel","damage"):
        if isinstance(m.get(k), (int,float)) and 0 <= m[k] <= 100: data[k] = m[k]
    # bank: omonat kuniga 1%, qarz kuniga 5%
    for k, at, rate in (("dep","dep_at",0.01), ("loan","loan_at",0.05)):
        days = int((now - data.get(at, now)) // 86400)
        if data.get(k, 0) and days > 0:
            data[k] = int(data[k] * (1 + rate) ** min(days, 60))
            data[at] += days * 86400
    op, n = m.get("bank"), m.get("n")
    if op and type(n) is int and 0 < n <= 100000:
        dep, loan = data.get("dep", 0), data.get("loan", 0)
        if op == "dep" and data["money"] >= n:
            data.update(money=data["money"]-n, dep=dep+n, dep_at=data.get("dep_at", now) if dep else now)
        elif op == "wd" and dep >= n: data.update(money=data["money"]+n, dep=dep-n)
        elif op == "loan" and not loan and n <= 5000: data.update(money=data["money"]+n, loan=n, loan_at=now)
        elif op == "pay" and min(n, loan, data["money"]) > 0:
            paid = min(n, loan, data["money"])
            data.update(money=data["money"]-paid, loan=loan-paid)
        else: error = "Amalni bajarib bo'lmadi"
    if m.get("rob"):
        if now - data.get("rob_at", 0) >= 600:
            data["money"] += secrets.randbelow(1501) + 1500
            data["rob_at"] = now
        else: error = "Seyf hali bo'sh"
    item = m.get("buy")
    if item:
        item = str(item)
        bag, price = next(((b, shop[item]) for b, shop in (("owned", CARS), ("guns", GUNS), ("skins", SKINS)) if item in shop), ("skins", None))
        data.setdefault(bag, [])
        if price is None: error = "Bunday mahsulot yo'q"
        elif item in data[bag]: error = "Allaqachon sotib olingan"
        elif data["money"] < price: error = "Pul yetmaydi"
        else:
            data["money"] -= price
            data[bag].append(item)
    db.execute("UPDATE u SET data=? WHERE name=?", (json.dumps(data), name))
    db.commit()
    return reply(name, data, error=error)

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

def state(p):
    return json.dumps({"type": "hp", "hp": p["hp"], "armor": p["armor"], "kills": p["kills"]})

def account_data(p):
    row = find(p.get("token"))
    return (row[0], json.loads(row[1])) if row else (None, None)

# urilish serverda hisoblanadi: qurol egaligi, masofa va tezlik tekshiriladi
def shoot(me, m, now):
    name, data = account_data(me)
    gun, q = str(m.get("gun")), players.get(m.get("shot") if type(m.get("shot")) is int else None)
    if not data or gun not in WEAPONS or gun not in data.get("guns", []) or not me["foot"]: return []
    damage, reach, wait = WEAPONS[gun]
    if now - me["st"] < wait: return []
    me["st"] = now
    me["safe"] = 0          # otgan o'yinchi himoyasini yo'qotadi
    if not q or q is me or not q["foot"] or now < q["safe"] or meters(me, q) > reach: return []
    return hurt(me, q, damage)

def hurt(me, q, damage):
    soak = min(q["armor"], damage * 2 // 3)
    q["armor"] -= soak
    q["hp"] -= damage - soak
    if q["hp"] > 0: return [(q, state(q))]
    q.update(hp=100, armor=0, safe=time.monotonic() + 6)
    me["kills"] += 1
    note = json.dumps({"type": "chat", "name": "Server", "text": "%s %s ni yiqitdi" % (me["name"], q["name"])})
    return [(q, json.dumps({"type": "dead", "by": me["name"]})), (q, state(q)), (me, state(me))] + [(p, note) for p in players.values()]

# granata: 35 m gacha tashlanadi, 7 m radius, 6 soniyada bir
def nade(me, m, now):
    at = m.get("nade")
    if not account_data(me)[0] or not me["foot"] or now < me["nade_t"] or not (isinstance(at, list) and len(at) == 2
            and all(type(v) in (int, float) and math.isfinite(v) for v in at)): return []
    spot = {"lat": at[0], "lon": at[1]}
    if meters(me, spot) > 35: return []
    me["nade_t"], me["safe"] = now + 6, 0
    out = []
    for q in list(players.values()):
        if q is not me and q["foot"] and now >= q["safe"] and meters(q, spot) < 7: out += hurt(me, q, 60)
    return out

def heal(me, m, now):
    n = m.get("heal")
    if type(n) is not int or not 0 < n <= 100 or now < me["heal_t"]: return []
    me["heal_t"] = now + 10
    me["hp"] = min(100, me["hp"] + n)
    return [(me, state(me))]

# militsiyadagi o'yinchi yonidagi qidiruvdagini hibsga oladi
def arrest(me, m, now):
    name, data = account_data(me)
    q = players.get(m.get("arrest") if type(m.get("arrest")) is int else None)
    if not data or not me["cop"] or not q or q is me or q["stars"] < 1 or meters(me, q) > 8 or now < me["arrest_t"]: return []
    me["arrest_t"] = now + 60
    stars, q["stars"] = q["stars"], 0
    data["money"] += 200
    db.execute("UPDATE u SET data=? WHERE name=?", (json.dumps(data), name)); db.commit()
    note = json.dumps({"type": "chat", "name": "Server", "text": "Militsiya %s %s ni hibsga oldi" % (me["name"], q["name"])})
    return [(q, json.dumps({"type": "jail", "stars": stars}))] + [(p, note) for p in players.values()]

def buy_armor(me):
    name, data = account_data(me)
    if not data or data["money"] < ARMOR or me["armor"] >= 100: return []
    data["money"] -= ARMOR
    db.execute("UPDATE u SET data=? WHERE name=?", (json.dumps(data), name)); db.commit()
    me["armor"] = 100
    return [(me, state(me))]

async def handle(ws):
    me = None
    ip = (ws.remote_address or ["?"])[0]
    if conns.get(ip, 0) >= 8: return
    conns[ip] = conns.get(ip, 0) + 1
    window, count = 0, 0
    try:
        async for raw in ws:
            sec = int(time.monotonic())
            if sec != window: window, count = sec, 0
            count += 1
            if count > 40: break      # spam
            m = json.loads(raw)
            if not isinstance(m, dict): continue
            now = time.monotonic()
            if "auth" in m or ("token" in m and "lat" not in m):
                await ws.send(await account(m, ip))
                continue
            if "chat" in m:
                text = str(m["chat"]).strip()[:120]
                if me and text and now - me.get("ct", 0) >= 1:
                    me["ct"] = now
                    out = json.dumps({"type": "chat", "name": me["name"], "text": text})
                    broadcast([p["ws"] for p in players.values()], out)
                continue
            if any(k in m for k in ("shot", "armor", "arrest", "nade", "heal")):
                if me:
                    for p, out in (shoot(me, m, now) if "shot" in m else arrest(me, m, now) if "arrest" in m else nade(me, m, now) if "nade" in m
                                   else heal(me, m, now) if "heal" in m else buy_armor(me)):
                        broadcast([p["ws"]], out)
                continue
            if not valid(m): continue
            if me is None:
                if len(players) >= 50: break
                row = find(m.get("token"))
                if row: m["name"] = row[0]
                else: m["name"] = "Mehmon %d" % (hash(ip) % 1000)
                me = {"id": next(ids), "ws": ws, "name": str(m.get("name", "Haydovchi"))[:16], "car": str(m.get("car", "W124"))[:16],
                      "lat": m["lat"], "lon": m["lon"], "yaw": m["yaw"], "v": 0.0, "t": now,
                      "token": m.get("token"), "foot": False, "ch": "", "car_at": None,
                      "hp": 100, "armor": 0, "kills": 0, "stars": 0, "cop": False, "arrest_t": 0, "nade_t": 0, "heal_t": 0, "st": 0, "safe": now + 6}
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
            c = m.get("car_at")
            me.update(stars=m["stars"] if type(m.get("stars")) is int and 0 <= m["stars"] <= 3 else 0, cop=m.get("cop") is True, foot=m.get("foot") is True, ch=str(m.get("ch", ""))[:24], token=m.get("token"),
                      car_at=c if isinstance(c, list) and len(c) == 3 and all(isinstance(x, (int, float)) and math.isfinite(x) for x in c) else None)
    except Exception:
        pass
    finally:
        conns[ip] -= 1
        if me:
            grid.get(cell(me), set()).discard(me["id"])
            players.pop(me["id"], None)

async def tick():
    while True:
        await asyncio.sleep(0.1)
        for p in list(players.values()):
            near = [{k: q[k] for k in ("id", "name", "car", "lat", "lon", "yaw", "v", "foot", "ch", "car_at", "stars", "cop")} for q in itertools.islice(nearby(p), 30)]
            try: await asyncio.wait_for(p["ws"].send(json.dumps({"type": "near", "players": near, "online": len(players)})), 0.2)
            except Exception: pass

async def main():
    async with serve(handle, os.getenv("HOST", "0.0.0.0"), int(os.getenv("PORT", "8765")), ssl=tls(), max_size=2048, ping_interval=10, ping_timeout=20):
        await tick()

if __name__ == "__main__":
    asyncio.run(main())
