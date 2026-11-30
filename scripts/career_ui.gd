class_name CareerUI
extends CanvasLayer
## Écrans de la carrière, au format 400×225 :
## entrée (continuer / nouvelle), saisie du nom, menu de division, classement de la saison,
## tableau des divisions, atelier, résultats de course.

signal race_requested
signal practice_requested
signal menu_requested
signal new_career_requested(player_name: String)
signal continue_requested

var career: Career

var entry: Control
var entry_continue: Button
var name_screen: Control
var name_edit: LineEdit
var div_menu: Control
var div_title: Label
var div_sub: Label
var div_next: Button
var div_note: Label
var standings: Control
var st_table: GridContainer
var st_info: Label
var st_back: Button
var board: Control
var board_cols: HBoxContainer
var shop: Control
var shop_money: Label
var shop_damage: Label
var shop_repair_all: Button
var shop_repair_part: Button
var shop_rows := {}
var shop_desc: Label
var shop_back: Button
var result: Control
var result_title: Label
var result_body: Label
var result_msg: Label
var result_btn: Button


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_entry()
	_build_name()
	_build_div_menu()
	_build_standings()
	_build_board()
	_build_shop()
	_build_result()
	hide_all()


func hide_all() -> void:
	for c in [entry, name_screen, div_menu, standings, board, shop, result]:
		c.visible = false


func _vbox(parent: Control, sep := 3) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


func _sign(dim := 0.25) -> Array:
	var ov := UiKit.overlay(self, dim)
	var content := UiKit.sign_panel(UiKit.center_of(ov))
	return [ov, _vbox(content, 3)]


func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _show(screen: Control, focus: Control) -> void:
	hide_all()
	screen.visible = true
	await get_tree().process_frame
	if focus and focus.is_visible_in_tree():
		focus.grab_focus()


# ================================================================ entrée et nom

func _build_entry() -> void:
	var s := _sign()
	entry = s[0]
	var v: VBoxContainer = s[1]
	_centered(UiKit.title(v, "CARRIÈRE", 16))
	_centered(UiKit.label(v, "SÉLECTION", 8, UiKit.WHITE, true))
	var box := _vbox(v, 4)
	entry_continue = UiKit.option(box, 1, "Continuer")
	entry_continue.pressed.connect(func(): continue_requested.emit())
	UiKit.option(box, 2, "Nouvelle carrière").pressed.connect(show_name)
	UiKit.option(box, 3, "Retour").pressed.connect(func(): menu_requested.emit())


func show_entry(summary: String) -> void:
	entry_continue.text = "1.  Continuer : " + summary
	_show(entry, entry_continue)


func _build_name() -> void:
	var s := _sign()
	name_screen = s[0]
	var v: VBoxContainer = s[1]
	_centered(UiKit.title(v, "NOUVELLE CARRIÈRE", 16))
	_centered(UiKit.label(v, "NOM ?", 8, UiKit.WHITE, true))
	name_edit = LineEdit.new()
	name_edit.max_length = 12
	name_edit.custom_minimum_size = Vector2(200, 14)
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_override("font", UiKit.font())
	name_edit.add_theme_font_size_override("font_size", 8)
	name_edit.add_theme_color_override("font_color", UiKit.DARK)
	name_edit.add_theme_color_override("caret_color", UiKit.DARK)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.BAR
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.border_width_bottom = 1
	sb.border_color = Color("1f6b6b")
	name_edit.add_theme_stylebox_override("normal", sb)
	name_edit.add_theme_stylebox_override("focus", sb)
	v.add_child(name_edit)
	name_edit.text_submitted.connect(func(t: String):
		var n := t.strip_edges()
		new_career_requested.emit(n if n != "" else "Pilote"))
	_centered(UiKit.label(v, "ENTRÉE VALIDER  -  ÉCHAP RETOUR", 8, UiKit.DIM))
	_centered(UiKit.label(v, "Votre sauvegarde actuelle sera remplacée.", 8, UiKit.RED)).name = "Warn"


func show_name() -> void:
	name_edit.text = ""
	name_screen.find_child("Warn", true, false).visible = Career.has_save()
	_show(name_screen, name_edit)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if name_screen.visible:
		if Career.has_save():
			continue_requested.emit()
		else:
			menu_requested.emit()
	elif standings.visible or board.visible or shop.visible:
		show_div_menu()
	elif div_menu.visible or entry.visible:
		menu_requested.emit()
	else:
		return
	get_viewport().set_input_as_handled()


# ================================================================ menu de division

func _build_div_menu() -> void:
	var s := _sign()
	div_menu = s[0]
	var v: VBoxContainer = s[1]
	div_title = _centered(UiKit.title(v, "DIVISION 4", 16, UiKit.SELECT))
	div_sub = _centered(UiKit.label(v, "", 8, UiKit.WHITE))
	var box := _vbox(v, 3)
	div_next = UiKit.option(box, 1, "", 230)
	div_next.pressed.connect(func(): race_requested.emit())
	UiKit.option(box, 2, "Essais sur ce circuit", 230).pressed.connect(func(): practice_requested.emit())
	UiKit.option(box, 3, "Classement de la saison", 230).pressed.connect(show_standings)
	UiKit.option(box, 4, "Les divisions", 230).pressed.connect(show_board)
	UiKit.option(box, 5, "Atelier", 230).pressed.connect(show_shop)
	UiKit.option(box, 6, "Menu principal", 230).pressed.connect(func(): menu_requested.emit())
	div_note = UiKit.label(v, "", 8, UiKit.DIM)
	div_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	div_note.custom_minimum_size = Vector2(230, 0)


func show_div_menu() -> void:
	career.emergency_patch()
	div_title.text = "DIVISION %d" % career.division
	div_sub.text = "SAISON %d  -  %s  -  %s" % [career.season, career.player_name.to_upper(), UiKit.money(career.money)]
	var tdef: Dictionary = TrackDefs.all()[career.track_index()]
	if career.is_final():
		var other: String = career.finalists[0] if career.finalists[1] == "player" else career.finalists[1]
		div_next.text = "1.  Finale contre %s" % career.pilot_name(other)
	else:
		div_next.text = "1.  %s : %s" % [career.round_label(), tdef.name]
	div_next.disabled = career.damage >= 100.0
	var notes := "Circuit : %s.  Châssis : %d %% de dégâts." % [tdef.name, int(career.damage)]
	if career.damage >= 100.0:
		notes = "Voiture en épave : réparez-la à l'atelier avant de courir."
	elif career.damage >= 60.0:
		notes += " Attention, il est très abîmé."
	div_note.text = notes
	_show(div_menu, div_next if not div_next.disabled else div_next.get_parent().get_child(4))


# ================================================================ classement

func _build_standings() -> void:
	var s := _sign()
	standings = s[0]
	var v: VBoxContainer = s[1]
	_centered(UiKit.title(v, "CLASSEMENT", 16))
	st_table = GridContainer.new()
	st_table.columns = 3
	st_table.add_theme_constant_override("h_separation", 14)
	st_table.add_theme_constant_override("v_separation", 3)
	v.add_child(st_table)
	st_info = UiKit.label(v, "", 8, UiKit.DIM)
	st_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_info.custom_minimum_size = Vector2(230, 0)
	st_back = UiKit.option(v, 0, "Retour", 230)
	st_back.pressed.connect(show_div_menu)


func show_standings() -> void:
	for c in st_table.get_children():
		c.queue_free()
	var rank := 1
	for id in career.standings():
		var col := UiKit.AMBER if id == "player" else UiKit.INK
		UiKit.label(st_table, "%d." % rank, 8, col)
		UiKit.label(st_table, career.pilot_name(id).to_upper(), 8, col, true)
		UiKit.label(st_table, "%d PT%s" % [career.points[id], "S" if career.points[id] > 1 else ""], 8, col)
		rank += 1
	if career.is_final():
		st_info.text = "Finale : le vainqueur monte de division."
	else:
		st_info.text = "%s.  Points : 3 au premier, 1 au deuxième. Après 3 courses, les deux premiers vont en finale ; le troisième descend." % career.round_label()
	_show(standings, st_back)


# ================================================================ tableau des divisions

func _build_board() -> void:
	board = UiKit.overlay(self, 0.6)
	var center := UiKit.center_of(board)
	var v := _vbox(center, 3)
	_centered(UiKit.title(v, "LES DIVISIONS", 16))
	board_cols = HBoxContainer.new()   # en fait une grille 2×2, voir show_board
	v.add_child(board_cols)
	var back := UiKit.option(v, 0, "Retour", 120)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(show_div_menu)
	back.name = "Back"


## Petit portrait provisoire : une plaque à la couleur du pilote avec son nom.
func _badge(parent: Control, name_: String, color: Color) -> void:
	var p := UiKit.panel(parent, color.darkened(0.3), 1)
	var l := UiKit.label(p, name_.to_upper(), 8, UiKit.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", UiKit.DARK)
	l.add_theme_constant_override("outline_size", 2)


func show_board() -> void:
	for c in board_cols.get_children():
		c.queue_free()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	board_cols.add_child(grid)
	for d in [1, 2, 3, 4]:
		var cell := UiKit.panel(grid, Color(0.05, 0.055, 0.08, 0.85), 3)
		cell.custom_minimum_size = Vector2(186, 0)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		cell.add_child(col)
		var mine: bool = d == career.division
		var head := UiKit.label(col, "DIVISION %d%s" % [d, "  (VOUS)" if mine else ""], 8, UiKit.SELECT if mine else UiKit.WHITE, true)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var names := HBoxContainer.new()
		names.add_theme_constant_override("separation", 2)
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(names)
		for r in Career.RIVALS[d]:
			_badge(names, String(r.name).split(" ")[0], Color(String(r.color)))
		if mine:
			_badge(names, career.player_name, Color("2f7de1"))
		var tnames := PackedStringArray()
		for ti in Career.DIV_TRACKS[d]:
			tnames.append(String(TrackDefs.all()[ti].name).replace("Le ", "").replace("La ", "").replace("Les ", ""))
		var tl := UiKit.label(col, ", ".join(tnames), 8, UiKit.DIM)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size = Vector2(180, 0)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_show(board, board.find_child("Back", true, false))


# ================================================================ atelier

const SHORT_NAMES := {"engine": "MOTEUR", "turbo": "TURBO", "suspension": "SUSPENS.", "tires": "PNEUS", "chassis": "CHÂSSIS"}


## Tuile d'atelier : un bouton avec une icône 16×16, un titre et deux lignes d'info.
func _tile(parent: Control, icon_name: String, w: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 46)
	parent.add_child(b)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 3
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	var ic := TextureRect.new()
	ic.texture = PixelArt.icon(icon_name)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(16, 16)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	for k in 2:
		var l := UiKit.label(v, "", 8, UiKit.DARK, k == 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.name = "L%d" % k
	return b


func _tile_text(b: Button, line0: String, line1: String) -> void:
	(b.find_child("L0", true, false) as Label).text = line0
	(b.find_child("L1", true, false) as Label).text = line1
	var col := Color("4a4f5c") if b.disabled else UiKit.DARK
	for n in ["L0", "L1"]:
		(b.find_child(n, true, false) as Label).add_theme_color_override("font_color", col)


func _build_shop() -> void:
	var s := _sign()
	shop = s[0]
	var v: VBoxContainer = s[1]
	v.add_theme_constant_override("separation", 3)
	_centered(UiKit.title(v, "ATELIER", 16))
	shop_money = _centered(UiKit.label(v, "", 8, UiKit.WHITE, true))
	var rep := HBoxContainer.new()
	rep.add_theme_constant_override("separation", 3)
	rep.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(rep)
	shop_damage = UiKit.label(rep, "", 8, UiKit.DIM)
	shop_damage.custom_minimum_size = Vector2(80, 0)
	shop_damage.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shop_repair_all = _tile(rep, "repair", 96)
	shop_repair_all.pressed.connect(func():
		career.repair(career.damage)
		_refresh_shop())
	shop_repair_all.focus_entered.connect(func(): shop_desc.text = "Remet le châssis à neuf.")
	shop_repair_part = _tile(rep, "repair", 96)
	shop_repair_part.pressed.connect(func():
		career.repair(25.0)
		_refresh_shop())
	shop_repair_part.focus_entered.connect(func(): shop_desc.text = "Répare 25 % des dégâts, pour économiser.")
	var up := HBoxContainer.new()
	up.add_theme_constant_override("separation", 3)
	v.add_child(up)
	for key in Career.UPGRADE_ORDER:
		var k: String = key
		var b := _tile(up, k, 54)
		b.custom_minimum_size.y = 56
		b.pressed.connect(func():
			career.buy(k)
			_refresh_shop())
		b.focus_entered.connect(func(): shop_desc.text = "%s : %s" % [Career.UPGRADES[k].name, Career.UPGRADES[k].desc])
		shop_rows[key] = b
	shop_desc = UiKit.label(v, "", 8, UiKit.DIM)
	shop_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_desc.custom_minimum_size = Vector2(282, 20)
	shop_back = UiKit.option(v, 0, "Retour", 282)
	shop_back.pressed.connect(show_div_menu)
	shop_back.focus_entered.connect(func(): shop_desc.text = "Les adversaires s'améliorent aussi à chaque division.")


func show_shop() -> void:
	_refresh_shop()
	_show(shop, shop_back)


func _refresh_shop() -> void:
	shop_money.text = "BUDGET : " + UiKit.money(career.money)
	shop_damage.text = "CHÂSSIS\n%d %% DE\nDÉGÂTS" % int(career.damage)
	var full := career.repair_cost(career.damage)
	shop_repair_all.disabled = career.damage <= 0.0 or full > career.money
	_tile_text(shop_repair_all, "TOUT", UiKit.money(full))
	var part := career.repair_cost(minf(25.0, career.damage))
	shop_repair_part.disabled = career.damage <= 0.0 or part > career.money
	_tile_text(shop_repair_part, "25 %", UiKit.money(part))
	for key in Career.UPGRADE_ORDER:
		var b: Button = shop_rows[key]
		var lvl: int = career.upgrades[key]
		var price := career.next_price(key)
		b.disabled = price < 0 or price > career.money
		_tile_text(b, SHORT_NAMES[key], "MAX" if price < 0 else UiKit.money(price))
		var pips := b.find_child("Pips", true, false) as Label
		if pips == null:
			pips = UiKit.label(b.get_child(0), "", 8, UiKit.DARK)
			pips.name = "Pips"
			pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.get_child(0).move_child(pips, 1)
		pips.text = UiKit.pips(lvl)


# ================================================================ résultats

func _build_result() -> void:
	var s := _sign(0.5)
	result = s[0]
	var v: VBoxContainer = s[1]
	result_title = _centered(UiKit.title(v, "", 24))
	result_body = UiKit.label(v, "", 8)
	result_msg = UiKit.label(v, "", 8, UiKit.AMBER, true)
	result_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_msg.custom_minimum_size = Vector2(240, 0)
	result_btn = UiKit.option(v, 0, "Continuer", 240)
	result_btn.pressed.connect(show_div_menu)


func show_result(res: Dictionary) -> void:
	var good: bool = res.headline in ["1re PLACE", "VICTOIRE EN FINALE"] or res.outcome in ["promoted", "champion", "finalist"]
	result_title.text = res.headline
	var bad: bool = res.headline in ["ÉPAVE", "FINALE PERDUE", "ABANDON"]
	result_title.add_theme_color_override("font_color", UiKit.AMBER if good else (UiKit.RED if bad else UiKit.WHITE))
	var lines: Array = res.lines.duplicate()
	lines.append("")
	lines.append("Gains : %s   Budget : %s" % [UiKit.money(res.earned), UiKit.money(career.money)])
	lines.append("Châssis : %d %% de dégâts" % int(career.damage))
	result_body.text = "\n".join(PackedStringArray(lines))
	result_msg.text = res.season_msg
	result_msg.add_theme_color_override("font_color", UiKit.RED if res.outcome == "eliminated" else UiKit.AMBER)
	_show(result, result_btn)
