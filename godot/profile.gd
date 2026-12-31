extends RefCounted
# XP, statistika, topshiriqlar va sozlamalar. Pul bu yerda saqlanmaydi: u save.cfg va serverda.
const PATH := "user://profile.cfg"
# [id, guruh, nom, statistika, maqsad, XP, somoni]
const TASKS := [
	["d_km", "daily", "5 km yo‘l yuring", "km", 5, 100, 100],
	["d_pas", "daily", "3 yo‘lovchi tashing", "passengers", 3, 120, 150],
	["d_race", "daily", "1 poygada g‘olib bo‘ling", "races", 1, 150, 200],
	["d_play", "daily", "15 daqiqa o‘ynang", "minutes", 15, 100, 100],
	["w_km", "weekly", "40 km yo‘l yuring", "km", 40, 500, 700],
	["w_pas", "weekly", "20 yo‘lovchi tashing", "passengers", 20, 600, 900],
	["w_del", "weekly", "5 ta yuk yetkazing", "deliveries", 5, 500, 800],
	["a_km", "ach", "Tajribali haydovchi: 100 km", "km", 100, 1000, 1500],
	["a_pas", "ach", "Usta taksichi: 100 yo‘lovchi", "passengers", 100, 1000, 1500],
	["a_race", "ach", "Poygachi: 25 g‘alaba", "races", 25, 1200, 1500],
	["a_coin", "ach", "Xazinachi: 200 tanga yig‘ing", "coins", 200, 800, 1000],
	["a_rob", "ach", "Bankdan 5 marta qochib qutuling", "robberies", 5, 800, 1000],
]
const RANKS := ["Yangi haydovchi", "Haydovchi", "Tajribali", "Usta", "Professional", "Afsona"]

static var c: ConfigFile

static func data() -> ConfigFile:
	if c == null:
		c = ConfigFile.new()
		c.load(PATH)
	return c

static func write() -> void:
	data().save(PATH)

static func stat(n: String) -> float:
	return data().get_value("stat", n, 0.0)

static func add(n: String, v := 1.0) -> void:
	data().set_value("stat", n, stat(n) + v)

static func period(group: String) -> int:
	if group == "ach": return 0
	var day := int((Time.get_unix_time_from_system() + 5 * 3600) / 86400)  # Dushanbe vaqti
	return day if group == "daily" else (day + 3) / 7

# davr almashsa, hisob shu paytdagi statistikadan boshlanadi
static func roll() -> void:
	for group in ["daily", "weekly"]:
		if data().get_value("period", group, -1) == period(group): continue
		data().set_value("period", group, period(group))
		for t in TASKS:
			if t[1] != group: continue
			data().set_value("base", t[0], stat(t[3]))
			data().set_value("claim", t[0], false)
	write()

static func progress(t: Array) -> float:
	return minf(t[4], stat(t[3]) - data().get_value("base", t[0], 0.0))

static func claimed(t: Array) -> bool:
	return data().get_value("claim", t[0], false)

static func ready_count() -> int:
	return TASKS.filter(func(t): return not claimed(t) and progress(t) >= t[4]).size()

static func xp() -> int:
	return int(data().get_value("p", "xp", 0))

# [daraja, shu darajadagi XP, keyingisigacha]
static func level() -> Array:
	var x := xp()
	var l := 1
	while x >= l * 500:
		x -= l * 500
		l += 1
	return [l, x, l * 500]

static func rank() -> String:
	return RANKS[mini((level()[0] - 1) / 3, RANKS.size() - 1)]

static func setting(n: String, def: Variant) -> Variant:
	return data().get_value("set", n, def)

static func set_setting(n: String, v: Variant) -> void:
	data().set_value("set", n, v)
	write()
	apply()

static func apply() -> void:
	Engine.max_fps = setting("fps", 60)
	var vol: float = setting("volume", 1.0)
	AudioServer.set_bus_mute(0, vol <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.001)))
