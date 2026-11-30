extends Node
## Gestionnaire de jeu : menus, carrière, construction du monde, compte à rebours,
## courses à plusieurs voitures, collisions entre voitures, caméra et résultats.

enum State { INTRO, MENU, CAREER, PRESENT, COUNTDOWN, RACE, DONE }

const LAPS := 3
const SKILLS := [0.84, 0.92, 0.985]
const RECORDS_PATH := "user://records.cfg"
const COCKPIT := Vector3(-0.32, 0.44, 0.3)   # place du conducteur, à gauche
const PLAYER_COLOR := Color("2f7de1")

var hud: Hud
var career_ui: CareerUI
var career: Career
var world: Node3D
var track: Track
var player: Car
var cars: Array[Car] = []
var drivers := {}            # Car -> AIDriver
var car_ids := {}            # Car -> identifiant de carrière ("player", "a", "b")
var bump_pairs := {}
var camera: Camera3D
var thump_player: AudioStreamPlayer

var state := State.MENU
var mode := "duel"           # "career", "duel" ou "free"
var track_idx := 0
var countdown := 0.0
var last_count := -1
var cam_mode := 0
var cam_heading := Vector3(0, 0, -1)
var cam_up := Vector3.UP
var cam_snap := true
var muted := false
var records := {}
var menu_angle := 0.0
var present_angle := 0.0
var track_center := Vector3.ZERO
var prev_laps := 0
var prev_fallen := false
var abandoned := false

# tests automatiques (voir README)
var autotest := false
var auto_career := 0
var auto_done := 0
var test_t := 0.0
var test_next := 0.0
var test_bump := -1.0
var test_loop := -1.0
var test_shots: Array[float] = []
var test_out := ""
var menu_shot := ""
var menu_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_load_records()
	hud = Hud.new()
	add_child(hud)
	hud.start_requested.connect(start_race)
	hud.resume_requested.connect(func(): _set_paused(false))
	hud.restart_requested.connect(func(): start_race(track_idx, mode))
	hud.menu_requested.connect(_on_leave_race)
	hud.quit_requested.connect(func(): get_tree().quit())
	hud.career_requested.connect(_on_career_menu)
	hud.preview_requested.connect(_preview_track)
	career_ui = CareerUI.new()
	add_child(career_ui)
	career_ui.race_requested.connect(func(): start_race(career.track_index(), "career"))
	career_ui.practice_requested.connect(func(): start_race(career.track_index(), "practice"))
	career_ui.menu_requested.connect(go_menu)
	career_ui.new_career_requested.connect(func(n: String): open_career(true, n))
	career_ui.continue_requested.connect(func(): open_career(false))
	# charte pixel : thème global et filtre de palette sur la 3D
	get_tree().root.theme = UiKit.theme()
	add_child(UiKit.make_pixel_filter())
	thump_player = AudioStreamPlayer.new()
	thump_player.stream = _make_thump()
	add_child(thump_player)

	var args := OS.get_cmdline_user_args()
	var idx := 0
	for a in args:
		if a.begins_with("--menushot="):
			menu_shot = a.substr(11)
		elif a.begins_with("--track="):
			idx = int(a.substr(8))
		elif a.begins_with("--shots="):
			for v in a.substr(8).split(","):
				test_shots.append(float(v))
		elif a.begins_with("--out="):
			test_out = a.substr(6)
		elif a.begins_with("--cam="):
			cam_mode = int(a.substr(6))
		elif a.begins_with("--bump="):
			test_bump = float(a.substr(7))
		elif a.begins_with("--loopspeed="):
			test_loop = float(a.substr(12))
		elif a.begins_with("--autocareer="):
			auto_career = int(a.substr(13))
	var screen := ""
	for a in args:
		if a.begins_with("--screen="):
			screen = a.substr(9)
	if screen != "":
		# captures d'écran des menus de carrière, sur une sauvegarde de test
		Career.save_path = "user://career_screens.json"
		career = Career.new()
		career.money = 5200
		career.damage = 34.0
		career.round_idx = 1
		career.points = {"player": 3, "a": 1, "b": 0}
		career.upgrades.turbo = 1
		career.save()
		career.player_name = "Nico"
		career_ui.career = career
		_show_career_hub()
		match screen:
			"shop":
				career_ui.show_shop()
			"menu":
				go_menu()
			"quick":
				go_menu()
				hud.show_quick()
			"standings":
				career_ui.show_standings()
			"board":
				career_ui.show_board()
			"name":
				career_ui.show_name()
			"present":
				start_race(career.track_index(), "career")
		return
	if auto_career > 0:
		autotest = true
		Career.save_path = "user://career_autotest.json"
		Career.delete_save()
		career = Career.new()
		start_race(career.track_index(), "career")
	elif "--autotest" in args:
		autotest = true
		start_race(idx, "duel")
	else:
		_start_intro()


# ================================================================ entrées

func _setup_input() -> void:
	# Touches physiques : W/A/S/D correspondent à Z/Q/S/D sur un clavier AZERTY.
	var keys := {
		"accelerate": [KEY_UP, KEY_W],
		"brake": [KEY_DOWN, KEY_S],
		"steer_left": [KEY_LEFT, KEY_A],
		"steer_right": [KEY_RIGHT, KEY_D],
		"boost": [KEY_SPACE, KEY_SHIFT],
		"camera": [KEY_C],
		"reset_car": [KEY_R],
		"pause": [KEY_ESCAPE, KEY_P],
		"mute": [KEY_M],
	}
	var pads := {
		"accelerate": [JOY_BUTTON_A],
		"brake": [JOY_BUTTON_B],
		"boost": [JOY_BUTTON_X],
		"camera": [JOY_BUTTON_Y],
		"reset_car": [JOY_BUTTON_BACK],
		"pause": [JOY_BUTTON_START],
	}
	var axes := {
		"accelerate": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
		"brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
		"steer_left": [JOY_AXIS_LEFT_X, -1.0],
		"steer_right": [JOY_AXIS_LEFT_X, 1.0],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		for b in pads.get(action, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(action, jb)
		if axes.has(action):
			var jm := InputEventJoypadMotion.new()
			jm.axis = axes[action][0]
			jm.axis_value = axes[action][1]
			InputMap.action_add_event(action, jm)


func _unhandled_input(event: InputEvent) -> void:
	if state == State.INTRO:
		if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
			if intro_phase == 0:
				_intro_title_scene()
			elif intro_t > 0.6:
				_end_intro()
			get_viewport().set_input_as_handled()
		return
	if state == State.MENU or state == State.CAREER:
		return
	if state == State.PRESENT:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("accelerate"):
			state = State.COUNTDOWN
			hud.show_present(false)
			hud.show_race_hud(true, cars.size() > 1)
			cam_snap = true
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pause"):
			_on_leave_race()
		return
	if event.is_action_pressed("pause") and state != State.DONE:
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	if event.is_action_pressed("camera"):
		cam_mode = (cam_mode + 1) % 2
		cam_snap = true
	elif event.is_action_pressed("reset_car") and state == State.RACE and player and not player.fallen and not player.wrecked:
		player.place_at(player.hint, 0.0)
		cam_snap = true
	elif event.is_action_pressed("mute"):
		muted = not muted
		for c in cars:
			c.muted = muted


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.show_pause(on, mode == "career")


## Bouton « Retour au menu » / « Abandonner » de la pause et des résultats.
func _on_leave_race() -> void:
	if mode == "practice":
		_show_career_hub()
		return
	if mode == "career" and state in [State.PRESENT, State.COUNTDOWN, State.RACE]:
		get_tree().paused = false
		hud.show_pause(false)
		abandoned = true
		_end_race()
	else:
		go_menu()


# ================================================================ monde

func _build_world(idx: int) -> void:
	if world:
		world.queue_free()
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	player = null
	cars.clear()
	drivers.clear()
	var d: Dictionary = TrackDefs.all()[idx]
	var e: Dictionary = d.env

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := PanoramaSkyMaterial.new()
	psm.panorama = PixelArt.sky(e.sky_top, e.sky_hor, e.ground_b, 3 + idx)
	psm.filter = false
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.ambient_light_sky_contribution = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = e.fog
	env.fog_density = 0.0006
	env.fog_aerial_perspective = 0.3
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = e.sun
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	var sd: Vector3 = (e.sun_dir as Vector3).normalized()
	sun.transform = Transform3D(Basis.looking_at(-sd, Vector3.UP), Vector3.ZERO)
	world.add_child(sun)

	track = Track.new()
	if test_bump > 0.0:
		track.BUMP_SPEED = test_bump
	if test_loop > 0.0:
		track.LOOP_ENTRY_SPEED = test_loop
	world.add_child(track)
	track.build(d)
	var cx := 0.0
	var cz := 0.0
	var radius := 0.0
	for i in track.N:
		cx += track.px[i]
		cz += track.pz[i]
	cx /= track.N
	cz /= track.N
	for i in track.N:
		radius = maxf(radius, Vector2(track.px[i] - cx, track.pz[i] - cz).length())
	track_center = Vector3(cx, 0, cz)

	# sol : herbe en pixels et grandes parcelles
	var gm := PixelArt.ground_material(e.ground_a, e.ground_b)
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	var ground := MeshInstance3D.new()
	ground.mesh = pm
	ground.material_override = gm
	ground.position = track_center
	world.add_child(ground)

	# montagnes à l'horizon
	var rock := PixelArt.rock_material(e.rock)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + idx
	for k in 44:
		var a := rng.randf() * TAU
		var dist := radius + 600.0 + rng.randf() * 700.0
		var r := 80.0 + rng.randf() * 160.0
		var h := 60.0 + rng.randf() * 200.0
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 5 + k % 3
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = rock
		mi.position = track_center + Vector3(cos(a) * dist, h * 0.5 - 2.0, sin(a) * dist)
		mi.rotation.y = rng.randf() * 3.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)

	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 4000.0
	world.add_child(camera)
	camera.current = true


func _make_car(color: Color, is_player: bool, name_: String, id := "") -> Car:
	var c := Car.new()
	world.add_child(c)
	c.setup(track, color, is_player, name_)
	c.id = id
	c.muted = muted or autotest
	if is_player:
		c.hit.connect(_on_player_hit)
	if autotest:
		c.hit.connect(func(x: float): print("  choc %s %.1f à %.3f du tour, %d km/h" % [c.display_name, x, float(c.hint) / track.N, int(c.vF * 3.6)]))
		c.fell.connect(func(): print("  chute %s à l'indice %d (%.3f du tour), %d km/h, boucle=%d" % [c.display_name, c.hint, float(c.hint) / track.N, int(c.vF * 3.6), track.loopzone[c.hint]]))
	cars.append(c)
	return c


func start_race(idx: int, mode_: String) -> void:
	get_tree().paused = false
	track_idx = idx
	mode = mode_
	_build_world(idx)
	var grid := track.N - 12
	if mode == "career":
		for id in career.participants():
			var c: Car
			if id == "player":
				c = _make_car(PLAYER_COLOR, true, career.player_name, id)
				c.apply_upgrades(career.upgrades)
				c.damage = career.damage
				player = c
			else:
				var r := career.rival(id)
				c = _make_car(Color(String(r.color)), false, String(r.name), id)
				var lvl := career.rival_upgrade_level()
				c.apply_upgrades({"engine": lvl, "turbo": lvl, "suspension": lvl, "tires": lvl, "chassis": lvl})
				drivers[c] = AIDriver.from_profile(r)
	else:
		player = _make_car(PLAYER_COLOR, true, "Vous", "player")
		if mode == "duel":
			var r := _make_car(Color("d8432f"), false, "Adversaire", "a")
			drivers[r] = AIDriver.from_profile({"skill": SKILLS[hud.difficulty], "boost": 25.0})
	# grille : toutes les voitures de front
	var n := cars.size()
	for k in n:
		var u := 0.0 if n == 1 else lerpf(-1.0, 1.0, float(k) / (n - 1)) * track.half * (0.45 if n == 2 else 0.55)
		cars[k].place_at(grid, u, false)
		cars[k].progress = -12
	if autotest:
		drivers[player] = AIDriver.from_profile({"skill": 0.9, "boost": 25.0})
	bump_pairs.clear()
	abandoned = false
	state = State.COUNTDOWN if autotest else State.PRESENT
	countdown = 0.0 if autotest else 3.999
	present_angle = 0.0
	last_count = -1
	prev_laps = 0
	prev_fallen = false
	cam_snap = true
	test_t = 0.0
	test_next = 0.0
	hud.hide_menus()
	career_ui.hide_all()
	hud.show_race_hud(autotest, n > 1)
	hud.message("", "", 0.0)
	if not autotest:
		hud.show_present(true, track.def.name)


func go_menu() -> void:
	get_tree().paused = false
	state = State.MENU
	career_ui.hide_all()
	_build_world(track_idx)
	hud.show_race_hud(false)
	hud.show_pause(false)
	hud.show_results(false)
	hud.set_tracks(TrackDefs.all(), records)
	hud.show_main()


## « Carrière » dans le menu principal : continuer ou nouvelle carrière.
func _on_career_menu() -> void:
	hud.hide_menus()
	if Career.has_save():
		var c := Career.load_saved()
		career_ui.show_entry("%s, division %d" % [c.player_name, c.division])
	else:
		career_ui.show_name()


func open_career(new_game: bool, name_ := "") -> void:
	if new_game:
		Career.delete_save()
		career = Career.new()
		career.player_name = name_
		career.save()
	else:
		career = Career.load_saved()
	career_ui.career = career
	_show_career_hub()


func _show_career_hub() -> void:
	get_tree().paused = false
	state = State.CAREER
	hud.hide_menus()
	hud.show_race_hud(false)
	if track_idx != career.track_index() or track == null or player != null:
		track_idx = career.track_index()
		_build_world(track_idx)
	career_ui.show_div_menu()


func _preview_track(idx: int) -> void:
	if state == State.MENU and idx != track_idx:
		track_idx = idx
		_build_world(idx)


# ================================================================ simulation

func _physics_process(dt: float) -> void:
	if get_tree().paused or player == null or state in [State.INTRO, State.MENU, State.CAREER, State.PRESENT]:
		return
	var racing := state == State.RACE
	for c in cars:
		c.controllable = racing and not c.finished
	if player.controllable and not drivers.has(player):
		player.in_throttle = Input.get_action_strength("accelerate")
		player.in_brake = Input.get_action_strength("brake")
		player.in_steer = Input.get_axis("steer_left", "steer_right")
		player.in_boost = Input.is_action_pressed("boost")
	for c in drivers:
		if (c as Car).controllable:
			(drivers[c] as AIDriver).update(c, cars, dt)
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			_car_collision(cars[i], cars[j], i * 8 + j)
	for c in cars:
		c.step(dt)
		c.logic(dt, racing)
	if racing:
		_race_events()


func _race_events() -> void:
	if player.laps_done != prev_laps:
		prev_laps = player.laps_done
		if not (mode in ["free", "practice"]) and player.laps_done < LAPS:
			var big := "DERNIER TOUR" if player.laps_done == LAPS - 1 else "TOUR %d / %d" % [player.laps_done + 1, LAPS]
			hud.message(big, Hud.fmt(player.last_lap) + "  ·  turbo +40", 2.2)
		elif mode in ["free", "practice"]:
			var rec := player.best_lap == player.last_lap
			hud.message("RECORD DU TOUR" if rec else "TOUR %d" % player.laps_done, Hud.fmt(player.last_lap) + "  ·  turbo +40", 2.2)
			_save_record(player.last_lap)
	if player.fallen and not prev_fallen:
		hud.message("SORTIE DE PISTE", "La grue vous remet en piste…", 1.8)
	prev_fallen = player.fallen

	if mode in ["free", "practice"]:
		if player.wrecked:
			_end_race()
		return
	for c in cars:
		if not c.finished and c.laps_done >= LAPS:
			c.finished = true
			if c != player and not player.finished:
				hud.message("%s a franchi l'arrivée" % c.display_name, "", 1.5)
	var all_out := true
	for c in cars:
		if not (c.finished or c.wrecked):
			all_out = false
	if player.finished or player.wrecked or all_out:
		_end_race()


func _end_race() -> void:
	state = State.DONE
	hud.show_race_hud(false)
	if player.best_lap > 0.0:
		_save_record(player.best_lap)
	if mode == "career":
		_end_career_race()
		return
	var title: String
	var body: String
	var win := false
	if player.wrecked:
		title = "ÉPAVE"
		body = "Votre châssis a cédé. Moins de gros atterrissages la prochaine fois !"
	elif mode == "duel":
		var rival: Car = cars[1]
		win = rival.wrecked or not rival.finished
		title = "VICTOIRE" if win else "DÉFAITE"
		body = "Votre temps : %s   ·   meilleur tour %s" % [Hud.fmt(player.race_time), Hud.fmt(player.best_lap)]
		if rival.finished:
			body += "\nAdversaire : %s" % Hud.fmt(rival.race_time)
		elif rival.wrecked:
			body += "\nL'adversaire a fini en épave."
		else:
			var m := (player.total_progress() - rival.total_progress()) * track.ds
			body += "\nAdversaire à %d m de l'arrivée." % int(m)
	else:
		title = "FIN DE SÉANCE"
		body = "Meilleur tour %s" % Hud.fmt(player.best_lap)
	body += "\nChâssis : %d %% de dégâts" % int(player.damage)
	if autotest:
		print("RESULTAT ", title, " | ", body.replace("\n", " | "))
		get_tree().quit()
		return
	hud.show_results(true, title, body, win)


func _end_career_race() -> void:
	var order: Array = []
	var wrecked: Array = []
	for c in Hud.race_order(cars):
		order.append(car_id(c))
		if c.wrecked:
			wrecked.append(car_id(c))
	if abandoned:
		order.erase("player")
		order.append("player")
		if not ("player" in wrecked):
			wrecked.append("player")
	var best_id := ""
	var best := INF
	for c in cars:
		if c.best_lap > 0.0 and c.best_lap < best:
			best = c.best_lap
			best_id = car_id(c)
	var res := career.record_result(order, wrecked, best_id, player.damage)
	if abandoned:
		res.headline = "ABANDON"
	if autotest:
		print("COURSE %d (div %d) %s | %s | gains %d, budget %d, dégâts %d | %s" % [auto_done + 1, career.division if res.outcome != "promoted" else career.division + 1,
			res.headline, " / ".join(PackedStringArray(res.lines)), res.earned, career.money, int(career.damage), res.season_msg])
		_autotest_next_career_race()
		return
	career_ui.show_result(res)


func car_id(c: Car) -> String:
	return c.id


func _car_collision(a: Car, b: Car, key: int) -> void:
	var was: bool = bump_pairs.get(key, false)
	# voitures arrêtées après l'arrivée ou juste replacées par la grue : traversables
	if a.fallen or b.fallen or a.finished or b.finished or a.ghost_t > 0.0 or b.ghost_t > 0.0:
		bump_pairs[key] = false
		return
	var sa := a.capsule()
	var sb := b.capsule()
	var cp := _closest_seg_seg(sa[0], sa[1], sb[0], sb[1])
	var d: Vector3 = cp[0] - cp[1]
	var dist := d.length()
	var min_d := Car.COLL_R * 2.0
	if dist >= min_d or dist < 1e-4:
		bump_pairs[key] = false
		return
	var n := d / dist
	var pen := min_d - dist
	var pa: Vector3 = cp[0] - n * Car.COLL_R
	var pb: Vector3 = cp[1] + n * Car.COLL_R
	var va := a.vel + a.w.cross(pa - a.pos)
	var vb := b.vel + b.w.cross(pb - b.pos)
	var vrel := (va - vb).dot(n)
	var f := maxf(0.0, 120000.0 * pen - 9000.0 * vrel)
	a.add_force(n * f, pa)
	b.add_force(-n * f, pb)
	if not was and vrel < -6.0:
		a._report((-vrel - 6.0) * 2.0)
		b._report((-vrel - 6.0) * 2.0)
	bump_pairs[key] = true


static func _closest_seg_seg(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> Array:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var c := d1.dot(r)
	var b := d1.dot(d2)
	var denom := a * e - b * b
	var s := 0.0
	if denom > 1e-6:
		s = clampf((b * f - c * e) / denom, 0.0, 1.0)
	var t := (b * s + f) / e
	if t < 0.0:
		t = 0.0
		s = clampf(-c / a, 0.0, 1.0)
	elif t > 1.0:
		t = 1.0
		s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * t]


# ================================================================ image par image

func _process(dt: float) -> void:
	if state == State.INTRO:
		_intro_process(dt)
		return
	if state == State.MENU or state == State.CAREER:
		_menu_camera(dt)
		if menu_shot != "":
			menu_t += dt
			if menu_t > 0.15:
				get_viewport().get_texture().get_image().save_png(menu_shot)
				get_tree().quit()
		return
	if player == null:
		return
	if state == State.COUNTDOWN and not get_tree().paused:
		countdown -= dt
		var n := int(ceil(countdown))
		if n != last_count and n > 0:
			last_count = n
			var sub: String = track.def.name
			if mode == "career":
				sub = "Division %d  ·  %s  ·  %s" % [career.division, career.round_label(), track.def.name]
			hud.message(str(n), sub, 1.0)
		if countdown <= 0.0:
			state = State.RACE
			hud.message("PARTEZ !", "", 1.0)
	for c in cars:
		c.update_visual(dt)
	if state == State.PRESENT:
		_present_camera(dt)
		if menu_shot != "":
			menu_t += dt
			if menu_t > 0.15:
				get_viewport().get_texture().get_image().save_png(menu_shot)
				get_tree().quit()
		return
	_update_camera(dt)
	if state != State.DONE:
		hud.update_race(player, 0 if mode in ["free", "practice"] else LAPS, cars, dt)
	if autotest and state != State.DONE:
		_autotest_log(dt)


func _update_camera(dt: float) -> void:
	var c := player
	var fw := c.q * Vector3(0, 0, -1)
	if cam_mode == 0:
		camera.fov = 66.0 + minf(14.0, absf(c.vF) * 0.16)
		camera.global_transform = Transform3D(Basis(c.q), c.pos + c.q * COCKPIT)
	else:
		camera.fov = 68.0
		# dans un looping, la caméra suit le repère de la voiture (elle passe à l'envers avec elle)
		var in_loop := track.loopzone[c.hint] == 1 and not c.fallen
		var target_up := (c.q * Vector3.UP) if in_loop else Vector3.UP
		cam_up = target_up if cam_snap else cam_up.lerp(target_up, 1.0 - exp(-dt * 5.0)).normalized()
		var hf := fw if in_loop else Vector3(fw.x, 0, fw.z)
		if hf.length_squared() > 0.05 and not c.fallen:
			cam_heading = cam_heading.lerp(hf.normalized(), 1.0 if cam_snap else 1.0 - exp(-dt * 4.0)).normalized()
		var desired := c.pos - cam_heading * 8.5 + cam_up * 3.2
		if cam_snap:
			camera.global_position = desired
		else:
			camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-dt * 7.0))
		var look := c.pos + cam_heading * 5.0 + cam_up * 0.8
		if not camera.global_position.is_equal_approx(look):
			camera.look_at(look, cam_up)
	cam_snap = false


## Vue d'ensemble du circuit avant le départ ; gauche/droite pour tourner autour.
func _present_camera(dt: float) -> void:
	present_angle += (Input.get_axis("steer_left", "steer_right") * 1.2 + 0.05) * dt
	var r := 230.0
	camera.fov = 55.0
	camera.global_position = track_center + Vector3(cos(present_angle) * r, 110.0, sin(present_angle) * r)
	camera.look_at(track_center + Vector3(0, 6, 0), Vector3.UP)


func _menu_camera(dt: float) -> void:
	if camera == null or track == null:
		return
	menu_angle += dt * 0.08
	var r := 260.0
	camera.fov = 60.0
	camera.global_position = track_center + Vector3(cos(menu_angle) * r, 90.0, sin(menu_angle) * r)
	camera.look_at(track_center + Vector3(0, 8, 0), Vector3.UP)


func _on_player_hit(amount: float) -> void:
	if muted:
		return
	thump_player.volume_db = linear_to_db(0.3 + 0.7 * minf(1.0, amount / 12.0))
	thump_player.play()


func _make_thump() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.25)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lpv := 0.0
	for i in n:
		var s := randf_range(-1.0, 1.0) * pow(1.0 - float(i) / n, 2.0)
		lpv += (s - lpv) * 0.07
		data.encode_s16(i * 2, int(clampf(lpv * 5.0, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


# ================================================================ records

func _load_records() -> void:
	var cf := ConfigFile.new()
	if cf.load(RECORDS_PATH) == OK:
		for k in (cf.get_section_keys("best_lap") if cf.has_section("best_lap") else PackedStringArray()):
			records[k] = cf.get_value("best_lap", k)


func _save_record(t: float) -> void:
	if t <= 0.0 or autotest:
		return
	var name_: String = track.def.name
	if records.has(name_) and float(records[name_]) <= t:
		return
	records[name_] = t
	var cf := ConfigFile.new()
	for k in records:
		cf.set_value("best_lap", k, records[k])
	cf.save(RECORDS_PATH)


# ================================================================ tests automatiques

func _autotest_log(dt: float) -> void:
	test_t += dt
	if test_t >= test_next:
		test_next += 20.0
		var line := "t=%3ds" % int(test_t)
		for c in cars:
			line += " | %s tours=%d prog=%d v=%dkm/h dmg=%d%s%s" % [c.display_name, c.laps_done, c.progress, int(c.vF * 3.6), int(c.damage),
				" CHUTE" if c.fallen else "", " FINI" if c.finished else ""]
		print(line)
	if not test_shots.is_empty() and test_t >= test_shots[0]:
		var at: float = test_shots.pop_front()
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/shot_%d.png" % [test_out, int(at)])
		player.in_boost = true
		if test_shots.is_empty():
			get_tree().quit()
	if test_t > 600.0:
		print("RESULTAT délai dépassé")
		get_tree().quit()


## Carrière automatique : le joueur est piloté par l'IA ; entre deux courses on répare
## au-delà de 40 % de dégâts, puis on achète l'amélioration la moins chère.
func _autotest_next_career_race() -> void:
	auto_done += 1
	if auto_done >= auto_career:
		print("FIN carrière auto : division %d, saison %d, budget %d, améliorations %s" % [career.division, career.season, career.money, str(career.upgrades)])
		Career.delete_save()
		get_tree().quit()
		return
	career.emergency_patch()
	if career.damage > 40.0:
		career.repair(career.damage)
		if career.damage > 40.0:
			career.repair(25.0)
	var cheapest := ""
	for k in Career.UPGRADE_ORDER:
		var p := career.next_price(k)
		if p > 0 and p <= career.money - 600 and (cheapest == "" or p < career.next_price(cheapest)):
			cheapest = k
	if cheapest != "":
		career.buy(cheapest)
		print("  achat : %s niveau %d" % [Career.UPGRADES[cheapest].name, career.upgrades[cheapest]])
	start_race.call_deferred(career.track_index(), "career")


# ================================================================ introduction

var intro: CanvasLayer
var intro_bg: ColorRect
var intro_logo: TextureRect
var intro_title: Label
var intro_press: Label
var intro_phase := 0
var intro_t := 0.0
var intro_path := []          # [indice de départ, indice d'arrivée, indice caméra]


## Écran PaPycat puis écran titre « HARD STUNT ».
func _start_intro() -> void:
	state = State.INTRO
	intro_phase = 0
	intro_t = 0.0
	intro = CanvasLayer.new()
	intro.layer = 3
	add_child(intro)
	var root := Control.new()
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_bg = ColorRect.new()
	intro_bg.color = Color("12151e")
	root.add_child(intro_bg)
	intro_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_logo = TextureRect.new()
	intro_logo.texture = load("res://assets/papycat.png")
	intro_logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	intro_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	intro_logo.modulate.a = 0.0
	root.add_child(intro_logo)
	intro_logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.anchor_right = 1.0
	top.offset_top = 10
	intro_title = UiKit.title(top, "HARD STUNT", 32, UiKit.AMBER)
	intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_title.add_theme_constant_override("outline_size", 3)
	intro_title.add_theme_constant_override("shadow_offset_y", 3)
	intro_title.visible = false
	intro_press = UiKit.label(root, "APPUYEZ SUR UNE TOUCHE", 8, UiKit.WHITE, true)
	intro_press.add_theme_color_override("font_outline_color", UiKit.DARK)
	intro_press.add_theme_constant_override("outline_size", 2)
	intro_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_press.anchor_left = 0.0
	intro_press.anchor_right = 1.0
	intro_press.anchor_top = 1.0
	intro_press.anchor_bottom = 1.0
	intro_press.offset_top = -16
	intro_press.visible = false


func _intro_title_scene() -> void:
	intro_phase = 1
	intro_t = 0.0
	intro_bg.visible = false
	intro_logo.visible = false
	track_idx = 0
	_build_world(0)
	var g: Array = track.gap_ranges[0]
	intro_path = [int(g[0]) - 120, int(g[1]) + 24, int(g[1]) + 31]
	var a := _make_car(PLAYER_COLOR, false, "A")
	var b := _make_car(Color("d8432f"), false, "B")
	for c in [a, b]:
		c.boosting = true
		c.drive = 1.0
		c.vF = 45.0
		for k in 4:
			c.w_vlong[k] = 45.0


func _intro_process(dt: float) -> void:
	intro_t += dt
	if intro_phase == 0:
		var a := clampf(intro_t / 0.5, 0.0, 1.0) * clampf((2.8 - intro_t) / 0.5, 0.0, 1.0)
		intro_logo.modulate.a = a
		if menu_shot.ends_with("splash.png") and intro_t > 1.4:
			get_viewport().get_texture().get_image().save_png(menu_shot)
			get_tree().quit()
		if intro_t > 2.9:
			_intro_title_scene()
		return
	# caméra au ras de la piste, juste après le saut, tournée vers le tremplin
	var ic: int = intro_path[2]
	var cam_pos := track.point(ic, 0.0) + track.NR[ic] * 1.0
	camera.fov = 58.0
	camera.global_position = cam_pos
	camera.look_at(track.point(int(intro_path[0]) + 40, 0.0) + Vector3(0, 9.0, 0), Vector3.UP)
	# les deux buggies sautent vers l'écran et ralentissent jusqu'à s'y figer
	var lanes := [-1.25, 1.45]
	var delays := [0.0, 0.22]
	for k in cars.size():
		var c: Car = cars[k]
		var p := clampf((intro_t - delays[k]) / 2.3, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		var fi := lerpf(float(intro_path[0]), float(intro_path[1]) - k * 3.0, e)
		var i := int(fi)
		var lift_t := smoothstep(float(intro_path[1]) - 70.0, float(intro_path[1]), fi)
		var bob := sin(intro_t * 3.0 + k) * 0.08 * p
		c.pos = track.point(i, lanes[k]) + track.NR[i] * (0.9 + lift_t * 0.75 + bob)
		var basis := Basis(track.R[i], track.NR[i], -track.T[i])
		basis = basis * Basis(Vector3.RIGHT, 0.22 * lift_t) * Basis(Vector3.BACK, (0.12 if k == 0 else -0.12) * lift_t)
		c.q = basis.get_rotation_quaternion()
		for w in 4:
			c.w_dist[w] = Car.REST + Car.RAD - 0.12 * (1.0 - lift_t)
			c.w_vlong[w] = 45.0 * (1.0 - e) + 8.0
		c.steer = 0.0
		c.update_visual(dt)
	var show := intro_t > 2.0
	if show and not intro_title.visible:
		intro_title.visible = true
		intro_title.pivot_offset = intro_title.size * 0.5
	if intro_title.visible:
		var s := maxf(1.0, 2.2 - (intro_t - 2.0) * 6.0)
		intro_title.scale = Vector2(s, s)
	intro_press.visible = intro_t > 2.6 and fmod(intro_t, 1.0) < 0.65
	if menu_shot != "" and intro_t > 3.2:
		get_viewport().get_texture().get_image().save_png(menu_shot)
		get_tree().quit()


func _end_intro() -> void:
	intro.queue_free()
	intro = null
	go_menu()
