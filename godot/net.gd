extends Node
# Multiplayer klient: faqat serverdagi haqiqiy o'yinchilar ko'rsatiladi
var g
var ws: WebSocketPeer
var url := ""
var user := "Haydovchi"
var others := {}
var online := 0
var send_t := 0.0
var retry := 0.0
var hello := false
var got := {}
var token := ""
var synced := 0
var sent_money := 0
var waiting := false
var sync_t := 0.0

func sync(item := "", extra := {}) -> void:
	if token == "" or not ws or ws.get_ready_state() != WebSocketPeer.STATE_OPEN or (waiting and item == "" and extra.is_empty()): return
	var msg := {"token": token, "delta": 0 if waiting else g.money - synced, "fuel": g.more_fuel(), "damage": g.more_damage()}
	if item != "": msg.buy = item
	msg.merge(extra)
	sent_money = g.money
	synced = g.money
	waiting = true
	ws.send_text(JSON.stringify(msg))
var log: Label
var lines: Array[String] = []

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	log = Label.new()
	log.position = Vector2(330, 130)
	log.add_theme_constant_override("outline_size", 8)
	log.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(log)
	var edit := LineEdit.new()
	edit.placeholder_text = "Xabar yozing…"
	edit.max_length = 120
	edit.position = Vector2(360, 70)
	edit.size = Vector2(420, 48)
	edit.visible = false
	layer.add_child(edit)
	var b := TextureButton.new()
	b.texture_normal = preload("res://ui/chat.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.position = Vector2(730, 8)
	b.size = Vector2(60, 60)
	b.focus_mode = Control.FOCUS_NONE
	layer.add_child(b)
	b.pressed.connect(func():
		edit.visible = not edit.visible
		if edit.visible: edit.grab_focus())
	edit.text_submitted.connect(func(t: String):
		say(t)
		edit.clear()
		edit.visible = false)

func say(t: String) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN and t.strip_edges() != "":
		ws.send_text(JSON.stringify({"chat": t}))

func lat_lon(p: Vector3) -> Vector2:
	return Vector2(g.lat0 - p.z / 111320.0, g.lon0 + p.x / (111320.0 * cos(deg_to_rad(g.lat0))))

func local(lat: float, lon: float) -> Vector3:
	return Vector3((lon - g.lon0) * 111320.0 * cos(deg_to_rad(g.lat0)), 0, -(lat - g.lat0) * 111320.0)

func connect_now() -> void:
	ws = WebSocketPeer.new()
	hello = false
	waiting = false
	sync_t = 1.0
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	token = cfg.get_value("s", "token", "")
	synced = g.money
	if ws.connect_to_url(url.replace("ws://", "wss://"), preload("res://api.gd").tls()) != OK: ws = null

const Chars = preload("res://chars.gd")
var hp := 100
var armor := 0
var kills := 0

func send(msg: Dictionary) -> bool:
	if not ws or ws.get_ready_state() != WebSocketPeer.STATE_OPEN: return false
	ws.send_text(JSON.stringify(msg))
	return true

func status() -> String:
	if url == "": return "Oflayn"
	return "Onlayn: %d" % online if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN else "Ulanmoqda…"

func _process(dt: float) -> void:
	if url == "": return
	if ws == null or ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		for id in others.keys(): drop(id)
		retry -= dt
		if retry <= 0:
			retry = 3.0
			connect_now()
		return
	ws.poll()
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	sync_t -= dt
	if sync_t <= 0:
		sync_t = 2.0
		sync()
	send_t -= dt
	if send_t <= 0:
		send_t = 0.1
		var ll := lat_lon(g.hero.node.position if g.foot else g.car.position)
		var msg := {"token": token, "name": user, "car": g.vehicle.get_meta("name", "W124"), "lat": ll.x, "lon": ll.y,
			"yaw": g.hero_yaw if g.foot else g.yaw, "v": 0.0 if g.foot else g.v, "foot": g.foot, "ch": g.hero.id,
			"stars": g.police.stars, "cop": g.law.duty}
		if g.foot:
			var c := lat_lon(g.car.position)
			msg.car_at = [c.x, c.y, g.yaw]
		send(msg)
	while ws.get_available_packet_count() > 0:
		var m: Variant = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if m is Dictionary and m.get("type") == "near":
			online = int(m.online)
			apply(m.players)
		elif m is Dictionary and m.get("type") == "acc" and m.has("money"):
			waiting = false
			g.money = int(m.money) + (g.money - sent_money)
			synced = int(m.money)
			sent_money = synced
			g.wallet(m)
		elif m is Dictionary and m.get("type") == "acc" and m.get("error", "") == "token":
			# sessiya eskirgan: qaytadan kirish kerak
			var cfg := ConfigFile.new()
			cfg.load("user://save.cfg")
			cfg.set_value("s", "token", "")
			cfg.save("user://save.cfg")
			token = ""
			get_tree().paused = false
			get_tree().change_scene_to_file("res://garage.tscn")
			return
		elif m is Dictionary and m.get("type") == "hp":
			hp = int(m.hp)
			armor = int(m.armor)
			if int(m.kills) > kills: g.Profile.add("kills", int(m.kills) - kills)
			if int(m.kills) > kills and g.police: g.police.crime(2)
			kills = int(m.kills)
		elif m is Dictionary and m.get("type") == "jail":
			g.police.clear()
			g.law.jail(int(m.stars))
		elif m is Dictionary and m.get("type") == "dead":
			g.respawn("%s sizni yiqitdi" % m.by)
		elif m is Dictionary and m.get("type") == "chat":
			lines.append("%s: %s" % [m.name, m.text])
			while lines.size() > 5: lines.remove_at(0)
			log.text = "\n".join(lines)
		elif m is Dictionary and m.get("type") == "correct":
			g.car.position = local(m.lat, m.lon)
	for o in others.values():
		o.goal += Vector3(sin(o.yaw), 0, cos(o.yaw)) * o.v * dt
		o.node.position = o.node.position.lerp(o.goal, minf(1, dt * 8))
		o.node.rotation.y = lerp_angle(o.node.rotation.y, o.yaw, minf(1, dt * 8))

func apply(list: Array) -> void:
	var seen := {}
	for p in list:
		var id := int(p.id)
		var at := local(p.lat, p.lon)
		var foot: bool = p.get("foot", false)
		var ch: String = Chars.find(str(p.get("ch", "")))[0]
		var key := "%s|%s|%s" % [p.car, foot, ch]
		# ko'rinishi o'zgarsa (mashinadan tushdi, qahramon almashdi) qayta yasaymiz
		if others.has(id) and others[id].key != key: drop(id)
		if not others.has(id):
			var car: String = p.car if p.car in g.CARS else "sedan76"
			var h := {}
			var node: Node3D
			if foot:
				h = Chars.make(g, ch)
				Chars.play(h, "idle")
				node = h.node
			else:
				node = g.make_car(car, false)
			node.position = at
			var tag := Label3D.new()
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position.y = 2.4
			tag.pixel_size = 0.008
			tag.outline_size = 10
			node.add_child(tag)
			others[id] = {"node": node, "tag": tag, "name": p.name, "key": key, "h": h, "foot": foot, "park": null, "stars": 0, "goal": at, "yaw": float(p.yaw)}
		var o: Dictionary = others[id]
		if foot: Chars.play(o.h, "walk" if at.distance_to(o.goal) > 0.08 else "idle")
		var c: Variant = p.get("car_at")
		if foot and c is Array:
			if not o.park:
				o.park = g.make_car(p.car if p.car in g.CARS else "sedan76", false)
			o.park.position = local(c[0], c[1])
			o.park.rotation.y = c[2]
		o.goal = at
		o.stars = int(p.get("stars", 0))
		o.yaw = float(p.yaw)
		o.v = float(p.v)
		o.tag.text = "%s%s%s · %d m" % ["[Militsiya] " if p.get("cop", false) else "", o.name, " " + "★".repeat(o.stars) if o.stars > 0 else "", int(at.distance_to(g.car.position))]
		seen[id] = true
	for id in others.keys():
		if not seen.has(id): drop(id)

func drop(id: int) -> void:
	others[id].node.queue_free()
	if others[id].park: others[id].park.queue_free()
	others.erase(id)
