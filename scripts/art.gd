class_name Art
extends RefCounted

## Direção de arte do FutCrazy: "Várzea Broadcast".
##
## Um campeonato de bairro filmado como transmissão esportiva: low-poly estilizado,
## formas cheias, paleta de gramado profundo + creme de cartaz + amarelo de
## arbitragem, luz de fim de tarde com sombras suaves e arquibancada cheia.
##
## Tudo o que é geométrico é construído por código (personagens e estádio fazem
## parte do gameplay/física); as texturas e o céu vêm de fotos CC0 do Polyhaven,
## registradas em THIRD_PARTY_ASSETS.md.

# ------------------------------------------------------------------- paleta

const INK := Color("#0a0f0c")
const CREAM := Color("#f4e9cf")
const CREAM_DIM := Color("#b3a583")
const YELLOW := Color("#f5c542")
const BLUE := Color("#3a7bd5")
const RED := Color("#c93a2e")

const GRASS_DARK := Color("#27693c")
const GRASS_LIGHT := Color("#2f7f47")
const APRON := Color("#b9b3a3")
const APRON_DARK := Color("#8f8a7c")
const STAND_WALL := Color("#26343f")
const STAND_STEP := Color("#33434f")
const STEEL := Color("#5b6b78")
const SEAT_NEUTRAL := Color("#3d5261")

const SKIN_TONES := [
	Color("#f2c49b"), Color("#e0a878"), Color("#c98a5b"), Color("#9c6440"), Color("#6f4529"),
]
const HAIR_COLORS := [
	Color("#241d1a"), Color("#4a2f1c"), Color("#d8b25a"), Color("#8a3b1e"), Color("#2b2b33"),
]

# ------------------------------------------------------------------- fontes

const TEX_GRASS := "res://assets/textures/leafy_grass_diff_1k.jpg"
const TEX_CONCRETE := "res://assets/textures/concrete_floor_01_diff_1k.jpg"
const TEX_METAL := "res://assets/textures/corrugated_iron_diff_1k.jpg"
const SKY_HDR := "res://assets/sky/puresky_1k.hdr"

# ------------------------------------------------------------------- cache

static var _mats: Dictionary = {}
static var _pitch_mat: ShaderMaterial
static var _net_mat: StandardMaterial3D
static var _spectator_meshes: Dictionary = {}

const PITCH_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 grass_dark : source_color = vec3(0.172, 0.478, 0.270);
uniform vec3 grass_light : source_color = vec3(0.211, 0.564, 0.317);
uniform float stripe_w = 3.2;
uniform float tex_strength = 0.78;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tex = texture(grass_tex, wpos.xz * 0.30).rgb;
	float lum = dot(tex, vec3(0.3333));
	float f = fract(wpos.x / stripe_w);
	float band = smoothstep(0.46, 0.54, f);
	vec3 base = mix(grass_dark, grass_light, band);
	base *= mix(1.0, 0.62 + 0.80 * lum, tex_strength);
	// microvariação em Z: evita a faixa perfeita de gramado sintético
	float fine = fract(wpos.z / 1.9);
	base *= 1.0 + (step(0.5, fine) - 0.5) * 0.015;
	ALBEDO = base;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
"""


# ------------------------------------------------------------------ materiais

static func _key(prefix: String, args: Array) -> String:
	var parts := PackedStringArray([prefix])
	for a in args:
		parts.append(str(a))
	return "|".join(parts)


## Material chapado compartilhado. Sem isso, cada caixa do estádio criava um
## StandardMaterial3D novo e o número de draw calls disparava.
static func flat(color: Color, rough := 0.92, metallic := 0.0) -> StandardMaterial3D:
	var key := _key("f", [color.to_html(), rough, metallic])
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.35
	_mats[key] = m
	return m


static func emissive(color: Color, strength := 1.2) -> StandardMaterial3D:
	var key := _key("e", [color.to_html(), strength])
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.roughness = 0.6
	_mats[key] = m
	return m


static func textured(path: String, tint: Color, rough: float, uv := Vector3.ONE) -> StandardMaterial3D:
	var key := _key("t", [path, tint.to_html(), rough, uv])
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.uv1_scale = uv
		m.uv1_triplanar = false
	_mats[key] = m
	return m


static func pitch_material() -> ShaderMaterial:
	if _pitch_mat != null:
		return _pitch_mat
	var sh := Shader.new()
	sh.code = PITCH_SHADER
	_pitch_mat = ShaderMaterial.new()
	_pitch_mat.shader = sh
	_pitch_mat.set_shader_parameter("grass_dark", GRASS_DARK)
	_pitch_mat.set_shader_parameter("grass_light", GRASS_LIGHT)
	if ResourceLoader.exists(TEX_GRASS):
		_pitch_mat.set_shader_parameter("grass_tex", load(TEX_GRASS))
	return _pitch_mat


## Rede: textura de grade gerada em memória, sem asset externo e sem shader.
static func net_material() -> StandardMaterial3D:
	if _net_mat != null:
		return _net_mat
	var n := 8
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for i in n:
		for t in 2:
			img.set_pixel(i, t, Color(1, 1, 1, 0.95))
			img.set_pixel(t, i, Color(1, 1, 1, 0.95))
	var tex := ImageTexture.create_from_image(img)
	_net_mat = StandardMaterial3D.new()
	_net_mat.albedo_texture = tex
	_net_mat.albedo_color = Color(1, 1, 1, 1.0)
	_net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_net_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_net_mat.texture_repeat = true
	_net_mat.uv1_scale = Vector3(3.0, 1.4, 1.0)
	return _net_mat


# ---------------------------------------------------------------------- céu

static func apply_environment(env: Environment) -> void:
	if env == null:
		return
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	if ResourceLoader.exists(SKY_HDR):
		pano.panorama = load(SKY_HDR)
		pano.energy_multiplier = 0.85
	sky.sky_material = pano
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.9
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 6.0
	# névoa só o suficiente para separar as arquibancadas do horizonte
	env.fog_enabled = true
	env.fog_light_color = Color("#c9d9d2")
	env.fog_light_energy = 0.7
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.04


# ------------------------------------------------------------- arquibancada

## Malha de um espectador low-poly (torso, cabeça, braços, pernas), com cor por
## vértice. O canal alfa marca a camisa, que o shader tinge por instância.
static func spectator_mesh(pose := 0) -> ArrayMesh:
	return _spectator(pose, Color.WHITE, 1.0)


## Versão com a camisa já assada na malha (para bancos de reservas e cases
## únicos, onde não existe dado por instância).
static func spectator_baked(pose: int, shirt: Color) -> ArrayMesh:
	return _spectator(pose, shirt, 0.0)


static func _spectator(pose: int, shirt: Color, shirt_mask: float) -> ArrayMesh:
	var key := "%d|%s|%.1f" % [pose, shirt.to_html(), shirt_mask]
	if _spectator_meshes.has(key):
		return _spectator_meshes[key]
	var parts: Array = []
	var skin := Color("#c88f63")
	var hair := Color("#2a211c")
	var pants := Color("#31343d")

	# torso
	parts.append([_box(0.36, 0.44, 0.26), _xf(0.0, 0.60, 0.0), shirt, shirt_mask])
	# cabeça
	parts.append([_sphere(0.115), _xf(0.0, 0.97, 0.0), skin, 0.0])
	# cabelo
	parts.append([_sphere(0.118), _xf(0.0, 1.01, -0.01, Vector3(1.0, 0.62, 1.0)), hair, 0.0])

	if pose == 0:
		# sentado: coxas para a frente, canelas para baixo
		parts.append([_box(0.14, 0.16, 0.36), _xf(-0.10, 0.46, 0.17), pants, 0.0])
		parts.append([_box(0.14, 0.16, 0.36), _xf(0.10, 0.46, 0.17), pants, 0.0])
		parts.append([_box(0.12, 0.32, 0.12), _xf(-0.10, 0.25, 0.33), pants, 0.0])
		parts.append([_box(0.12, 0.32, 0.12), _xf(0.10, 0.25, 0.33), pants, 0.0])
		parts.append([_box(0.09, 0.32, 0.09), _xf(-0.23, 0.60, 0.04, Vector3.ZERO, Vector3(0, 0, 0.10)), shirt, shirt_mask])
		parts.append([_box(0.09, 0.32, 0.09), _xf(0.23, 0.60, 0.04, Vector3.ZERO, Vector3(0, 0, -0.10)), shirt, shirt_mask])
		parts.append([_sphere(0.055), _xf(-0.21, 0.45, 0.14), skin, 0.0])
		parts.append([_sphere(0.055), _xf(0.21, 0.45, 0.14), skin, 0.0])
	else:
		# em pé: pernas retas
		parts.append([_box(0.15, 0.42, 0.15), _xf(-0.10, 0.24, 0.0), pants, 0.0])
		parts.append([_box(0.15, 0.42, 0.15), _xf(0.10, 0.24, 0.0), pants, 0.0])
		if pose == 2:
			# braços erguidos na comemoração
			parts.append([_box(0.09, 0.36, 0.09), _xf(-0.26, 0.80, 0.02, Vector3.ZERO, Vector3(0, 0, 0.28)), shirt, shirt_mask])
			parts.append([_box(0.09, 0.36, 0.09), _xf(0.26, 0.80, 0.02, Vector3.ZERO, Vector3(0, 0, -0.28)), shirt, shirt_mask])
			parts.append([_sphere(0.055), _xf(-0.31, 0.99, 0.03), skin, 0.0])
			parts.append([_sphere(0.055), _xf(0.31, 0.99, 0.03), skin, 0.0])
		else:
			parts.append([_box(0.09, 0.42, 0.09), _xf(-0.23, 0.58, 0.0), shirt, shirt_mask])
			parts.append([_box(0.09, 0.42, 0.09), _xf(0.23, 0.58, 0.0), shirt, shirt_mask])
			parts.append([_sphere(0.055), _xf(-0.23, 0.34, 0.0), skin, 0.0])
			parts.append([_sphere(0.055), _xf(0.23, 0.34, 0.0), skin, 0.0])

	var mesh := _merge(parts)
	_spectator_meshes[key] = mesh
	return mesh


static func _xf(x: float, y: float, z: float, sc := Vector3.ONE, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(sc), Vector3(x, y, z))


static func box_mesh(w: float, h: float, d: float) -> BoxMesh:
	return _box(w, h, d)


static func sphere_mesh(r: float) -> SphereMesh:
	return _sphere(r)


static func _box(w: float, h: float, d: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(w, h, d)
	return b


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 5
	return s


## Concatena primitivas transformadas numa única superfície com cor por vértice.
static func _merge(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for part in parts:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		var col: Color = part[2]
		var mask: float = part[3]
		var a := mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := verts.size()
		for v in vs:
			verts.append(xf * v)
			cols.append(Color(col.r, col.g, col.b, mask))
		for n in ns:
			norms.append((xf.basis * n).normalized())
		if a[Mesh.ARRAY_INDEX] != null and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				idx.append(base + i)
		else:
			for i in vs.size():
				idx.append(base + i)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
