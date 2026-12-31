extends Control
# bosh menyu va oynalar (maket: foydalanuvchi bergan rasmlar); 3D sahna garage.gd da
const P = preload("res://profile.gd")
const C = preload("res://chars.gd")
const Api = preload("res://api.gd")
const BLUE := Color("1667ff")
const CYAN := Color("3fb6ff")
const GOLD := Color("ffc21a")
const GLASS := Color(0.035, 0.06, 0.14, 0.88)
const MUTED := Color("93a7d1")
const TITLES := {"chars": "Qahramonlar", "cars": "Garaj", "tasks": "Topshiriqlar", "inventory": "Inventar", "ach": "Yutuqlar", "daily": "Kunlik mukofot", "settings": "Sozlamalar", "friends": "Do‘stlar", "top": "Reyting"}

var s: Node  # garage.gd
var page := "home"
var busy := false
var note := ""
var pick := ""
var rarity := ""
var tab := "daily"
var soc := {}
var W := 1280.0
var H := 576.0
var bold := FontVariation.new()

func box(color: Color, radius := 12, border := Color.TRANSPARENT, skew := 0.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(6)
	b.skew = Vector2(skew, 0)
	b.anti_aliasing = true
	if border.a > 0:
		b.set_border_width_all(2)
		b.border_color = border
	return b

func panel(parent: Node, r: Rect2, color := GLASS, border := Color(0.3, 0.55, 1, 0.3), radius := 14, skew := 0.0) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", box(color, radius, border, skew))
	parent.add_child(p)
	return p

func text(parent: Node, t: String, at: Vector2, size_px := 18, color := Color.WHITE, heavy := true) -> Label:
	var l := Label.new()
	l.text = t
	l.position = at
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if heavy: l.add_theme_font_override("font", bold)
	parent.add_child(l)
	return l

func pic(parent: Node, name: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://ui/%s.png" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func button(parent: Node, t: String, r: Rect2, color: Color, f: Callable, size_px := 18, skew := 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.position = r.position
	b.custom_minimum_size = r.size
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var dark := color.get_luminance() > 0.55
	var edge := color.lightened(0.45) if color.a > 0.9 else Color(0.4, 0.65, 1, 0.35)
	for d in [["normal", color], ["hover", color.lightened(0.06)], ["pressed", color.lightened(0.22)], ["disabled", Color(color, 0.4)]]:
		var st := box(d[1], 10, edge if d[0] != "disabled" else Color.TRANSPARENT, skew)
		if d[0] == "normal" and color.a > 0.9:
			st.shadow_color = Color(color, 0.45)
			st.shadow_size = 7
		b.add_theme_stylebox_override(d[0], st)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("1a1204") if dark else Color.WHITE)
	b.add_theme_font_size_override("font_size", size_px)
	b.add_theme_font_override("font", bold)
	b.pressed.connect(func():
		b.pivot_offset = b.size / 2
		b.scale = Vector2.ONE * 0.95
		create_tween().tween_property(b, "scale", Vector2.ONE, 0.15)
		f.call())
	parent.add_child(b)
	return b

# ikonkali tugma: below = true bo'lsa yozuv ikonka ostida
func tile(parent: Node, icon: String, label: String, r: Rect2, on: bool, f: Callable, below := false) -> Button:
	var b := button(parent, "", r, BLUE if on else GLASS, f)
	if below:
		pic(b, "i_" + icon, Rect2((r.size.x - 34) / 2, 8, 34, 34))
		var l := text(b, label, Vector2(0, r.size.y - 27), 14)
		l.size.x = r.size.x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		pic(b, "i_" + icon, Rect2(14, (r.size.y - 32) / 2, 32, 32))
		text(b, label, Vector2(58, (r.size.y - 26) / 2), 18)
	return b

func badge(parent: Node, at: Vector2, n: int) -> void:
	if n <= 0: return
	var p := panel(parent, Rect2(at, Vector2(24, 24)), Color("ef233c"), Color.WHITE, 12)
	var l := text(p, str(n), Vector2(0, 0), 14)
	l.size.x = 24
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func bar(parent: Node, r: Rect2, value: float, color := CYAN) -> void:
	panel(parent, r, Color(0, 0, 0, 0.6), Color.TRANSPARENT, 6)
	if value > 0: panel(parent, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * minf(value, 1)), r.size.y)), color, Color.TRANSPARENT, 6)

func money() -> int:
	return s.cfg.get_value("s", "money", 0)

func current_char() -> String:
	return s.cfg.get_value("s", "char", "Male_Adult_01")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bold.base_font = preload("res://fonts/Exo2.ttf")
	bold.variation_opentype = {"wght": 750}
	size = get_viewport_rect().size
	W = size.x
	H = size.y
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
	if page in ["tasks", "ach", "daily", "inventory", "settings", "friends", "top"]:
		panel(self, Rect2(0, 0, W, H), Color(0.02, 0.04, 0.12, 0.8), Color.TRANSPARENT, 0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar()
	call("page_" + page)
	if note != "": text(self, note, Vector2(W / 2 - 220, H - 30), 17, GOLD)
	modulate.a = 0.3
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func coin_pill(x: float) -> void:
	var m := panel(self, Rect2(x, 14, 210, 50), GLASS, Color(1, 0.76, 0.1, 0.5), 12)
	pic(m, "coin", Rect2(10, 7, 36, 36))
	text(m, "%d сомонӣ" % money(), Vector2(56, 11), 20)

func top_bar() -> void:
	if page == "home":
		var lv := P.level()
		var p := panel(self, Rect2(94, 20, 270, 64), GLASS, Color.TRANSPARENT, 10, -0.15)
		var av := panel(self, Rect2(18, 12, 84, 84), Color("101c3d"), CYAN, 14)
		av.clip_contents = true
		pic(av, "th_" + current_char(), Rect2(-22, -4, 128, 170))
		pic(p, "i_rank", Rect2(16, 8, 24, 24))
		text(p, s.cfg.get_value("s", "name", "Haydovchi"), Vector2(46, 6), 20)
		text(p, "Lv. %d" % lv[0], Vector2(18, 36), 15)
		bar(p, Rect2(72, 43, 108, 10), float(lv[1]) / lv[2])
		text(p, "%d / %d" % [lv[1], lv[2]], Vector2(188, 37), 13, MUTED)
		coin_pill(W - 410)
		tile(self, "chars", "", Rect2(W - 186, 14, 56, 50), false, show_page.bind("friends"))
		tile(self, "settings", "", Rect2(W - 118, 14, 56, 50), false, show_page.bind("settings"))
	else:
		panel(self, Rect2(-20, 8, 430, 62), GLASS, Color.TRANSPARENT, 10, -0.25)
		button(self, "‹", Rect2(16, 13, 62, 50), Color("14244a"), show_page.bind("home"), 34)
		text(self, TITLES[page], Vector2(98, 20), 27)
		coin_pill(W - 298)
		tile(self, "home", "", Rect2(W - 74, 14, 58, 50), false, show_page.bind("home"))

func side_tabs(items: Array, active: String, f: Callable) -> void:
	panel(self, Rect2(16, 80, 206, items.size() * 62 + 14))
	var y := 88.0
	for it in items:
		tile(self, it[1], it[2], Rect2(23, y, 192, 54), it[0] == active, f.bind(it[0]))
		y += 62

func page_home() -> void:
	var n := P.ready_count()
	var y := 108.0
	for it in [["home", "home", "Bosh sahifa"], ["tasks", "tasks", "Topshiriqlar"], ["inventory", "inventory", "Inventar"], ["cars", "shop", "Garaj"], ["chars", "chars", "Qahramonlar"], ["friends", "friends", "Do‘stlar"], ["top", "top", "Reyting"]]:
		tile(self, it[1], it[2], Rect2(18, y, 214, 52), it[0] == "home", show_page.bind(it[0]))
		if it[0] == "tasks": badge(self, Vector2(218, y - 8), n)
		y += 60
	# qahramon va mashina bannerlari
	var hero_card := panel(self, Rect2(W - 344, 84, 326, 170), Color("10193a"), CYAN)
	hero_card.clip_contents = true
	pic(hero_card, "th_blocky_07_astronaut", Rect2(176, -6, 160, 214))
	text(hero_card, "YANGI", Vector2(18, 16), 34, GOLD)
	text(hero_card, "QAHRAMONLAR", Vector2(18, 58), 20)
	button(hero_card, "KO‘RISH  →", Rect2(18, 114, 150, 40), GOLD, show_page.bind("chars"), 17, 0.18)
	var free: bool = P.data().get_value("p", "daily", -1) != P.period("daily")
	var d := panel(self, Rect2(W - 344, 266, 326, 124), Color(0.22, 0.07, 0.42, 0.95), Color("b061ff"))
	pic(d, "gift", Rect2(10, 10, 104, 104))
	text(d, "Kunlik mukofot", Vector2(126, 14), 21)
	text(d, "Har kuni kirib turing!" if free else "Ertaga qayting", Vector2(126, 46), 14, Color("e2ccff"), false)
	button(d, "Olish  →" if free else "Olindi", Rect2(190, 76, 118, 36), GOLD if free else GLASS, show_page.bind("daily"), 16, 0.18)
	if free: badge(self, Vector2(W - 30, 258), 1)
	var x := W / 2 - 170
	for it in [["ach", "rank", "Unvon"], ["ach", "ach", "Yutuqlar"], ["settings", "settings", "Sozlamalar"]]:
		tile(self, it[1], it[2], Rect2(x, H - 86, 106, 72), false, show_page.bind(it[0]), true)
		x += 114
	var play := button(self, "", Rect2(W - 344, H - 130, 322, 106), GOLD, s.press_play, 46, 0.22)
	var l := text(play, "PLAY  »", Vector2(0, 20), 50, Color("1a1204"))
	l.size.x = 322
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pulse := play.create_tween().set_loops()
	play.pivot_offset = Vector2(161, 53)
	pulse.tween_property(play, "scale", Vector2.ONE * 1.035, 0.8).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE)
	var rank := panel(self, Rect2(18, H - 56, 214, 42))
	text(rank, P.rank(), Vector2(14, 8), 17, GOLD)

func owned_chars() -> Array:
	var free := C.LIST.filter(func(c): return c[3] == 0).map(func(c): return c[0])
	return free + s.cfg.get_value("s", "skins", [])

# rasmli kartochka
func card(parent: Node, thumb: String, name_t: String, sub_t: String, color: Color, on: bool, f: Callable, sz := Vector2(132, 166)) -> Button:
	var b := button(parent, "", Rect2(Vector2.ZERO, sz), Color("0f1b3d"), f)
	var st := box(Color("16285a") if on else Color("0f1b3d"), 12, CYAN if on else Color(color, 0.55))
	if on:
		st.set_border_width_all(4)
		st.shadow_color = Color(CYAN, 0.6)
		st.shadow_size = 8
	b.add_theme_stylebox_override("normal", st)
	pic(b, thumb, Rect2(4, 4, sz.x - 8, sz.y - 48))
	panel(b, Rect2(4, sz.y - 44, sz.x - 8, 40), Color(0, 0, 0, 0.55), Color.TRANSPARENT, 8)
	for it in [[name_t, sz.y - 44, 15, Color.WHITE], [sub_t, sz.y - 24, 13, color]]:
		var l := text(b, it[0], Vector2(0, it[1]), it[2], it[3])
		l.size.x = sz.x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b

func scroll_grid(r: Rect2, columns: int) -> GridContainer:
	var sc := ScrollContainer.new()
	sc.position = r.position
	sc.size = r.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	sc.add_child(g)
	return g

func page_chars() -> void:
	var current := current_char()
	if pick == "": pick = current
	side_tabs([["chars", "chars", "Qahramonlar"], ["cars", "shop", "Mashinalar"], ["inventory", "inventory", "Inventar"]], "chars", show_page)
	var x := W - 596
	panel(self, Rect2(x, 76, 580, H - 90))
	var tx := x + 10
	for r in [["", "Hammasi"], ["Noyob", "Noyob"], ["Epik", "Epik"], ["Afsonaviy", "Afsonaviy"]]:
		button(self, r[1], Rect2(tx, 84, 134, 40), BLUE if rarity == r[0] else Color("14244a"), func():
			rarity = r[0]
			show_page("chars"), 16)
		tx += 142
	var grid := scroll_grid(Rect2(x + 14, 134, 562, H - 270), 4)
	for c in C.LIST:
		if rarity != "" and c[2] != rarity: continue
		var sub_t: String = "✓ Tanlangan" if c[0] == current else ("Sizniki" if c[0] in owned_chars() else "%d сомонӣ" % c[3])
		card(grid, "th_" + c[0], c[1], sub_t, C.COLORS[c[2]], c[0] == pick, func():
			pick = c[0]
			show_page("chars"))
	var sel := C.find(pick)
	text(self, sel[1], Vector2(x + 18, H - 116), 26)
	text(self, sel[2], Vector2(x + 18, H - 80), 17, C.COLORS[sel[2]])
	var mine: bool = pick in owned_chars()
	var label: String = "✓  Tanlangan" if pick == current else ("Tanlash" if mine else "Sotib olish · %d" % sel[3])
	button(self, label, Rect2(W - 300, H - 108, 268, 68), BLUE if mine else GOLD, choose.bind(pick), 21).disabled = busy or pick == current
	if pick == current and current != "Male_Adult_01":
		button(self, "Yechish", Rect2(W - 430, H - 100, 118, 52), Color("26365f"), choose.bind("Male_Adult_01"), 16)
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

func page_cars() -> void:
	s.car_controls(self)

func list(left := 240.0, top := 84.0) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.position = Vector2(left, top)
	sc.size = Vector2(W - left - 16, H - top - 34)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	return v

func row(parent: Node, h := 76.0) -> Panel:
	var w := W - 270
	var p := panel(parent, Rect2(0, 0, w, h), Color(0.07, 0.12, 0.27, 0.95))
	p.custom_minimum_size = Vector2(w, h)
	return p

const TASK_TABS := [["daily", "tasks", "Kunlik"], ["weekly", "events", "Haftalik"], ["ach", "ach", "Yutuqlar"]]
const ICONS := {"km": "shop", "passengers": "friends", "races": "top", "minutes": "events", "deliveries": "inventory", "coins": "rank", "robberies": "ach"}

func task_rows(group: String) -> void:
	var v := list()
	var w := W - 270
	for t in P.TASKS:
		if t[1] != group: continue
		var p := row(v, 84)
		var got := P.progress(t)
		panel(p, Rect2(12, 12, 60, 60), Color("14244a"))
		pic(p, "i_" + ICONS[t[3]], Rect2(24, 24, 36, 36))
		text(p, t[2], Vector2(88, 12), 20)
		bar(p, Rect2(88, 52, 260, 12), got / t[4])
		text(p, "%d / %d" % [int(got), t[4]], Vector2(360, 46), 15, MUTED)
		var xp := panel(p, Rect2(w - 398, 22, 100, 40), Color(0, 0, 0, 0.4), Color.TRANSPARENT, 8)
		text(xp, "XP %d" % t[5], Vector2(14, 7), 17, CYAN)
		var cn := panel(p, Rect2(w - 290, 22, 108, 40), Color(0, 0, 0, 0.4), Color.TRANSPARENT, 8)
		pic(cn, "coin", Rect2(8, 7, 26, 26))
		text(cn, str(t[6]), Vector2(42, 7), 17, GOLD)
		var done := P.claimed(t)
		button(p, "Olingan" if done else "Olish", Rect2(w - 166, 18, 148, 48), GOLD if got >= t[4] and not done else BLUE, claim.bind(t)).disabled = busy or done or got < t[4]

func pick_tab(t: String) -> void:
	if t == "ach": show_page("ach")
	else:
		tab = t
		show_page("tasks")

func page_tasks() -> void:
	side_tabs(TASK_TABS, tab, pick_tab)
	task_rows(tab)

func page_ach() -> void:
	side_tabs(TASK_TABS, "ach", pick_tab)
	var lv := P.level()
	var p := panel(self, Rect2(16, 290, 206, 130))
	pic(p, "i_rank", Rect2(73, 8, 60, 50))
	for it in [[P.rank(), 62, 17, GOLD], ["%d-daraja · %d XP" % [lv[0], P.xp()], 94, 14, MUTED]]:
		var l := text(p, it[0], Vector2(0, it[1]), it[2], it[3])
		l.size.x = 206
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	task_rows("ach")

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
		var p := panel(self, Rect2(W / 2 - 530 + i * 154, 150, 142, 210), Color("2a1260") if i == day else GLASS, GOLD if i == day else Color(0.3, 0.55, 1, 0.3))
		var l := text(p, "%d-kun" % (i + 1), Vector2(0, 14), 18)
		l.size.x = 142
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pic(p, "gift" if i == 6 or i == day else "coin", Rect2(31, 56, 80, 80))
		var n := text(p, str(DAILY[i]), Vector2(0, 158), 24, GOLD)
		n.size.x = 142
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button(self, "Bugun olindi" if last == today else "OLISH", Rect2(W / 2 - 160, 400, 320, 76), GOLD, func():
		if busy: return
		if await pay(DAILY[day]):
			P.data().set_value("p", "daily", today)
			P.data().set_value("p", "streak", streak + 1)
			P.write()
		show_page("daily"), 28, 0.2).disabled = busy or last == today

var inv := "chars"
func page_inventory() -> void:
	side_tabs([["chars", "chars", "Qahramonlar"], ["cars", "shop", "Mashinalar"], ["guns", "events", "Qurollar"]], inv, func(t):
		inv = t
		show_page("inventory"))
	var grid := scroll_grid(Rect2(240, 84, W - 256, H - 118), 6)
	if inv == "chars":
		for id in owned_chars():
			var c := C.find(id)
			card(grid, "th_" + id, c[1], "✓ Tanlangan" if id == current_char() else c[2], C.COLORS[c[2]], id == current_char(), choose.bind(id), Vector2(160, 200))
	elif inv == "cars":
		var car: String = s.cfg.get_value("s", "car", "W124")
		for n in s.owned():
			card(grid, "th_" + n, n.to_upper(), "✓ Tanlangan" if n == car else "Tanlash", CYAN, n == car, func():
				s.cfg.set_value("s", "car", n)
				s.cfg.save("user://save.cfg")
				show_page("inventory"), Vector2(160, 150))
	else:
		var guns: Array = s.cfg.get_value("s", "guns", [])
		if guns.is_empty(): text(self, "Hozircha qurol yo‘q. O‘yin ichidagi qurol do‘konidan oling", Vector2(250, 100), 20, MUTED)
		for gun in guns: card(grid, "fire", gun, "Sizniki", GOLD, false, func(): pass, Vector2(160, 160))

func page_settings() -> void:
	var v := list(16.0, 82.0)
	var q: int = s.cfg.get_value("s", "q", 1)
	choice(v, "Grafika sifati", ["Past", "O‘rta", "Yuqori", "Ultra"], q, func(i):
		s.cfg.set_value("s", "q", i)
		s.cfg.save("user://save.cfg"))
	for it in [["Kadrlar chegarasi (FPS)", "fps", [30, 60, 90, 120], ["30", "60", "90", "120"], 60],
			["Tovush balandligi", "volume", [0.0, 0.33, 0.66, 1.0], ["O‘chiq", "Past", "O‘rta", "Baland"], 1.0],
			["Rul sezgirligi", "sens", [0.7, 1.0, 1.3], ["Past", "O‘rta", "Yuqori"], 1.0],
			["Kamera masofasi", "cam", [0.75, 1.0, 1.4], ["Yaqin", "O‘rta", "Uzoq"], 1.0]]:
		choice(v, it[0], it[3], maxi(0, it[2].find(P.setting(it[1], it[4]))), func(i): P.set_setting(it[1], it[2][i]))
	var note_row := row(v, 60)
	text(note_row, "Minoralar: Codriver (CC BY 4.0, 3d-assets.codriver.io) · © OpenStreetMap", Vector2(18, 16), 15, MUTED, false)

func choice(v: Node, name_t: String, options: Array, on: int, f: Callable) -> void:
	var p := row(v, 66)
	p.custom_minimum_size.x = W - 40
	p.size.x = W - 40
	text(p, name_t, Vector2(20, 19), 20)
	var x := W - 50 - options.size() * 130
	for i in options.size():
		button(p, options[i], Rect2(x + i * 130, 11, 120, 44), BLUE if i == on else Color("18294f"), func():
			f.call(i)
			show_page("settings"), 17)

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
	button(self, "Yangilash", Rect2(W - 166, 82, 150, 46), Color("18294f"), func():
		soc = {}
		show_page(page))

func page_friends() -> void:
	side_tabs([["friends", "friends", "Do‘stlar"], ["top", "top", "Reyting"]], "friends", show_page)
	refresh_button()
	var edit := LineEdit.new()
	edit.placeholder_text = "O‘yinchi logini"
	edit.position = Vector2(240, 82)
	edit.size = Vector2(420, 46)
	edit.add_theme_stylebox_override("normal", box(Color("0b1430"), 10, CYAN))
	add_child(edit)
	button(self, "+  Qo‘shish", Rect2(672, 82, 170, 46), BLUE, func():
		if edit.text.strip_edges() != "": load_social({"social": "add", "who": edit.text.strip_edges()}))
	var v := list(240.0, 140.0)
	if soc.is_empty():
		v.add_child(heading("Yuklanmoqda…"))
		load_social.call_deferred()
		return
	var shown := 0
	for g in [["incoming", "So‘rovlar"], ["friends", "Do‘stlar"], ["sent", "Yuborilgan so‘rovlar"]]:
		var people: Array = soc.get(g[0], [])
		if people.is_empty(): continue
		v.add_child(heading(g[1]))
		for q in people:
			shown += 1
			var p := row(v, 66)
			var w := W - 270
			panel(p, Rect2(10, 8, 50, 50), Color("14244a"), CYAN, 10)
			pic(p, "i_chars", Rect2(19, 17, 32, 32))
			text(p, q.name, Vector2(76, 8), 20)
			text(p, "● Onlayn" if q.online else "Oflayn", Vector2(76, 36), 14, Color("4ade80") if q.online else MUTED)
			if g[0] == "incoming": button(p, "Qabul qilish", Rect2(w - 322, 11, 150, 44), BLUE, load_social.bind({"social": "add", "who": q.name}), 16)
			button(p, "Rad etish" if g[0] == "incoming" else "O‘chirish", Rect2(w - 162, 11, 148, 44), Color("26365f"), load_social.bind({"social": "remove", "who": q.name}), 16)
	if shown == 0 and not soc.has("failed"): v.add_child(heading("Hozircha do‘st yo‘q. Loginini yozib qo‘shing"))

func page_top() -> void:
	side_tabs([["friends", "friends", "Do‘stlar"], ["top", "top", "Reyting"]], "top", show_page)
	refresh_button()
	text(self, "Eng boy 20 o‘yinchi", Vector2(244, 90), 21, GOLD)
	var v := list(240.0, 140.0)
	if soc.is_empty():
		v.add_child(heading("Yuklanmoqda…"))
		load_social.call_deferred()
		return
	var i := 1
	for q in soc.get("top", []):
		var p := row(v, 52)
		text(p, str(i), Vector2(20, 11), 21, GOLD if i <= 3 else MUTED)
		text(p, q.name, Vector2(76, 11), 20)
		pic(p, "coin", Rect2(W - 460, 11, 30, 30))
		text(p, "%d сомонӣ" % int(q.money), Vector2(W - 420, 11), 20, GOLD)
		i += 1

func heading(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_font_override("font", bold)
	return l
