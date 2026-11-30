class_name Hud
extends CanvasLayer
## Interface de course (tableau de bord, chrono, position, messages) et menus généraux :
## menu principal, course rapide, pause, résultats, présentation du circuit.
## Écran de référence : 400×225 pixels (voir UiKit).

signal start_requested(track_idx: int, mode: String)
signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
signal career_requested
signal preview_requested(track_idx: int)

const DIFF_NAMES := ["Facile", "Normal", "Difficile"]

var race_root: Control
var race_box: Control
var lap_lbl: Label
var time_lbl: Label
var best_lbl: Label
var pos_box: Control
var pos_lbl: Label
var gap_lbl: Label
var dash: Control
var speed_lbl: Label
var boost_seg: UiKit.SegBar
var dmg_seg: UiKit.SegBar
var msg_big: Label
var msg_sub: Label
var msg_t := 0.0

var main_menu: Control
var quick_menu: Control
var quick_list: VBoxContainer
var quick_desc: Label
var quick_mode: Control
var quick_mode_title: Label
var quick_mode_first: Button
var diff_btn: Button
var difficulty := 1
var quick_track := 0
var pause_menu: Control
var pause_restart: Button
var pause_menu_btn: Button
var results: Control
var results_title: Label
var results_body: Label
var results_first: Button
var present: Control
var present_name: Label
var present_sub: Label

var tracks: Array = []
var records := {}


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_race_hud()
	_build_main_menu()
	_build_quick_menu()
	_build_pause()
	_build_results()
	_build_present()
	hide_menus()
	show_race_hud(false)


func hide_menus() -> void:
	for c in [main_menu, quick_menu, quick_mode, pause_menu, results, present]:
		c.visible = false


static func fmt(t: float) -> String:
	if t < 0.0:
		return "-:--.--"
	var m := int(t / 60.0)
	return "%d:%05.2f" % [m, t - m * 60.0]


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


func _vbox(parent: Control, sep := 3) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


func _focus_first(box: Control) -> void:
	await get_tree().process_frame
	for c in box.get_children():
		if c is Button and c.visible and not c.disabled:
			c.grab_focus()
			return


# ================================================================ course

## Texte de course détouré en noir : lisible sur le ciel comme sur la piste, sans cadre.
func _hud_label(parent: Control, text: String, size: int, color: Color, bold := false) -> Label:
	var l := UiKit.label(parent, text, size, color, bold)
	l.add_theme_color_override("font_outline_color", UiKit.DARK)
	l.add_theme_constant_override("outline_size", 3 if size >= 16 else 2)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _build_race_hud() -> void:
	race_root = Control.new()
	race_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	race_root.theme = UiKit.theme()
	add_child(race_root)
	race_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# en haut à gauche : tour et chronos
	race_box = VBoxContainer.new()
	race_box.add_theme_constant_override("separation", 0)
	race_root.add_child(race_box)
	lap_lbl = _hud_label(race_box, "TOUR 1 / 3", 8, UiKit.WHITE, true)
	time_lbl = _hud_label(race_box, "0:00.00", 16, UiKit.AMBER, true)
	best_lbl = _hud_label(race_box, "MEILLEUR -:--.--", 8, UiKit.INK)
	race_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 6)

	# en haut à droite : position
	pos_box = VBoxContainer.new()
	pos_box.add_theme_constant_override("separation", 0)
	race_root.add_child(pos_box)
	pos_lbl = _hud_label(pos_box, "1re / 3", 24, UiKit.WHITE, true)
	pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gap_lbl = _hud_label(pos_box, "DEVANT : PERSONNE", 8, UiKit.INK)
	gap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pos_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	pos_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	# en bas au centre : vitesse en gros chiffres, jauges segmentées
	dash = HBoxContainer.new()
	dash.add_theme_constant_override("separation", 6)
	race_root.add_child(dash)
	var sp := VBoxContainer.new()
	sp.add_theme_constant_override("separation", -2)
	dash.add_child(sp)
	speed_lbl = _hud_label(sp, "0", 24, UiKit.WHITE, true)
	speed_lbl.custom_minimum_size = Vector2(54, 0)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var unit := _hud_label(sp, "KM/H", 8, UiKit.INK)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 3)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dash.add_child(g)
	_hud_label(g, "TURBO", 8, UiKit.AMBER, true)
	boost_seg = UiKit.SegBar.new()
	boost_seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(boost_seg)
	_hud_label(g, "CHÂSSIS", 8, UiKit.GREEN, true).name = "ChassisLbl"
	dmg_seg = UiKit.SegBar.new()
	dmg_seg.color_full = Color("8ccf5a")
	dmg_seg.color_low = Color("e0492f")
	dmg_seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(dmg_seg)
	dash.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 5)
	dash.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dash.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var mv := VBoxContainer.new()
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	race_root.add_child(mv)
	mv.anchor_left = 0.0
	mv.anchor_right = 1.0
	mv.anchor_top = 0.3
	mv.anchor_bottom = 0.3
	msg_big = UiKit.title(mv, "", 24, UiKit.AMBER)
	msg_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_sub = UiKit.label(mv, "", 8, UiKit.WHITE)
	msg_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_sub.add_theme_color_override("font_outline_color", UiKit.DARK)
	msg_sub.add_theme_constant_override("outline_size", 2)


func show_race_hud(on: bool, multi := true) -> void:
	race_root.visible = on
	pos_box.visible = on and multi


func message(big: String, sub := "", dur := 2.0) -> void:
	msg_big.text = big
	msg_sub.text = sub
	msg_t = dur


func update_race(car: Car, laps: int, cars: Array, dt: float) -> void:
	speed_lbl.text = str(roundi(absf(car.vF) * 3.6))
	boost_seg.set_value(car.boost)
	dmg_seg.set_value(100.0 - car.damage)   # la jauge du châssis se vide avec les dégâts
	var lap_now := mini(car.laps_done + 1, laps) if laps > 0 else car.laps_done + 1
	lap_lbl.text = ("TOUR %d / %d" % [lap_now, laps]) if laps > 0 else "TOUR %d" % lap_now
	time_lbl.text = fmt(car.lap_time)
	best_lbl.text = "MEILLEUR " + fmt(car.best_lap)
	if cars.size() > 1:
		var order := race_order(cars)
		var rank := order.find(car)
		pos_lbl.text = "%s / %d" % [ordinal(rank + 1), cars.size()]
		pos_lbl.add_theme_color_override("font_color", UiKit.AMBER if rank == 0 else UiKit.WHITE)
		if rank > 0:
			var ahead: Car = order[rank - 1]
			gap_lbl.text = "DEVANT : %s  %d M" % [ahead.display_name, int((ahead.total_progress() - car.total_progress()) * car.track.ds)]
		elif order.size() > 1:
			var behind: Car = order[1]
			gap_lbl.text = "DERRIÈRE : %s  %d M" % [behind.display_name, int((car.total_progress() - behind.total_progress()) * car.track.ds)]
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			message("", "", 0.0)


# ================================================================ menu principal

func _menu_sign(ov: Control, heading: String) -> VBoxContainer:
	var content := UiKit.sign_panel(UiKit.center_of(ov))
	var v := _vbox(content, 3)
	var t := UiKit.title(v, "HARD STUNT", 24, UiKit.AMBER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if heading != "":
		var hl := UiKit.label(v, heading, 8, UiKit.WHITE, true)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 2)
	v.add_child(sp)
	return v


func _build_main_menu() -> void:
	main_menu = UiKit.overlay(self, 0.25)
	var v := _menu_sign(main_menu, "SÉLECTION")
	var box := _vbox(v, 4)
	box.name = "Options"
	UiKit.option(box, 1, "Carrière").pressed.connect(func(): career_requested.emit())
	UiKit.option(box, 2, "Course rapide").pressed.connect(show_quick)
	UiKit.option(box, 3, "Quitter").pressed.connect(func(): quit_requested.emit())
	var hint := UiKit.label(v, "HAUT/BAS CHOISIR  -  ENTRÉE VALIDER", 8, UiKit.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_main() -> void:
	hide_menus()
	main_menu.visible = true
	_focus_first(main_menu.find_child("Options", true, false))


# ================================================================ course rapide

func _build_quick_menu() -> void:
	quick_menu = UiKit.overlay(self, 0.25)
	var v := _menu_sign(quick_menu, "COURSE RAPIDE")
	quick_list = _vbox(v, 3)
	quick_desc = UiKit.label(v, "", 8, UiKit.DIM)
	quick_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quick_desc.custom_minimum_size = Vector2(220, 20)

	quick_mode = UiKit.overlay(self, 0.25)
	var m := _menu_sign(quick_mode, "")
	quick_mode_title = UiKit.label(m, "", 8, UiKit.WHITE, true)
	quick_mode_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := _vbox(m, 4)
	box.name = "Options"
	quick_mode_first = UiKit.option(box, 1, "Duel contre l'ordinateur")
	quick_mode_first.pressed.connect(func(): start_requested.emit(quick_track, "duel"))
	UiKit.option(box, 2, "Essais libres").pressed.connect(func(): start_requested.emit(quick_track, "free"))
	diff_btn = UiKit.option(box, 3, "")
	diff_btn.pressed.connect(func():
		difficulty = (difficulty + 1) % 3
		_refresh_diff())
	_refresh_diff()
	UiKit.option(box, 4, "Retour").pressed.connect(show_quick)


func _refresh_diff() -> void:
	diff_btn.text = "3.  Adversaire : " + DIFF_NAMES[difficulty]


func set_tracks(list: Array, recs: Dictionary) -> void:
	tracks = list
	records = recs
	for c in quick_list.get_children():
		c.queue_free()
	for idx in list.size():
		var d: Dictionary = list[idx]
		var rec := fmt(float(records.get(d.name, -1.0)))
		var b := UiKit.option(quick_list, idx + 1, "%s   %s" % [d.name, rec], 220)
		b.pressed.connect(func():
			quick_track = idx
			hide_menus()
			quick_mode.visible = true
			quick_mode_title.text = String(d.name).to_upper()
			quick_mode_first.grab_focus())
		b.focus_entered.connect(func():
			quick_desc.text = d.desc
			preview_requested.emit(idx))
	var back := UiKit.option(quick_list, list.size() + 1, "Retour", 220)
	back.pressed.connect(show_main)
	back.focus_entered.connect(func(): quick_desc.text = "")


func show_quick() -> void:
	hide_menus()
	quick_menu.visible = true
	await get_tree().process_frame
	var i := clampi(quick_track, 0, quick_list.get_child_count() - 1)
	(quick_list.get_child(i) as Button).grab_focus()


# ================================================================ pause et résultats

func _build_pause() -> void:
	pause_menu = UiKit.overlay(self, 0.5)
	var content := UiKit.sign_panel(UiKit.center_of(pause_menu))
	var v := _vbox(content, 4)
	var t := UiKit.title(v, "PAUSE", 16, UiKit.AMBER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := _vbox(v, 4)
	box.name = "Options"
	UiKit.option(box, 1, "Reprendre").pressed.connect(func(): resume_requested.emit())
	pause_restart = UiKit.option(box, 2, "Recommencer la course")
	pause_restart.pressed.connect(func(): restart_requested.emit())
	pause_menu_btn = UiKit.option(box, 3, "Menu principal")
	pause_menu_btn.pressed.connect(func(): menu_requested.emit())


## career : en carrière, pas de « recommencer » ; quitter compte comme un abandon.
func show_pause(on: bool, career := false) -> void:
	pause_menu.visible = on
	if on:
		pause_restart.visible = not career
		pause_menu_btn.text = ("2.  Abandonner (0 point)" if career else "3.  Menu principal")
		_focus_first(pause_menu.find_child("Options", true, false))


func _build_results() -> void:
	results = UiKit.overlay(self, 0.5)
	var content := UiKit.sign_panel(UiKit.center_of(results))
	var v := _vbox(content, 4)
	results_title = UiKit.title(v, "", 24, UiKit.AMBER)
	results_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results_body = UiKit.label(v, "", 8)
	var box := _vbox(v, 4)
	results_first = UiKit.option(box, 1, "Rejouer")
	results_first.pressed.connect(func(): restart_requested.emit())
	UiKit.option(box, 2, "Menu principal").pressed.connect(func(): menu_requested.emit())


func show_results(on: bool, title := "", body := "", win := true) -> void:
	results.visible = on
	if on:
		results_title.text = title
		results_title.add_theme_color_override("font_color", UiKit.AMBER if win else UiKit.RED)
		results_body.text = body
		results_first.grab_focus()


# ================================================================ présentation du circuit

func _build_present() -> void:
	present = Control.new()
	present.mouse_filter = Control.MOUSE_FILTER_IGNORE
	present.theme = UiKit.theme()
	add_child(present)
	present.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var band := ColorRect.new()
	band.color = Color("1f6b6b")
	present.add_child(band)
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.offset_top = -46
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	band.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var holder := CenterContainer.new()
	v.add_child(holder)
	var box := UiKit.panel(holder, UiKit.DARK, 4)
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = Color("dfe2e6")
	sb.set_border_width_all(2)
	present_name = UiKit.label(box, "", 16, UiKit.WHITE, true)
	present_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	present_name.custom_minimum_size = Vector2(220, 0)
	present_sub = UiKit.label(v, "GAUCHE/DROITE : TOURNER LA VUE  -  ENTRÉE : DÉPART", 8, UiKit.AMBER)
	present_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_present(on: bool, name_ := "") -> void:
	present.visible = on
	present_name.text = name_.to_upper()
