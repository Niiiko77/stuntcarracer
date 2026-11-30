class_name CareerUI
extends CanvasLayer
## Écrans de la carrière : tableau de saison, atelier (réparations et améliorations),
## résultats de course.

signal race_requested
signal menu_requested

var career: Career
var hub: Control
var hub_title: Label
var hub_next: Label
var hub_table: GridContainer
var hub_money: Label
var hub_car: Label
var hub_note: Label
var hub_race_btn: Button
var hub_shop_btn: Button

var shop: Control
var shop_money: Label
var shop_damage: Label
var shop_repair_all: Button
var shop_repair_part: Button
var shop_rows: Dictionary = {}
var shop_desc: Label
var shop_back: Button

var result: Control
var result_title: Label
var result_body: Label
var result_msg: Label
var result_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hub()
	_build_shop()
	_build_result()
	hide_all()


func hide_all() -> void:
	hub.visible = false
	shop.visible = false
	result.visible = false


static func money_str(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " €"


func _overlay() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.04, 0.05, 0.07, 0.72)
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	c.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _vbox(parent: Control, sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


# ---------------------------------------------------------------- tableau de saison

func _build_hub() -> void:
	hub = _overlay()
	var p := Hud._panel(hub.get_child(0))
	var v := _vbox(p)
	hub_title = Hud._label(v, "", 40, Hud.AMBER)
	hub_next = Hud._label(v, "", 20)
	v.add_child(HSeparator.new())
	Hud._label(v, "CLASSEMENT DE LA SAISON", 12, Hud.DIM)
	hub_table = GridContainer.new()
	hub_table.columns = 3
	hub_table.add_theme_constant_override("h_separation", 28)
	hub_table.add_theme_constant_override("v_separation", 4)
	v.add_child(hub_table)
	v.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	v.add_child(row)
	var c1 := _vbox(row, 2)
	Hud._label(c1, "BUDGET", 12, Hud.DIM)
	hub_money = Hud._label(c1, "", 24)
	var c2 := _vbox(row, 2)
	Hud._label(c2, "VOITURE", 12, Hud.DIM)
	hub_car = Hud._label(c2, "", 18)
	hub_note = Hud._label(v, "", 15, Hud.DIM)
	hub_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hub_note.custom_minimum_size = Vector2(560, 0)
	v.add_child(HSeparator.new())
	hub_race_btn = Hud._button(v, "Courir")
	hub_race_btn.pressed.connect(func(): race_requested.emit())
	hub_shop_btn = Hud._button(v, "Atelier : réparations et améliorations")
	hub_shop_btn.pressed.connect(show_shop)
	Hud._button(v, "Menu principal").pressed.connect(func(): menu_requested.emit())


func show_hub() -> void:
	hide_all()
	career.emergency_patch()
	hub.visible = true
	hub_title.text = "DIVISION %d  ·  SAISON %d" % [career.division, career.season]
	var tdef: Dictionary = TrackDefs.all()[career.track_index()]
	if career.is_final():
		var other: String = career.finalists[0] if career.finalists[1] == "player" else career.finalists[1]
		hub_next.text = "FINALE : %s, en duel contre %s" % [tdef.name, career.pilot_name(other)]
	else:
		hub_next.text = "%s : %s" % [career.round_label(), tdef.name]
	for c in hub_table.get_children():
		c.queue_free()
	for id in career.standings():
		var r: Dictionary = {} if id == "player" else career.rival(id)
		var name_: String = career.pilot_name(id)
		Hud._label(hub_table, name_, 18, Hud.AMBER if id == "player" else Hud.INK)
		Hud._label(hub_table, "" if id == "player" else String(r.style), 15, Hud.DIM)
		Hud._label(hub_table, "%d pt%s" % [career.points[id], "s" if career.points[id] > 1 else ""], 18)
	hub_money.text = money_str(career.money)
	hub_car.text = "Châssis : %d %% de dégâts   ·   améliorations %d / 15" % [int(career.damage), _total_upgrades()]
	var notes: Array[String] = []
	if career.damage >= 100.0:
		notes.append("Votre voiture est une épave : réparez-la à l'atelier avant de courir.")
	elif career.damage >= 60.0:
		notes.append("Châssis très abîmé : quelques chocs suffiront à le briser.")
	if career.is_final():
		notes.append("Le vainqueur de la finale monte de division.")
	else:
		notes.append("Points : 3 au premier, 1 au deuxième. Après 3 courses, les deux premiers vont en finale et le troisième descend.")
	hub_note.text = "\n".join(notes)
	hub_race_btn.disabled = career.damage >= 100.0
	await get_tree().process_frame
	(hub_shop_btn if hub_race_btn.disabled else hub_race_btn).grab_focus()


func _total_upgrades() -> int:
	var n := 0
	for k in career.upgrades:
		n += int(career.upgrades[k])
	return n


# ---------------------------------------------------------------- atelier

func _build_shop() -> void:
	shop = _overlay()
	var p := Hud._panel(shop.get_child(0))
	var v := _vbox(p, 6)
	Hud._label(v, "ATELIER", 40, Hud.AMBER)
	shop_money = Hud._label(v, "", 22)
	v.add_child(HSeparator.new())
	Hud._label(v, "RÉPARATIONS", 12, Hud.DIM)
	shop_damage = Hud._label(v, "", 18)
	shop_repair_all = Hud._button(v, "")
	shop_repair_all.custom_minimum_size = Vector2(560, 34)
	shop_repair_all.pressed.connect(func():
		career.repair(career.damage)
		_refresh_shop())
	shop_repair_part = Hud._button(v, "")
	shop_repair_part.custom_minimum_size = Vector2(560, 34)
	shop_repair_part.pressed.connect(func():
		career.repair(25.0)
		_refresh_shop())
	v.add_child(HSeparator.new())
	Hud._label(v, "AMÉLIORATIONS", 12, Hud.DIM)
	for key in Career.UPGRADE_ORDER:
		var b := Hud._button(v, "")
		b.custom_minimum_size = Vector2(560, 34)
		var k: String = key
		b.pressed.connect(func():
			career.buy(k)
			_refresh_shop())
		b.focus_entered.connect(func(): shop_desc.text = Career.UPGRADES[k].desc)
		shop_rows[key] = b
	shop_desc = Hud._label(v, "", 15, Hud.DIM)
	shop_desc.custom_minimum_size = Vector2(560, 24)
	v.add_child(HSeparator.new())
	shop_back = Hud._button(v, "Retour")
	shop_back.pressed.connect(show_hub)


func show_shop() -> void:
	hide_all()
	shop.visible = true
	_refresh_shop()
	shop_back.grab_focus()


func _refresh_shop() -> void:
	shop_money.text = "Budget : " + money_str(career.money)
	shop_damage.text = "Châssis : %d %% de dégâts" % int(career.damage)
	var full := career.repair_cost(career.damage)
	shop_repair_all.text = "Tout réparer   ·   %s" % money_str(full)
	shop_repair_all.disabled = career.damage <= 0.0 or full > career.money
	var part := career.repair_cost(minf(25.0, career.damage))
	shop_repair_part.text = "Réparer 25 %%   ·   %s" % money_str(part)
	shop_repair_part.disabled = career.damage <= 0.0 or part > career.money
	for key in Career.UPGRADE_ORDER:
		var b: Button = shop_rows[key]
		var lvl: int = career.upgrades[key]
		var pips := "●".repeat(lvl) + "○".repeat(3 - lvl)
		var price := career.next_price(key)
		var u: Dictionary = Career.UPGRADES[key]
		b.text = "%s   %s   ·   %s" % [u.name, pips, "maximum" if price < 0 else money_str(price)]
		b.disabled = price < 0 or price > career.money
	if not shop_desc.text:
		shop_desc.text = "Les adversaires s'améliorent aussi à chaque division."


# ---------------------------------------------------------------- résultats

func _build_result() -> void:
	result = _overlay()
	var p := Hud._panel(result.get_child(0))
	var v := _vbox(p)
	result_title = Hud._label(v, "", 52, Hud.AMBER)
	result_body = Hud._label(v, "", 18)
	result_msg = Hud._label(v, "", 20, Hud.AMBER)
	result_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_msg.custom_minimum_size = Vector2(560, 0)
	result_btn = Hud._button(v, "Continuer")
	result_btn.pressed.connect(show_hub)


func show_result(res: Dictionary) -> void:
	hide_all()
	result.visible = true
	var good: bool = res.headline in ["1re PLACE", "VICTOIRE EN FINALE"] or res.outcome in ["promoted", "champion", "finalist"]
	result_title.text = res.headline
	result_title.add_theme_color_override("font_color", Hud.AMBER if good else (Hud.RED if res.headline in ["ÉPAVE", "FINALE PERDUE"] else Hud.INK))
	var lines: Array = res.lines.duplicate()
	lines.append("")
	lines.append("Gains : %s   ·   budget %s" % [money_str(res.earned), money_str(career.money)])
	lines.append("Châssis : %d %% de dégâts" % int(career.damage))
	result_body.text = "\n".join(PackedStringArray(lines))
	result_msg.text = res.season_msg
	result_msg.add_theme_color_override("font_color", Hud.RED if res.outcome == "eliminated" else Hud.AMBER)
	result_btn.grab_focus()
