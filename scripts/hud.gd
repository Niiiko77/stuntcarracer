class_name Hud
extends CanvasLayer
## Interface : tableau de bord, chrono, position, messages, menu principal, pause et résultats.
## Tout est construit par code ; la charte graphique viendra plus tard.

signal start_requested(track_idx: int, mode: String)
signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
signal career_continue_requested
signal career_new_requested
signal preview_requested(track_idx: int)

const AMBER := Color("ffb43a")
const RED := Color("ff5340")
const INK := Color("eef1f6")
const DIM := Color("9aa3b5")
const PANEL := Color(0.055, 0.067, 0.1, 0.8)

var race_box: Control
var lap_lbl: Label
var time_lbl: Label
var last_lbl: Label
var best_lbl: Label
var pos_box: Control
var pos_lbl: Label
var gap_lbl: Label
var dash: Control
var speed_lbl: Label
var boost_bar: ProgressBar
var dmg_bar: ProgressBar
var msg_big: Label
var msg_sub: Label
var msg_t := 0.0

var menu: Control
var career_box: VBoxContainer
var continue_btn: Button
var new_btn: Button
var new_confirm := false
var pause_restart: Button
var pause_menu_btn: Button
var menu_tracks: VBoxContainer
var menu_desc: Label
var diff_btn: Button
var difficulty := 1
const DIFF_NAMES := ["Facile", "Normal", "Difficile"]
var pause_menu: Control
var results: Control
var results_title: Label
var results_body: Label
var results_first: Button

var tracks: Array = []
var records := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_race_hud()
	_build_menu()
	_build_pause()
	_build_results()
	show_race_hud(false)


# ---------------------------------------------------------------- briques

static func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


static func _label(parent: Control, text: String, size := 16, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


static func _bar(parent: Control, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(240, 12)
	b.max_value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.border_color = Color(1, 1, 1, 0.14)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	parent.add_child(b)
	return b


static func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size = Vector2(320, 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(b)
	return b


func _overlay() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.04, 0.05, 0.07, 0.6)
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	c.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


# ---------------------------------------------------------------- course

func _build_race_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	race_box = _panel(root)
	var v := VBoxContainer.new()
	race_box.add_child(v)
	_label(v, "TOUR", 12, DIM)
	lap_lbl = _label(v, "—", 24)
	time_lbl = _label(v, "0:00.00", 30, AMBER)
	last_lbl = _label(v, "Dernier —", 15, DIM)
	best_lbl = _label(v, "Meilleur —", 15, DIM)
	race_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)

	pos_box = _panel(root)
	var pv := VBoxContainer.new()
	pos_box.add_child(pv)
	_label(pv, "POSITION", 12, DIM)
	pos_lbl = _label(pv, "1re / 3", 30)
	gap_lbl = _label(pv, "Devant : Gaston Lebrun, 000 m", 15, DIM)
	pos_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	pos_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	dash = _panel(root)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	dash.add_child(h)
	speed_lbl = _label(h, "0", 48)
	speed_lbl.custom_minimum_size = Vector2(90, 0)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(h, "km/h", 14, DIM).size_flags_vertical = Control.SIZE_SHRINK_END
	var g := VBoxContainer.new()
	h.add_child(g)
	_label(g, "TURBO", 12, DIM)
	boost_bar = _bar(g, AMBER)
	_label(g, "CHÂSSIS", 12, DIM)
	dmg_bar = _bar(g, RED)
	dash.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)
	dash.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dash.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var mv := VBoxContainer.new()
	mv.anchor_left = 0.0
	mv.anchor_right = 1.0
	mv.anchor_top = 0.26
	mv.anchor_bottom = 0.26
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mv)
	msg_big = _label(mv, "", 64)
	msg_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	msg_big.add_theme_constant_override("shadow_offset_y", 3)
	msg_sub = _label(mv, "", 20)
	msg_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))


func show_race_hud(on: bool, duel := true) -> void:
	race_box.visible = on
	dash.visible = on
	pos_box.visible = on and duel


func message(big: String, sub := "", dur := 2.0) -> void:
	msg_big.text = big
	msg_sub.text = sub
	msg_t = dur


static func fmt(t: float) -> String:
	if t < 0.0:
		return "—"
	var m := int(t / 60.0)
	return "%d:%05.2f" % [m, t - m * 60.0]


func update_race(car: Car, laps: int, cars: Array, dt: float) -> void:
	speed_lbl.text = str(roundi(absf(car.vF) * 3.6))
	boost_bar.value = car.boost
	dmg_bar.value = car.damage
	var lap_now := mini(car.laps_done + 1, laps) if laps > 0 else car.laps_done + 1
	lap_lbl.text = ("%d / %d" % [lap_now, laps]) if laps > 0 else str(lap_now)
	time_lbl.text = fmt(car.lap_time)
	last_lbl.text = "Dernier " + fmt(car.last_lap)
	best_lbl.text = "Meilleur " + fmt(car.best_lap)
	if cars.size() > 1:
		var order := race_order(cars)
		var rank := order.find(car)
		pos_lbl.text = "%s / %d" % [ordinal(rank + 1), cars.size()]
		if rank > 0:
			var ahead: Car = order[rank - 1]
			gap_lbl.text = "Devant : %s, %d m" % [ahead.display_name, int((ahead.total_progress() - car.total_progress()) * car.track.ds)]
		elif order.size() > 1:
			var behind: Car = order[1]
			gap_lbl.text = "Derrière : %s, %d m" % [behind.display_name, int((car.total_progress() - behind.total_progress()) * car.track.ds)]
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			message("", "", 0.0)


static func ordinal(n: int) -> String:
	return "1re" if n == 1 else "%de" % n


## Classement en course : arrivés (par temps), puis en course (par distance), puis épaves.
static func race_order(cars: Array) -> Array:
	var order := cars.duplicate()
	order.sort_custom(func(a: Car, b: Car):
		var ka := 2 if a.wrecked else (0 if a.finished else 1)
		var kb := 2 if b.wrecked else (0 if b.finished else 1)
		if ka != kb:
			return ka < kb
		if ka == 0:
			return a.race_time < b.race_time
		return a.total_progress() > b.total_progress())
	return order


# ---------------------------------------------------------------- menus

func _build_menu() -> void:
	menu = _overlay()
	var center: Control = menu.get_child(0)
	var p := _panel(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	_label(v, "HAUTE VOLTIGE", 44, AMBER)
	_label(v, "Courses sur circuits suspendus", 18, DIM)
	v.add_child(HSeparator.new())
	_label(v, "CARRIÈRE", 12, DIM)
	career_box = VBoxContainer.new()
	career_box.add_theme_constant_override("separation", 6)
	v.add_child(career_box)
	continue_btn = _button(career_box, "Continuer la carrière")
	continue_btn.custom_minimum_size = Vector2(560, 36)
	continue_btn.pressed.connect(func(): career_continue_requested.emit())
	continue_btn.focus_entered.connect(func(): menu_desc.text = "Reprendre là où vous vous étiez arrêté.")
	new_btn = _button(career_box, "Nouvelle carrière")
	new_btn.custom_minimum_size = Vector2(560, 36)
	new_btn.pressed.connect(_on_new_career)
	new_btn.focus_entered.connect(func(): menu_desc.text = "Commencer en division 4 avec 1 500 € et une voiture d'origine.")
	new_btn.focus_exited.connect(func():
		new_confirm = false
		new_btn.text = "Nouvelle carrière")
	v.add_child(HSeparator.new())
	_label(v, "COURSE RAPIDE", 12, DIM)
	menu_tracks = VBoxContainer.new()
	menu_tracks.add_theme_constant_override("separation", 6)
	v.add_child(menu_tracks)
	menu_desc = _label(v, "", 15, DIM)
	menu_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_desc.custom_minimum_size = Vector2(560, 42)
	v.add_child(HSeparator.new())
	diff_btn = _button(v, "")
	diff_btn.pressed.connect(func():
		difficulty = (difficulty + 1) % 3
		_refresh_diff())
	_refresh_diff()
	var q := _button(v, "Quitter")
	q.pressed.connect(func(): quit_requested.emit())
	_label(v, "↑ ↓ choisir · Entrée valider · en course : C caméra, R replacer, Échap pause", 13, DIM)


func _refresh_diff() -> void:
	diff_btn.text = "Adversaire : " + DIFF_NAMES[difficulty]


func set_tracks(list: Array, recs: Dictionary) -> void:
	tracks = list
	records = recs
	for c in menu_tracks.get_children():
		c.queue_free()
	for idx in list.size():
		var d: Dictionary = list[idx]
		var rec := fmt(float(records.get(d.name, -1.0)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		menu_tracks.add_child(row)
		var b := _button(row, "%s   ·   record %s" % [d.name, rec])
		b.custom_minimum_size = Vector2(420, 36)
		b.pressed.connect(func(): start_requested.emit(idx, "duel"))
		b.focus_entered.connect(func():
			menu_desc.text = d.desc + "\nDuel contre l'ordinateur, 3 tours."
			preview_requested.emit(idx))
		var free := _button(row, "Essais")
		free.custom_minimum_size = Vector2(130, 36)
		free.tooltip_text = "Rouler seul, sans adversaire ni limite de tours"
		free.pressed.connect(func(): start_requested.emit(idx, "free"))
		free.focus_entered.connect(func():
			menu_desc.text = d.desc + "\nEssais libres : seul en piste, tours illimités."
			preview_requested.emit(idx))


func _on_new_career() -> void:
	if continue_btn.visible and not new_confirm:
		new_confirm = true
		new_btn.text = "Confirmer : effacer la carrière en cours ?"
		menu_desc.text = "Appuyez encore pour effacer la sauvegarde et repartir de zéro."
		return
	new_confirm = false
	new_btn.text = "Nouvelle carrière"
	career_new_requested.emit()


## summary : texte du bouton « Continuer », vide s'il n'y a pas de sauvegarde.
func show_menu(on: bool, summary := "") -> void:
	menu.visible = on
	if on:
		continue_btn.visible = summary != ""
		continue_btn.text = "Continuer la carrière   ·   " + summary
		new_confirm = false
		new_btn.text = "Nouvelle carrière"
		await get_tree().process_frame
		(continue_btn if continue_btn.visible else new_btn).grab_focus()


func _build_pause() -> void:
	pause_menu = _overlay()
	var p := _panel(pause_menu.get_child(0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_label(v, "PAUSE", 40, AMBER)
	var r := _button(v, "Reprendre")
	r.pressed.connect(func(): resume_requested.emit())
	pause_restart = _button(v, "Recommencer la course")
	pause_restart.pressed.connect(func(): restart_requested.emit())
	pause_menu_btn = _button(v, "Retour au menu")
	pause_menu_btn.pressed.connect(func(): menu_requested.emit())
	pause_menu.visible = false


## career : en carrière, pas de « recommencer » ; quitter la course compte comme un abandon.
func show_pause(on: bool, career := false) -> void:
	pause_menu.visible = on
	if on:
		pause_restart.visible = not career
		pause_menu_btn.text = "Abandonner la course (0 point)" if career else "Retour au menu"
		(pause_menu.get_child(0).get_child(0).get_child(0).get_child(1) as Button).grab_focus()


func _build_results() -> void:
	results = _overlay()
	var p := _panel(results.get_child(0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	results_title = _label(v, "", 52, AMBER)
	results_body = _label(v, "", 18, INK)
	results_first = _button(v, "Rejouer")
	results_first.pressed.connect(func(): restart_requested.emit())
	_button(v, "Retour au menu").pressed.connect(func(): menu_requested.emit())
	results.visible = false


func show_results(on: bool, title := "", body := "", win := true) -> void:
	results.visible = on
	if on:
		results_title.text = title
		results_title.add_theme_color_override("font_color", AMBER if win else RED)
		results_body.text = body
		results_first.grab_focus()
