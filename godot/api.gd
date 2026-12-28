extends RefCounted
# serverga bitta so'rov yuborib, javobini kutadi
static func url(cfg: ConfigFile) -> String:
	var s: String = cfg.get_value("s", "server", "")
	return s if s != "" and s != "-" else "ws://xuss.net:20127"

static func ask(tree: SceneTree, address: String, msg: Dictionary) -> Dictionary:
	var ws := WebSocketPeer.new()
	if ws.connect_to_url(address) != OK: return {}
	var sent := false
	var end := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < end:
		ws.poll()
		var state := ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN and not sent:
			sent = true
			ws.send_text(JSON.stringify(msg))
		if ws.get_available_packet_count() > 0:
			var r = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			ws.close()
			return r if r is Dictionary else {}
		if state == WebSocketPeer.STATE_CLOSED: break
		await tree.process_frame
	return {}

static func store(cfg: ConfigFile, r: Dictionary) -> void:
	cfg.set_value("s", "name", r.name)
	if r.get("token"): cfg.set_value("s", "token", r.token)
	cfg.set_value("s", "money", int(r.money))
	for k in ["owned", "guns", "fuel", "damage"]: cfg.set_value("s", k, r[k])
	cfg.save("user://save.cfg")
