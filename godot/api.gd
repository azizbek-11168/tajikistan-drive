extends RefCounted
# serverga bitta so'rov yuborib, javobini kutadi
# serverning ochiq sertifikati: faqat shu serverga ishoniladi
const CERT := """-----BEGIN CERTIFICATE-----
MIIDHDCCAgSgAwIBAgIUWAvwf0F8PC+xUfFSkkY9lc+rbhYwDQYJKoZIhvcNAQEL
BQAwEzERMA8GA1UEAwwIeHVzcy5uZXQwHhcNMjYxMjI4MDczODEwWhcNMzExMjI3
MDczODEwWjATMREwDwYDVQQDDAh4dXNzLm5ldDCCASIwDQYJKoZIhvcNAQEBBQAD
ggEPADCCAQoCggEBAJmqWXduoKl5OW0escKm79oTyjvZrQy8koQsyYLiaGrkml8W
d9eNw1NzrWMQ14/Gp8AjIT/mSPXPx/VTBisAMxtNCqBvI2yk1s848Co77K8KXWrW
skvD1EcCjIV7loWvXvHiVDY3ZQ82H8ikIeuGNd4Ew0/BFuIXQ2H5a+rQQJ2qi7Pk
svsc1QT+DIvn4EunvyUZpqm6DqTj8eAoCswD9s3IZq23Lc4j9W+1lqyTa3q5y9Bd
IOGwDTMwnhJCKIm72tkwqNqDhogHxp5ZbCGxNEeM5ANdCDq2pbyBWBQ4aMS/pgkh
PTFrfOEwxwGT+qts9g/HvDvO2xbg5Pv6d8Nz3RkCAwEAAaNoMGYwHQYDVR0OBBYE
FL4i6hyF6aUwMIlLHs6xTpdspN8TMB8GA1UdIwQYMBaAFL4i6hyF6aUwMIlLHs6x
TpdspN8TMA8GA1UdEwEB/wQFMAMBAf8wEwYDVR0RBAwwCoIIeHVzcy5uZXQwDQYJ
KoZIhvcNAQELBQADggEBAJAAznKvuCJ/g+34+Ri3/O57ySLSPiaCF/30pdDwgWUe
EDhduQVwyE/VqOxti/tAUW2hv/Ctf+P/rcWtsKOCVKSH/CxzxsccFl84bVKqNOqM
LT6tQPvYYUWEz1xuBsTlBPVnaMi6dliBUGhudF4oRfoforh2r4cB2m/8652sZNW4
4m8xd2ZutPGOL7iS/Uz7m0Rd7km7/AIfl+UoZ9TnVPyAGtK56fhFu6sKB7MY+qhJ
sUUC7CfbKHXssUUozm4T3Rr3Dk03Q0mUKJ79Y3uaT1+hjYnSck2AyJ/8GP6HiVwz
UIoUyUjH56qMIhj3PiTN9t8PnuO+W7OmXTrGkBLCMlw=
-----END CERTIFICATE-----
"""

static func tls() -> TLSOptions:
	var c := X509Certificate.new()
	c.load_from_string(CERT)
	return TLSOptions.client(c, "xuss.net")

static func url(cfg: ConfigFile) -> String:
	var s: String = cfg.get_value("s", "server", "")
	return s.replace("ws://", "wss://") if s != "" and s != "-" else "wss://xuss.net:20127"

static func ask(tree: SceneTree, address: String, msg: Dictionary) -> Dictionary:
	var ws := WebSocketPeer.new()
	if ws.connect_to_url(address, tls()) != OK: return {}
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
	cfg.set_value("s", "skins", r.get("skins", []))
	for k in ["dep", "loan"]: cfg.set_value("s", k, int(r.get(k, 0)))
	cfg.save("user://save.cfg")
