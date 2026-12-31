extends RefCounted
# tanlanadigan qahramonlar: [id, nom, noyoblik, narx]
const LIST := [
	["Male_Adult_01", "Rustam", "Oddiy", 0],
	["Female_Adult_01", "Madina", "Oddiy", 0],
	["Male_Adult_05", "Farrux", "Noyob", 800],
	["Female_Adult_04", "Nigora", "Noyob", 800],
	["Business_Male_01", "Ishbilarmon", "Epik", 1800],
	["Business_Female_01", "Direktor", "Epik", 1800],
	["blocky_01_hero", "Qahramon", "Noyob", 1000],
	["blocky_03_knight", "Ritsar", "Epik", 2000],
	["blocky_05_wizard", "Sehrgar", "Epik", 2000],
	["blocky_06_pirate", "Qaroqchi", "Epik", 2200],
	["blocky_07_astronaut", "Fazogir", "Afsonaviy", 3500],
	["blocky_08_robot", "Robot", "Afsonaviy", 4000],
	["blocky_09_zombie", "Zombi", "Noyob", 1200],
	["blocky_19_princess", "Malika", "Afsonaviy", 3500],
]
const COLORS := {"Oddiy": Color("94a3b8"), "Noyob": Color("38bdf8"), "Epik": Color("c084fc"), "Afsonaviy": Color("fbbf24")}

static func blocky(id: String) -> bool:
	return id.begins_with("blocky")

static func find(id: String) -> Array:
	for c in LIST:
		if c[0] == id: return c
	return LIST[0]

# game — human() funksiyasi bor main.gd tuguni (realistik modellar uchun)
static func make(game: Node, id: String) -> Dictionary:
	var h: Dictionary
	if blocky(id):
		var root := Node3D.new()
		game.add_child(root)
		var m: Node3D = load("res://hero/%s.glb" % id).instantiate()
		m.scale = Vector3.ONE * 0.9
		m.position.y = 0.15
		root.add_child(m)
		h = {"node": root, "ph": 0.0}
	else:
		h = game.human(id)
	h.id = id
	h.clip = ""
	return h

static func play(h: Dictionary, clip: String) -> void:
	if h.clip == clip: return
	h.clip = clip
	var node: Node3D = h.node
	if blocky(h.id):
		var p: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
		p.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		p.play(clip, 0.2)
	else:
		preload("res://npc.gd").animate(h, "kin_" + clip)
