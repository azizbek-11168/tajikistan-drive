extends Node
# Haqiqiy dunyo: OpenStreetMap dan istalgan joyning ko'cha va binolari
const ACTIVE := "user://active.json"
const DIR := "user://tiles"
const RADIUS := 1000.0
const MAX_FILES := 20
const DAY := 86400
const PRESETS := [["Душанбе", 38.5765, 68.7866], ["Хуҷанд", 40.2826, 69.6222], ["Тошкент", 41.3111, 69.2797], ["Istanbul", 41.0082, 28.9784], ["London", 51.5074, -0.1278], ["New York", 40.7549, -73.984], ["Tokyo", 35.6812, 139.7671]]
var endpoints := ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"]
var search_url := "https://nominatim.openstreetmap.org/search?format=json&limit=1&q="
var headers := PackedStringArray(["User-Agent: tajikistan-drive-game/1.0"])
var error := ""

# server manzillarini user://provider.cfg orqali almashtirish mumkin
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := ConfigFile.new()
	if f.load("user://provider.cfg") == OK:
		endpoints = f.get_value("map", "overpass", endpoints)
		search_url = f.get_value("map", "search", search_url)

func request(url: String, body := "") -> String:
	var http := HTTPRequest.new()
	http.timeout = 60
	add_child(http)
	var method := HTTPClient.METHOD_GET if body == "" else HTTPClient.METHOD_POST
	var h := headers.duplicate()
	if body != "": h.append("Content-Type: application/x-www-form-urlencoded")
	if http.request(url, h, method, body) != OK:
		http.queue_free()
		error = "So‘rov yuborilmadi"
		return ""
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		error = "Internet yoki server xatosi (%d/%d)" % [r[0], r[1]]
		return ""
	return r[3].get_string_from_utf8()

func search(text: String) -> Array:
	error = ""
	var data: Variant = JSON.parse_string(await request(search_url.replace("limit=1", "limit=5") + text.uri_encode()))
	var out := []
	if data is Array:
		for d in data: out.append([str(d.display_name), float(d.lat), float(d.lon)])
	if out.is_empty() and error == "": error = "Joy topilmadi"
	return out

# WGS84 -> shu joy markaziga nisbatan metr (x: sharq, z: janub)
func convert_osm(data: Dictionary, lat: float, lon: float) -> Dictionary:
	var kx := 111320.0 * cos(deg_to_rad(lat))
	var roads := []
	var builds := []
	var widths := {"motorway": 18, "trunk": 16, "primary": 16, "secondary": 13, "tertiary": 11}
	for e in data.get("elements", []):
		if not e.has("geometry"): continue
		var tags: Dictionary = e.get("tags", {})
		var pts := []
		for p in e.geometry:
			pts.append(snappedf((p.lon - lon) * kx, 0.1))
			pts.append(snappedf(-(p.lat - lat) * 111320.0, 0.1))
		if tags.has("highway"):
			roads.append([widths.get(tags.highway, 7), str(tags.get("name", "")), pts])
		elif pts.size() >= 8:
			# balandlik: tegdan; bo'lmasa taxminiy
			var h := str(tags.get("height", "0")).to_float()
			if h <= 0: h = str(tags.get("building:levels", "0")).to_float() * 3.2
			if h <= 0: h = 6.0 + int(e.id) % 5 * 2
			pts.resize(pts.size() - 2)
			builds.append([clampf(h, 3, 250), pts])
	return {"r": roads, "b": builds}

func fetch(lat: float, lon: float, what := "all") -> Dictionary:
	error = ""
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := "%s/%.3f_%.3f_%s.json" % [DIR, lat, lon, what]
	var cached := FileAccess.file_exists(path)
	if cached and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < 30 * DAY:
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	var dy := RADIUS / 111320.0
	var dx := dy / cos(deg_to_rad(lat))
	var box := "%f,%f,%f,%f" % [lat - dy, lon - dx, lat + dy, lon + dx]
	var parts := ""
	if what != "buildings": parts += 'way["highway"~"^(motorway|trunk|primary|secondary|tertiary|residential|unclassified)$"](%s);' % box
	if what != "roads": parts += 'way["building"](%s);' % box
	var q := "[out:json][timeout:50];(" + parts + ");out geom;"
	for url in endpoints:
		var text := await request(url, "data=" + q.uri_encode())
		var data: Variant = JSON.parse_string(text) if text != "" else null
		if data is Dictionary:
			var out := convert_osm(data, lat, lon)
			if what != "buildings" and out.r.size() < 5:
				error = "Bu joyda yo‘l ma’lumoti yo‘q"
				return {}
			error = ""
			FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(out))
			trim()
			return out
	# oflayn: eskirgan nusxa bo'lsa ham
	if cached: return JSON.parse_string(FileAccess.get_file_as_string(path))
	return {}

func trim() -> void:
	var files := Array(DirAccess.get_files_at(DIR))
	files.sort_custom(func(a, b): return FileAccess.get_modified_time(DIR + "/" + a) < FileAccess.get_modified_time(DIR + "/" + b))
	while files.size() > MAX_FILES: DirAccess.remove_absolute(DIR + "/" + files.pop_front())

func activate(data: Dictionary, place: String) -> void:
	data["place"] = place
	FileAccess.open(ACTIVE, FileAccess.WRITE).store_string(JSON.stringify(data))

static func map_text() -> String:
	return FileAccess.get_file_as_string(ACTIVE if FileAccess.file_exists(ACTIVE) else "res://map.json")
