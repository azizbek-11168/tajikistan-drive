extends RefCounted
# bank faylidagi daraxt: shoxlanib o'sadi, haqiqiy bargli
static var cache: Array = []

static func leaf_tex() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.22, 0.34, 0.1, 0))
	for i in 38:
		var c := Vector2(40 + randf() * 176, 40 + randf() * 176)
		var a := randf() * TAU
		var col := Color.from_hsv(0.21 + randf() * 0.09, 0.6 + randf() * 0.2, 0.33 + randf() * 0.3)
		for u in range(-56, 61):
			var x := u / 2.0
			var half := 9.5 * sin(PI * (x + 28.0) / 58.0)
			for v in range(int(-half * 2), int(half * 2) + 1):
				var p := c + Vector2(x, v / 2.0).rotated(a)
				if p.x >= 0 and p.y >= 0 and p.x < 256 and p.y < 256:
					img.set_pixelv(Vector2i(p), col.lightened(0.3) if absi(v) < 2 and x < 26 else col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func bark_mat() -> StandardMaterial3D:
	var img := Image.create(64, 128, false, Image.FORMAT_RGB8)
	img.fill(Color("5a4736"))
	for i in 260:
		img.fill_rect(Rect2i(randi() % 64, randi() % 128, 1 + randi() % 2, 4 + randi() % 14), Color("2a1f14") if randf() < 0.6 else Color("8c7a62"))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 1.0
	return m

static func leaf_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap;
void vertex() {
	VERTEX.x += sin(TIME * 1.7 + MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].z + VERTEX.y) * 0.05;
}
void fragment() {
	vec4 t = texture(leaves, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	EMISSION = t.rgb * 0.12;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("leaves", leaf_tex())
	return m

static func branch(bark: SurfaceTool, spots: Array, a: Vector3, dir: Vector3, length: float, r: float, depth: int) -> void:
	var b := a + dir * length
	var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := dir.cross(side)
	var n := 8 if depth > 1 else 4
	for i in n:
		var quad := []
		for k in [[i, a, r], [i + 1, a, r], [i + 1, b, r * 0.65], [i, b, r * 0.65]]:
			var out := side * cos(k[0] * TAU / n) + other * sin(k[0] * TAU / n)
			quad.append([k[1] + out * k[2], out, Vector2(k[0] * 2.0 / n, 0.0 if k[1] == a else 1.0)])
		for q in [0, 2, 1, 0, 3, 2]:
			bark.set_normal(quad[q][1])
			bark.set_uv(quad[q][2])
			bark.add_vertex(quad[q][0])
	if depth < 2:
		for i in (9 if depth else 20):
			spots.append(b + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 1.6)
	if depth:
		for i in 3:
			var turn := i * 2.1 + randf()
			var d := (dir + Vector3(cos(turn) * 0.75, randf() * 0.35, sin(turn) * 0.75)).normalized()
			branch(bark, spots, b, d, length * (0.68 + randf() * 0.15), r * 0.62, depth - 1)

static func meshes() -> Array:
	if not cache.is_empty(): return cache
	var bm := bark_mat()
	var lm := leaf_mat()
	for v in 3:
		var bark := SurfaceTool.new()
		bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		var spots := []
		branch(bark, spots, Vector3.ZERO, Vector3.UP, 2.4 + randf() * 0.5, 0.26, 3)
		var mesh := bark.commit()
		mesh.surface_set_material(0, bm)
		var mid := Vector3.ZERO
		for p in spots: mid += p / spots.size()
		var leaves := SurfaceTool.new()
		leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in spots:
			var basis := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
			var s := 0.65 + randf() * 0.45
			var normal: Vector3 = (p - mid).normalized().lerp(Vector3.UP, 0.4).normalized()
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				leaves.set_normal(normal)
				leaves.set_uv(c * 0.5 + Vector2(0.5, 0.5))
				leaves.add_vertex(p + basis * Vector3(c.x, c.y, 0) * s * 0.5)
		leaves.commit(mesh)
		mesh.surface_set_material(1, lm)
		cache.append(mesh)
	return cache
