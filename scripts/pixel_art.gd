class_name PixelArt
extends RefCounted
## Pixel art généré par code : icônes de l'atelier et textures du décor.
## Tout est dessiné à petite taille et affiché sans lissage.

# ---------------------------------------------------------------- icônes 16×16

const INK := {
	".": Color(0, 0, 0, 0),
	"k": Color("0d0e14"), "n": Color("2a2d36"), "d": Color("4a4f5c"), "g": Color("777d8a"),
	"l": Color("a9aeb8"), "w": Color("dfe2e6"), "W": Color("ffffff"),
	"r": Color("e0492f"), "R": Color("a82a22"), "o": Color("f08a1e"), "y": Color("ffc23a"),
	"Y": Color("fff08a"), "b": Color("4f8ed8"), "B": Color("2f5fa8"), "c": Color("8cc3f0"),
}

const ICON_ROWS := {
	"repair": [
		"................",
		"...........kkk..",
		"..........klllk.",
		"..........kl.kk.",
		"..........klk...",
		".........klllk..",
		"........klllk...",
		".......klllk....",
		"......klllk.....",
		".....klllk......",
		"....kgllk.......",
		"...kggllk.......",
		"..kgggk.........",
		"..kggk..........",
		"...kk...........",
		"................",
	],
	"engine": [
		"................",
		"..kk.kk..kk.kk..",
		"..kw.kw..kw.kw..",
		"..kw.kw..kw.kw..",
		".kkkkkkkkkkkkkk.",
		".krrrrrrrrrrrrk.",
		".kRRRRRRRRRRRRk.",
		".kkkkkkkkkkkkkk.",
		".kgggglllggggdk.",
		"kkgdggglllgggdkk",
		"kgkgggglllggggk.",
		".kgggglllgggggk.",
		".kgdgggggggggdk.",
		".kkkkkkkkkkkkkk.",
		"...kk......kk...",
		"................",
	],
	"turbo": [
		"......y.........",
		".....yoy........",
		"....yorry.......",
		"....yorry.......",
		".....yry........",
		".....kkk........",
		"...kkkkkkkk.....",
		"..kBbbbbbbBk....",
		"..kbcbbbbbbk....",
		"..kbcbbbbbbk....",
		"..kbbbbbbbbk....",
		"..kkkkkkkkkk....",
		"..kbbbbbbbbk....",
		"..kBbbbbbbBk....",
		"...kkkkkkkk.....",
		"................",
	],
	"suspension": [
		"................",
		"...kkkkkkkkkk...",
		"...kddddddddk...",
		"...kkkkkkkkkk...",
		"....kyyyyyyk....",
		".....kkkkkk.....",
		"....kyyyyyyk....",
		".....kkkkkk.....",
		"....kyyyyyyk....",
		".....kkkkkk.....",
		"....kyyyyyyk....",
		".....kkkkkk.....",
		"...kkkkkkkkkk...",
		"...kddddddddk...",
		"...kkkkkkkkkk...",
		"................",
	],
	"chassis": [
		"................",
		".kkkkkkkkkkkkkk.",
		".kllllllllllllk.",
		".klgggggggggglk.",
		".klgkggggggkglk.",
		".klggkggggkgglk.",
		".klgggkggkggglk.",
		".klggggkkgggglk.",
		".klgggkggkggglk.",
		".klggkggggkgglk.",
		"..klkggggggklk..",
		"..klggggggggk...",
		"...klggggggk....",
		"....kllllllk....",
		".....kkkkkk.....",
		"................",
	],
}

static var _icons := {}


static func icon(name_: String) -> ImageTexture:
	if _icons.has(name_):
		return _icons[name_]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if name_ == "tires":
		_draw_tire(img)
	else:
		var rows: Array = ICON_ROWS[name_]
		for y in 16:
			var row: String = rows[y]
			for x in mini(16, row.length()):
				img.set_pixel(x, y, INK[row[x]])
	var tex := ImageTexture.create_from_image(img)
	_icons[name_] = tex
	return tex


static func _draw_tire(img: Image) -> void:
	var c := Vector2(7.5, 7.5)
	for y in 16:
		for x in 16:
			var d := Vector2(x, y).distance_to(c)
			var a := atan2(y - c.y, x - c.x)
			var col := Color(0, 0, 0, 0)
			if d < 2.0:
				col = INK["g"]
			elif d < 3.0:
				col = INK["k"]
			elif d < 4.6:
				col = INK["l"]
			elif d < 5.4:
				col = INK["k"]
			elif d < 7.2:
				# sculptures du pneu
				col = INK["d"] if int(floor(a / (TAU / 12.0))) % 2 == 0 else INK["n"]
			elif d < 8.0:
				col = INK["k"]
			img.set_pixel(x, y, col)


# ---------------------------------------------------------------- textures

static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Détail d'asphalte en niveaux de gris (multiplié par la couleur de chaque zone).
static func asphalt() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var v := 0.86
			var r := rng.randf()
			if r < 0.12:
				v = 0.74
			elif r < 0.2:
				v = 1.0
			img.set_pixel(x, y, Color(v, v, v))
	# quelques fissures
	for k in 3:
		var p := Vector2i(rng.randi_range(0, 31), rng.randi_range(0, 31))
		for s in 9:
			img.set_pixelv(Vector2i(posmod(p.x, 32), posmod(p.y, 32)), Color(0.66, 0.66, 0.66))
			p += Vector2i(1 if rng.randf() < 0.7 else 0, 1 if rng.randf() < 0.5 else -1)
	return _tex(img)


## Herbe : touffes et petites fleurs sur un fond tramé.
static func grass(base: Color, alt: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var dark := base.darkened(0.25)
	var light := base.lightened(0.18)
	for y in 32:
		for x in 32:
			var c := base
			if (x + y) % 2 == 0 and rng.randf() < 0.35:
				c = alt
			img.set_pixel(x, y, c)
	for k in 26:
		var x := rng.randi_range(0, 31)
		var y := rng.randi_range(1, 31)
		img.set_pixel(x, y, dark)
		img.set_pixel(x, posmod(y - 1, 32), light)
	for k in 4:
		img.set_pixel(rng.randi_range(0, 31), rng.randi_range(0, 31), Color("fff08a") if k % 2 == 0 else Color("dfe2e6"))
	return _tex(img)


## Grandes parcelles de champs, pour casser la répétition du sol vu de loin.
static func fields(base: Color, alt: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 1, 1))
	var tones := [Color(1, 1, 1), Color(0.86, 0.9, 0.82), Color(1.08, 1.04, 0.9), Color(0.92, 0.96, 0.92)]
	for k in 14:
		var r := Rect2i(rng.randi_range(0, 63), rng.randi_range(0, 63), rng.randi_range(8, 24), rng.randi_range(6, 18))
		var t: Color = tones[k % tones.size()]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				img.set_pixel(posmod(x, 64), posmod(y, 64), Color(minf(t.r, 1.0), minf(t.g, 1.0), minf(t.b, 1.0)))
	# chemins de terre
	for k in 3:
		var y0 := rng.randi_range(0, 63)
		for x in 64:
			img.set_pixel(x, posmod(y0 + int(sin(x * 0.2 + k) * 3.0), 64), Color(1.0, 0.85, 0.65))
	return _tex(img)


## Poutrelle de pylône en treillis (trous transparents).
static func girder() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var steel := Color("777d8a")
	var hi := Color("a9aeb8")
	var lo := Color("4a4f5c")
	for i in 16:
		img.set_pixel(0, i, hi)
		img.set_pixel(1, i, steel)
		img.set_pixel(14, i, steel)
		img.set_pixel(15, i, lo)
		img.set_pixel(i, 0, steel)
		img.set_pixel(i, 15, lo)
		img.set_pixel(i, i, steel)
		img.set_pixel(15 - i, i, lo)
	return _tex(img)


## Ciel en panorama : bandes de dégradé tramées, nuages en pixels, sol sous l'horizon.
static func sky(top: Color, horizon: Color, ground: Color, seed_ := 3) -> ImageTexture:
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var half := h / 2
	for y in half:
		var t := pow(float(y) / half, 1.6)    # 0 en haut, 1 à l'horizon
		for x in w:
			var b: float = bayer[(y % 4) * 4 + (x % 4)] / 16.0
			var steps := 7.0
			var q: float = floor(t * steps + b) / steps
			img.set_pixel(x, y, top.lerp(horizon, clampf(q, 0.0, 1.0)))
	for y in range(half, h):
		for x in w:
			img.set_pixel(x, y, ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var white := horizon.lerp(Color.WHITE, 0.75)
	var shade := horizon.lerp(Color("a9aeb8"), 0.5)
	for k in 22:
		var cx := rng.randi_range(0, w - 1)
		var cy := rng.randi_range(half - 46, half - 10)
		var cw := rng.randi_range(14, 40)
		var ch := rng.randi_range(4, 8)
		for y in range(-ch, ch + 1):
			for x in range(-cw, cw + 1):
				var e := pow(float(x) / cw, 2.0) + pow(float(y) / ch, 2.0) * (1.6 if y < 0 else 0.8)
				if e < 1.0:
					var col := shade if y > ch * 0.3 else white
					img.set_pixel(posmod(cx + x, w), clampi(cy + y, 0, half - 1), col)
	return ImageTexture.create_from_image(img)


## Matériau des montagnes : roche striée, neige au-dessus d'une altitude.
static func rock_material(rock: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 rock : source_color;
uniform float snow_line = 130.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float band = floor(wpos.y / 9.0);
	float stripe = mod(band, 2.0) * 0.08;
	vec3 c = rock * (0.92 + stripe);
	float n = fract(sin(dot(floor(wpos.xz / 6.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (wpos.y > snow_line + n * 25.0) { c = vec3(0.9, 0.92, 0.95); }
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("rock", Vector3(rock.r, rock.g, rock.b))
	return m


## Matériau du sol : herbe de détail (tous les 4 m) × parcelles (tous les 96 m).
static func ground_material(base: Color, alt: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D detail : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D patches : source_color, filter_nearest, repeat_enable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = texture(detail, wpos.xz / 4.0).rgb;
	vec3 p = texture(patches, wpos.xz / 96.0).rgb;
	ALBEDO = d * p;
	ROUGHNESS = 1.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("detail", grass(base, alt))
	m.set_shader_parameter("patches", fields(base, alt))
	return m
