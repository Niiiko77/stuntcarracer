class_name UiKit
extends RefCounted
## Charte graphique pixel : palette, police, et briques d'interface (cadres, barres d'options
## numérotées, jauges). L'écran est rendu en 400×225 puis agrandi sans lissage.

# Palette (39 couleurs). Le filtre pixel ramène aussi la 3D à ces couleurs.
const PALETTE := [
	"0d0e14", "2a2d36", "4a4f5c", "777d8a", "a9aeb8", "dfe2e6", "ffffff",
	"1c2f5e", "2f5fa8", "4f8ed8", "8cc3f0", "3b6a9a", "6fa0c8", "b8d8ec",
	"1f3d22", "2f6a2f", "4f9a3a", "8ccf5a", "5c6b2e", "8a9a4a", "b9c27a",
	"3d2a1e", "6b4a2f", "9a7048", "c9a26a", "e6cfa0",
	"5c1a1a", "a82a22", "e0492f",
	"f08a1e", "ffc23a", "fff08a",
	"4a2f5e", "8f5bb0", "d98aa8", "f2b98a",
	"1f6b6b", "3fae9e", "c8e6d8",
]

const INK := Color("dfe2e6")
const WHITE := Color("ffffff")
const DIM := Color("a9aeb8")
const DARK := Color("0d0e14")
const SLATE := Color("2a2d36")
const BAR := Color("a9aeb8")
const BAR_TEXT := Color("0d0e14")
const SELECT := Color("f08a1e")
const AMBER := Color("ffc23a")
const RED := Color("e0492f")
const GREEN := Color("8ccf5a")

const FONT_PATH := "res://fonts/Silkscreen-Regular.woff"
const FONT_BOLD_PATH := "res://fonts/Silkscreen-Bold.woff"

static var _font: FontFile
static var _bold: FontFile


static func font(bold := false) -> FontFile:
	if _font == null:
		_font = _load_font(FONT_PATH)
		_bold = _load_font(FONT_BOLD_PATH)
	return _bold if bold else _font


static func _load_font(path: String) -> FontFile:
	var f := FontFile.new()
	f.load_dynamic_font(path)
	# police pixel : pas de lissage ni de positionnement sous-pixel
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.force_autohinter = false
	return f


## Thème global de l'interface : police pixel en 8 px, boutons en barres grises,
## sélection orange.
static var _theme: Theme


## Le thème doit être posé sur le premier Control de chaque CanvasLayer : un CanvasLayer
## interrompt l'héritage du thème depuis la fenêtre.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	_theme = t
	t.default_font = font()
	t.default_font_size = 8
	var normal := _flat(BAR)
	var focus := _flat(SELECT)
	var disabled := _flat(Color("4a4f5c"))
	for st in ["normal", "pressed"]:
		t.set_stylebox(st, "Button", normal)
	t.set_stylebox("hover", "Button", focus)
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("hover_pressed", "Button", focus)
	t.set_stylebox("disabled", "Button", disabled)
	for c in ["font_color", "font_pressed_color"]:
		t.set_color(c, "Button", BAR_TEXT)
	t.set_color("font_hover_color", "Button", DARK)
	t.set_color("font_focus_color", "Button", DARK)
	t.set_color("font_hover_pressed_color", "Button", DARK)
	t.set_color("font_disabled_color", "Button", Color("777d8a"))
	t.set_color("font_color", "Label", INK)
	t.set_constant("separation", "VBoxContainer", 3)
	t.set_constant("separation", "HBoxContainer", 4)
	return t


static func _flat(c: Color, margin := 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.content_margin_left = margin + 2
	sb.content_margin_right = margin
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	# liseré clair en haut, sombre en bas : relief des barres
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = c.lightened(0.35)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	return sb


static func label(parent: Control, text: String, size := 8, color := INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


## Titre avec ombre portée et contour sombre.
static func title(parent: Control, text: String, size := 16, color := AMBER) -> Label:
	var l := label(parent, text, size, color, true)
	l.add_theme_color_override("font_outline_color", DARK)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_shadow_color", Color("a82a22"))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


## Barre d'option numérotée : « 1.  Carrière ».
static func option(parent: Control, number: int, text: String, width := 200) -> Button:
	var b := Button.new()
	b.text = ("%d.  %s" % [number, text]) if number > 0 else text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, 13)
	b.add_theme_font_size_override("font_size", 8)
	parent.add_child(b)
	return b


static func panel(parent: Control, bg := SLATE, margin := 6) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(1)
	sb.border_color = Color("0d0e14")
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin - 1
	sb.content_margin_bottom = margin - 1
	sb.anti_aliasing = false
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


## Grand panneau des menus : fond ardoise bordé de bandes de chantier jaunes et noires,
## comme les garde-corps de l'échafaudage qui porte la piste.
static func sign_panel(parent: Control) -> MarginContainer:
	var frame := NinePatchRect.new()
	frame.texture = _hazard_texture()
	frame.patch_margin_left = 4
	frame.patch_margin_right = 4
	frame.patch_margin_top = 4
	frame.patch_margin_bottom = 4
	frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	var box := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		box.add_theme_constant_override("margin_" + side, 4)
	var holder := MarginContainer.new()
	parent.add_child(holder)
	holder.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.show_behind_parent = true
	holder.add_child(box)
	var inner := panel(box, Color("2a2d36"), 8)
	var content := MarginContainer.new()
	inner.add_child(content)
	return content


static var _hazard: ImageTexture


static func _hazard_texture() -> ImageTexture:
	if _hazard:
		return _hazard
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := Color("ffc23a")
	var black := Color("0d0e14")
	for y in 12:
		for x in 12:
			var edge := x < 4 or x >= 8 or y < 4 or y >= 8
			if edge:
				img.set_pixel(x, y, yellow if ((x + y) / 3) % 2 == 0 else black)
	_hazard = ImageTexture.create_from_image(img)
	return _hazard


static func bar(parent: Control, color: Color, width := 70) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(width, 5)
	b.max_value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("0d0e14")
	bg.border_color = Color("4a4f5c")
	bg.set_border_width_all(1)
	bg.anti_aliasing = false
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.anti_aliasing = false
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	parent.add_child(b)
	return b


## Fond assombri plein écran avec un conteneur centré.
static func overlay(layer: CanvasLayer, dim := 0.55) -> Control:
	var c := ColorRect.new()
	c.color = Color(0.05, 0.055, 0.08, dim)
	c.theme = theme()
	layer.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	c.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func center_of(ov: Control) -> Control:
	return ov.get_child(0)


static func money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " €"


static func pips(level: int, total := 3) -> String:
	return "[" + "#".repeat(level) + "-".repeat(total - level) + "]"


## Filtre pixel : ramène l'image 3D à la palette avec un tramage ordonné (Bayer 4×4).
## À placer sous l'interface (calque 0) : l'interface, elle, utilise déjà la palette.
static func make_pixel_filter() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	var cols := PackedStringArray()
	for h in PALETTE:
		var c := Color(h)
		cols.append("vec3(%.4f, %.4f, %.4f)" % [c.r, c.g, c.b])
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float spread = 0.09;
const vec3 PAL[%d] = vec3[%d](%s);
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	ivec2 p = ivec2(FRAGCOORD.xy) %% 4;
	float t = BAYER[p.y * 4 + p.x] / 16.0 - 0.47;
	c += t * spread;
	float best = 1e9;
	vec3 outc = c;
	for (int i = 0; i < %d; i++) {
		vec3 d = c - PAL[i];
		float e = dot(d * vec3(0.3, 0.59, 0.11), d) + 0.15 * dot(d, d);
		if (e < best) { best = e; outc = PAL[i]; }
	}
	COLOR = vec4(outc, 1.0);
}
""" % [PALETTE.size(), PALETTE.size(), ", ".join(cols), PALETTE.size()]
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer


## Jauge segmentée façon diodes : 12 segments séparés, contour sombre.
class SegBar extends Control:
	var value := 100.0
	var segments := 12
	var color_full := Color("ffc23a")
	var color_low := Color("ffc23a")
	var color_off := Color(0.05, 0.055, 0.08, 0.7)

	func _init(w := 72, h := 6) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float) -> void:
		if not is_equal_approx(v, value):
			value = v
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var seg_w := floorf((w - (segments - 1)) / segments)
		var lit := int(ceil(value / 100.0 * segments - 0.001))
		var col := color_full.lerp(color_low, 1.0 - value / 100.0)
		for k in segments:
			var r := Rect2(k * (seg_w + 1), 0, seg_w, h)
			draw_rect(r.grow(1), Color("0d0e14"))
			draw_rect(r, col if k < lit else color_off)
			if k < lit:
				draw_rect(Rect2(r.position, Vector2(seg_w, 1)), col.lightened(0.4))
