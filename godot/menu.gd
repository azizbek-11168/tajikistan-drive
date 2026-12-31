extends Control
# bosh menyu va uning oynalari; 3D sahna garage.gd da
const P = preload("res://profile.gd")
const C = preload("res://chars.gd")
const Api = preload("res://api.gd")
const BLUE := Color("1667ff")
const GOLD := Color("ffc21a")
const GLASS := Color(0.04, 0.07, 0.15, 0.86)

var s: Node  # garage.gd
var page := "home"
var busy := false
var note := ""
var pick := ""
var W := 1280.0
var H := 576.0

func box(color: Color, radius := 14, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(8)
	if border.a > 0:
		b.set_border_width_all(2)
		b.border_color = border
	return b

func panel(parent: Node, r: Rect2, color := GLASS, border := Color(0.25, 0.55, 1, 0.35)) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", box(color, 16, border))
	parent.add_child(p)
	return p

func text(parent: Node, t: String, at: Vector2, size := 18, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func button(parent: Node, t: String, r: Rect2, color: Color, f: Callable, size := 18) -> Button:
	var b := Button.new()
	b.text = t
	b.position = r.position
	b.custom_minimum_size = r.size
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	var dark := color.get_luminance() > 0.55
	b.add_theme_stylebox_override("normal", box(color))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", box(color.lightened(0.25)))
	b.add_theme_stylebox_override("disabled", box(Color(color, 0.35)))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("151005") if dark else Color.WHITE)
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(f)
	parent.add_child(b)
	return b

func bar(parent: Node, r: Rect2, value: float, color := BLUE) -> void:
	panel(parent, r, Color(0, 0, 0, 0.55), Color.TRANSPARENT)
	if value > 0: panel(parent, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * minf(value, 1)), r.size.y)), color, Color.TRANSPARENT)

func money() -> int:
	return s.cfg.get_value("s", "money", 0)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size_now := get_viewport_rect().size
	W = size_now.x
	H = size_now.y
	size = size_now
	P.roll()
	show_page("home")

func show_page(name: String) -> void:
	if name != page:
		note = ""
		if name in ["friends", "top"]: soc = {}
	page = name
	for c in get_children():
		remove_child(c)
		c.queue_free()
	s.page_changed(page)
	if page in ["tasks", "ach", "daily", "inventory", "settings", "friends", "top"]: panel(self, Rect2(0, 0, W, H), Color(0.02, 0.04, 0.1, 0.72), Color.TRANSPARENT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar()
	call("page_" + page)
	if note != "": text(self, note, Vector2(W / 2 - 200, H - 34), 18, GOLD)
	modulate.a = 0.4
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)

const TITLES := {"chars": "Qahramonlar", "cars": "Garaj", "tasks": "Topshiriqlar", "inventory": "Inventar", "ach": "Yutuqlar va unvon", "daily": "Kunlik mukofot", "settings": "Sozlamalar", "friends": "Do‘stlar", "top": "Reyting"}

func top_bar() -> void:
	var lv := P.level()
	if page == "home":
		var p := panel(self, Rect2(20, 14, 330, 76))
		panel(p, Rect2(8, 8, 60, 60), BLUE)
		text(p, str(lv[0]), Vector2(26, 18), 28)
		text(p, s.cfg.get_value("s", "name", "Haydovchi"), Vector2(80, 8), 22)
		bar(p, Rect2(80, 44, 150, 12), float(lv[1]) / lv[2])
		text(p, "%d / %d XP" % [lv[1], lv[2]], Vector2(238, 38), 14, Color("9fb4d8"))
	else:
		button(self, "‹", Rect2(20, 14, 64, 52), GLASS, show_page.bind("home"), 30)
		text(self, TITLES[page], Vector2(104, 22), 28)
	var m := panel(self, Rect2(W - 250, 14, 230, 52))
	panel(m, Rect2(10, 11, 30, 30), GOLD, Color("fff0b0"))
	text(m, "%d сомонӣ" % money(), Vector2(52, 12), 20)

func page_home() -> void:
	var y := 98.0
	var n := P.ready_count()
	for it in [["cars", "Garaj"], ["chars", "Qahramonlar"], ["tasks", "Topshiriqlar" + (" (%d)" % n if n else "")], ["inventory", "Inventar"], ["ach", "Yutuqlar"], ["friends", "Do‘stlar"], ["top", "Reyting"], ["settings", "Sozlamalar"]]:
		button(self, it[1], Rect2(20, y, 220, 50), GLASS, show_page.bind(it[0]), 19)
		y += 58
	var d := panel(self, Rect2(W - 330, 90, 310, 108), Color(0.2, 0.07, 0.36, 0.9), Color("a855f7"))
	text(d, "Kunlik mukofot", Vector2(18, 12), 24)
	var free: bool = P.data().get_value("p", "daily", -1) != P.period("daily")
	text(d, "Har kuni kirib turing" if free else "Bugun olindi. Ertaga qayting", Vector2(18, 46), 15, Color("d8b4fe"))
	button(d, "Ochish", Rect2(188, 66, 108, 34), GOLD, show_page.bind("daily"), 16)
	var r := panel(self, Rect2(W - 330, 210, 310, 68))
	text(r, "Unvon", Vector2(18, 8), 14, Color("9fb4d8"))
	text(r, P.rank(), Vector2(18, 28), 22, GOLD)
	button(self, "O‘YNASH  »", Rect2(W - 330, H - 112, 310, 88), GOLD, s.press_play, 34)
	text(self, C.find(s.cfg.get_value("s", "char", "Male_Adult_01"))[1], Vector2(W / 2 - 40, H - 60), 22)

func owned_chars() -> Array:
	var free := C.LIST.filter(func(c): return c[3] == 0).map(func(c): return c[0])
	return free + s.cfg.get_value("s", "skins", [])

func page_chars() -> void:
	var current: String = s.cfg.get_value("s", "char", "Male_Adult_01")
	if pick == "": pick = current
	var back := panel(self, Rect2(W - 500, 80, 480, H - 100))
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 10)
	sc.size = Vector2(460, H - 270)
	back.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	sc.add_child(grid)
	for c in C.LIST:
		var mine: bool = c[0] in owned_chars()
		var state: String = "Tanlangan" if c[0] == current else ("Sizniki" if mine else "%d сомонӣ" % c[3])
		var b := button(grid, "%s\n%s\n%s" % [c[1], c[2], state], Rect2(0, 0, 146, 92), Color("13244a"), func():
			pick = c[0]
			show_page("chars"), 16)
		b.add_theme_stylebox_override("normal", box(Color("13244a"), 12, C.COLORS[c[2]] if c[0] == pick else Color(C.COLORS[c[2]], 0.3)))
	var sel := C.find(pick)
	text(back, sel[1], Vector2(20, H - 250), 26)
	text(back, sel[2], Vector2(20, H - 214), 18, C.COLORS[sel[2]])
	var mine: bool = pick in owned_chars()
	var label: String = "Tanlangan" if pick == current else ("Tanlash" if mine else "Sotib olish: %d" % sel[3])
	var act := button(back, label, Rect2(20, H - 176, 440, 62), BLUE if mine else GOLD, choose.bind(pick), 22)
	act.disabled = busy or pick == current
	if pick == current and current != "Male_Adult_01":
		button(back, "Yechish", Rect2(340, H - 244, 120, 48), Color("334155"), choose.bind("Male_Adult_01"), 16)
	s.show_hero(pick)

func choose(id: String) -> void:
	if not id in owned_chars():
		busy = true
		var r: Dictionary = await Api.ask(get_tree(), Api.url(s.cfg), {"token": s.cfg.get_value("s", "token", ""), "buy": id})
		busy = false
		if r.has("money"): Api.store(s.cfg, r)
		if not r.get("ok", false):
			note = r.get("error", "Server javob bermadi")
			show_page(page)
			return
	s.cfg.set_value("s", "char", id)
	s.cfg.save("user://save.cfg")
	note = ""
	show_page(page)

func list(top := 140.0) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.position = Vector2(W / 2 - 420, top)
	sc.size = Vector2(840, H - top - 40)
	add_child(sc)
	var v := VBoxContainer.new()
	sc.add_child(v)
	return v

func row(parent: Node, h := 76.0) -> Panel:
	var p := panel(parent, Rect2(0, 0, 830, h))
	p.custom_minimum_size = Vector2(830, h)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

func task_rows(group: String, v: VBoxContainer) -> void:
	for t in P.TASKS:
		if t[1] != group: continue
		var p := row(v)
		var got := P.progress(t)
		text(p, t[2], Vector2(18, 8), 20)
		bar(p, Rect2(18, 48, 300, 12), got / t[4], Color("22d3ee"))
		text(p, "%d / %d" % [int(got), t[4]], Vector2(330, 42), 15)
		text(p, "%d XP   %d сомонӣ" % [t[5], t[6]], Vector2(440, 26), 18, GOLD)
		var done := P.claimed(t)
		var b := button(p, "Olingan" if done else "Olish", Rect2(690, 14, 124, 48), BLUE, claim.bind(t))
		b.disabled = busy or done or got < t[4]

var tab := "daily"
func page_tasks() -> void:
	var x := W / 2 - 420
	for it in [["daily", "Kunlik"], ["weekly", "Haftalik"]]:
		button(self, it[1], Rect2(x, 80, 180, 46), BLUE if tab == it[0] else GLASS, func():
			tab = it[0]
			show_page("tasks"))
		x += 190
	task_rows(tab, list())

func page_ach() -> void:
	var lv := P.level()
	text(self, "%s · %d-daraja · jami %d XP" % [P.rank(), lv[0], P.xp()], Vector2(W / 2 - 420, 86), 22, GOLD)
	task_rows("ach", list(128))

# pulni server tasdiqlaydi; tokensiz (oflayn) holatda mahalliy saqlanadi
func pay(amount: int) -> bool:
	var token: String = s.cfg.get_value("s", "token", "")
	if token == "":
		s.cfg.set_value("s", "money", money() + amount)
		s.cfg.save("user://save.cfg")
		return true
	busy = true
	var r: Dictionary = await Api.ask(get_tree(), Api.url(s.cfg), {"token": token, "delta": amount})
	busy = false
	if not r.get("ok", false):
		note = "Server javob bermadi. Keyinroq urining"
		return false
	Api.store(s.cfg, r)
	return true

func claim(t: Array) -> void:
	if busy or P.claimed(t) or P.progress(t) < t[4]: return
	if await pay(t[6]):
		P.data().set_value("claim", t[0], true)
		P.data().set_value("p", "xp", P.xp() + t[5])
		P.write()
		note = ""
	show_page(page)

const DAILY := [100, 150, 200, 250, 300, 400, 600]
func page_daily() -> void:
	var today := P.period("daily")
	var last: int = P.data().get_value("p", "daily", -1)
	var streak: int = P.data().get_value("p", "streak", 0) if last >= today - 1 else 0
	var day := (streak if last != today else streak - 1) % 7
	for i in 7:
		var p := panel(self, Rect2(W / 2 - 444 + i * 128, 190, 118, 130), BLUE if i == day else GLASS)
		text(p, "%d-kun" % (i + 1), Vector2(30, 16), 18)
		text(p, str(DAILY[i]), Vector2(36, 58), 26, GOLD)
	var b := button(self, "Bugun olindi" if last == today else "Olish", Rect2(W / 2 - 150, 370, 300, 70), GOLD, func():
		if busy: return
		if await pay(DAILY[day]):
			P.data().set_value("p", "daily", today)
			P.data().set_value("p", "streak", streak + 1)
			P.write()
		show_page("daily"), 24)
	b.disabled = busy or last == today

func page_inventory() -> void:
	var v := list(90)
	var current: String = s.cfg.get_value("s", "char", "Male_Adult_01")
	v.add_child(label_of("Qahramonlar"))
	for id in owned_chars():
		var c := C.find(id)
		var p := row(v, 58)
		text(p, "%s · %s" % [c[1], c[2]], Vector2(18, 14), 20, C.COLORS[c[2]])
		button(p, "Tanlangan" if id == current else "Tanlash", Rect2(670, 7, 144, 44), BLUE, choose.bind(id)).disabled = id == current
	v.add_child(label_of("Mashinalar"))
	var car: String = s.cfg.get_value("s", "car", "W124")
	for n in s.owned():
		var p := row(v, 58)
		text(p, n.to_upper(), Vector2(18, 14), 20)
		button(p, "Tanlangan" if n == car else "Tanlash", Rect2(670, 7, 144, 44), BLUE, func():
			s.cfg.set_value("s", "car", n)
			s.cfg.save("user://save.cfg")
			show_page("inventory")).disabled = n == car
	v.add_child(label_of("Qurollar"))
	var guns: Array = s.cfg.get_value("s", "guns", [])
	v.add_child(label_of(", ".join(guns) if guns else "Hozircha yo‘q. O‘yin ichidagi qurol do‘konidan oling"))

func label_of(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	return l

func page_settings() -> void:
	var v := list(84)
	var q: int = s.cfg.get_value("s", "q", 1)
	choice(v, "Grafika sifati", ["Past", "O‘rta", "Yuqori", "Ultra"], q, func(i):
		s.cfg.set_value("s", "q", i)
		s.cfg.save("user://save.cfg"))
	for it in [["Kadrlar chegarasi (FPS)", "fps", [30, 60, 90, 120], ["30", "60", "90", "120"], 60],
			["Tovush balandligi", "volume", [0.0, 0.33, 0.66, 1.0], ["O‘chiq", "Past", "O‘rta", "Baland"], 1.0],
			["Rul sezgirligi", "sens", [0.7, 1.0, 1.3], ["Past", "O‘rta", "Yuqori"], 1.0],
			["Kamera masofasi", "cam", [0.75, 1.0, 1.4], ["Yaqin", "O‘rta", "Uzoq"], 1.0]]:
		choice(v, it[0], it[3], maxi(0, it[2].find(P.setting(it[1], it[4]))), func(i): P.set_setting(it[1], it[2][i]))
	v.add_child(label_of("FPS ekran chastotasidan oshmaydi."))

func choice(v: Node, name: String, options: Array, on: int, f: Callable) -> void:
	var p := row(v, 66)
	text(p, name, Vector2(18, 18), 20)
	var x := 820.0 - options.size() * 112
	for i in options.size():
		button(p, options[i], Rect2(x + i * 112, 10, 106, 46), BLUE if i == on else Color("1b2a4a"), func():
			f.call(i)
			show_page("settings"), 17)

func page_cars() -> void:
	s.car_controls(self)

var soc := {}

# serverdan do'stlar va reytingni oladi
func load_social(msg := {"social": "list"}) -> void:
	if busy: return
	busy = true
	var m: Dictionary = msg.duplicate()
	m.token = s.cfg.get_value("s", "token", "")
	var r: Dictionary = await Api.ask(get_tree(), Api.url(s.cfg), m)
	busy = false
	if r.get("type", "") == "social":
		soc = r
		note = r.get("error", "")
	else:
		soc = {"failed": true}
		note = "Server javob bermadi"
	if page in ["friends", "top"]: show_page(page)

func refresh_button() -> void:
	button(self, "Yangilash", Rect2(W / 2 + 280, 80, 140, 46), GLASS, func():
		soc = {}
		show_page(page))

func page_friends() -> void:
	refresh_button()
	var edit := LineEdit.new()
	edit.placeholder_text = "O‘yinchi logini"
	edit.position = Vector2(W / 2 - 420, 80)
	edit.size = Vector2(440, 46)
	add_child(edit)
	button(self, "Qo‘shish", Rect2(W / 2 + 32, 80, 160, 46), BLUE, func():
		if edit.text.strip_edges() != "": load_social({"social": "add", "who": edit.text.strip_edges()}))
	if soc.is_empty():
		list().add_child(label_of("Yuklanmoqda…"))
		load_social.call_deferred()
		return
	var v := list()
	for g in [["incoming", "So‘rovlar"], ["friends", "Do‘stlar"], ["sent", "Yuborilgan so‘rovlar"]]:
		var people: Array = soc.get(g[0], [])
		if people.is_empty(): continue
		v.add_child(label_of(g[1]))
		for q in people:
			var p := row(v, 58)
			text(p, q.name, Vector2(18, 14), 20)
			text(p, "Onlayn" if q.online else "Oflayn", Vector2(300, 16), 17, Color("4ade80") if q.online else Color("8393b0"))
			if g[0] == "incoming": button(p, "Qabul qilish", Rect2(520, 7, 144, 44), BLUE, load_social.bind({"social": "add", "who": q.name}), 16)
			button(p, "Rad etish" if g[0] == "incoming" else "O‘chirish", Rect2(670, 7, 144, 44), Color("334155"), load_social.bind({"social": "remove", "who": q.name}), 16)
	if v.get_child_count() == 0 and not soc.has("failed"): v.add_child(label_of("Hozircha do‘st yo‘q. Loginini yozib qo‘shing"))

func page_top() -> void:
	refresh_button()
	text(self, "Eng boy 20 o‘yinchi", Vector2(W / 2 - 420, 90), 20, GOLD)
	var v := list()
	if soc.is_empty():
		v.add_child(label_of("Yuklanmoqda…"))
		load_social.call_deferred()
		return
	var i := 1
	for q in soc.get("top", []):
		var p := row(v, 52)
		text(p, "%d.  %s" % [i, q.name], Vector2(18, 11), 20)
		text(p, "%d сомонӣ" % int(q.money), Vector2(620, 11), 20, GOLD)
		i += 1
