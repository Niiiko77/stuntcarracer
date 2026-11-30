class_name Car
extends Node3D
## Buggy à moteur V8 avant : corps rigide intégré à la main, 4 roues à suspension
## indépendante, adhérence limitée (cercle de frottement), dégâts, turbo et grue de dépannage.

signal hit(amount: float)
signal fell

const M := 1100.0
const G := 9.81
const IX := 1817.0
const IY := 2150.0
const IZ := 600.0
const REST := 0.55
const RAD := 0.36
const K := 26000.0
const CDAMP := 2600.0
const MU := 1.45
const CS := 10000.0
const ENGINE_P := 250000.0
const BOOST_P := 430000.0
const MAXF := 14500.0
const BRAKE := 18000.0
const DRAG := 0.62
const DOWNFORCE := 1.1
const ANG_DAMP := 0.4
const BOOST_USE := 18.0
const MAX_HIT := 35.0        # dégâts maximum d'un seul choc
const COLL_R := 0.95       # rayon de la capsule de collision voiture/voiture
const COLL_HALF := 1.5     # demi-longueur de la capsule

var track: Track
var display_name := "Voiture"
var is_player := false
var id := ""

# améliorations (1.0 / 0.0 = voiture d'origine)
var power_mul := 1.0
var tank_mul := 1.0
var susp_bonus := 0.0
var grip_mul := 1.0
var damage_mul := 1.0

# état physique
var pos := Vector3()
var vel := Vector3()
var q := Quaternion()
var w := Vector3()
var hint := 0
var steer := 0.0
var vF := 0.0
var grounded := 0
var drive := 0.0
var boosting := false
var hit_cd := 0.0
var ext_f := Vector3()
var ext_t := Vector3()

# commandes (remplies par le joueur ou l'IA)
var in_throttle := 0.0
var in_brake := 0.0
var in_steer := 0.0
var in_boost := false
var controllable := false

# course
var damage := 0.0
var boost := 100.0
var fallen := false
var fall_t := 0.0
var flip_t := 0.0
var wrecked := false
var finished := false
var progress := 0          # échantillons parcourus depuis la ligne, dans le tour en cours
var laps_done := 0
var lap_time := 0.0
var last_lap := -1.0
var best_lap := -1.0
var race_time := 0.0
var track_u := 0.0
var ghost_t := 0.0          # après une remise en piste : pas de collision avec les autres

var wheel_loc: Array[Vector3] = [Vector3(-0.85, -0.1, -1.25), Vector3(0.85, -0.1, -1.25), Vector3(-0.85, -0.1, 1.3), Vector3(0.85, -0.1, 1.3)]
var wheel_front: Array[bool] = [true, true, false, false]
var w_prev: Array[float] = [0.0, 0.0, 0.0, 0.0]
var w_contact: Array[bool] = [false, false, false, false]
var w_bott: Array[bool] = [false, false, false, false]
var w_dist: Array[float] = [REST + RAD, REST + RAD, REST + RAD, REST + RAD]
var w_vlong: Array[float] = [0.0, 0.0, 0.0, 0.0]
var w_spin: Array[float] = [0.0, 0.0, 0.0, 0.0]
var corners: Array[Vector3] = []
var corner_hit: Array[bool] = []

# visuel
var wheel_nodes: Array[Node3D] = []
var engine_node: Node3D
var steering_spin: Node3D
var flames: Array[Node3D] = []
var flame_light: OmniLight3D
var pop_t := 0.0
var prev_drive := 0.0

# son
var audio_player: Node
var playback: AudioStreamGeneratorPlayback
var ph1 := 0.0
var ph2 := 0.0
var lp := 0.0
var mix_rate := 22050.0
var muted := false


## Applique les niveaux d'amélioration (0 à 3) définis dans Career.UPGRADES.
func apply_upgrades(levels: Dictionary) -> void:
	var U := Career.UPGRADES
	power_mul = U.engine.effect[int(levels.get("engine", 0))]
	tank_mul = U.turbo.effect[int(levels.get("turbo", 0))]
	susp_bonus = U.suspension.effect[int(levels.get("suspension", 0))]
	grip_mul = U.tires.effect[int(levels.get("tires", 0))]
	damage_mul = U.chassis.effect[int(levels.get("chassis", 0))]


func setup(t: Track, color: Color, player: bool, name_: String) -> void:
	track = t
	is_player = player
	display_name = name_
	for sx in [-0.95, 0.95]:
		for sy in [-0.25, 0.65]:
			for sz in [-2.15, 2.1]:
				corners.append(Vector3(sx, sy, sz))
				corner_hit.append(false)
	_build_visual(color)
	_setup_audio()


# ================================================================ physique

func add_force(f: Vector3, p: Vector3) -> void:
	ext_f += f
	ext_t += (p - pos).cross(f)


func _report(x: float) -> void:
	if fallen or wrecked or x <= 0.0:
		return
	x *= damage_mul
	damage = minf(100.0, damage + x)
	hit.emit(x)
	if damage >= 100.0:
		wrecked = true


func step(dt: float) -> void:
	var F := Vector3(0.0, -G * M, 0.0) + ext_f
	var T := ext_t
	ext_f = Vector3.ZERO
	ext_t = Vector3.ZERO
	var fw := q * Vector3(0, 0, -1)
	var up := q * Vector3.UP
	vF = vel.dot(fw)

	# direction : braquage maximal réduit avec la vitesse
	var max_steer := 0.55 / (1.0 + absf(vF) / 16.0)
	var target := clampf(in_steer, -1.0, 1.0) * max_steer if controllable else 0.0
	var rate := 4.0 if target == 0.0 else 2.6
	steer += clampf(target - steer, -rate * dt, rate * dt)

	var drv := 0.0
	var brake := 0.0
	var hold := false
	if controllable and not fallen and not wrecked:
		if in_throttle > 0.05:
			drv = in_throttle
		if in_brake > 0.05:
			if vF > 0.8:
				brake = in_brake
			elif in_throttle <= 0.05:
				drv = -0.45 * in_brake
		if drv == 0.0 and brake == 0.0 and absf(vF) < 0.6:
			hold = true
	elif not fallen:
		brake = 0.4 if wrecked or finished else 0.0
		hold = true
	drive = drv
	boosting = controllable and in_boost and drv > 0.0 and boost > 0.0 and not wrecked
	if boosting:
		boost = maxf(0.0, boost - BOOST_USE / tank_mul * dt)
	var P := (BOOST_P if boosting else ENGINE_P) * power_mul
	var fdrive := drv * minf(MAXF * sqrt(power_mul) * (1.25 if boosting else 1.0), P / maxf(absf(vF), 4.0))

	var ground_count := 0
	var impact := 0.0
	for k in 4:
		var A: Vector3 = q * wheel_loc[k] + pos
		track.contact(A, hint)
		var n := track.q_n
		var upn := up.dot(n)
		var t := 1e9
		if upn > 0.25:
			t = track.q_d / upn
		if t < REST + RAD and t > -0.4:
			ground_count += 1
			var comp := REST + RAD - t
			var cv := (comp - w_prev[k]) / dt if w_contact[k] else 0.0
			var fs := K * comp + CDAMP * cv
			var lim := REST * 0.92
			if comp > lim:
				fs += K * 10.0 * (comp - lim)
				if not w_bott[k] and cv > 4.5 + susp_bonus:
					impact = maxf(impact, (cv - 4.5 - susp_bonus) * 4.0)
				w_bott[k] = true
			else:
				w_bott[k] = false
			fs = maxf(fs, 0.0)
			w_prev[k] = comp
			w_contact[k] = true
			w_dist[k] = t
			var cp := A - up * t
			var vp := vel + w.cross(cp - pos)
			var fd := (fw - n * fw.dot(n)).normalized()
			var sd := fd.cross(n)
			if wheel_front[k] and steer != 0.0:
				fd = fd * cos(steer) + sd * sin(steer)
				sd = fd.cross(n)
			var vl := vp.dot(fd)
			var vs := vp.dot(sd)
			w_vlong[k] = vl
			var load := fs * maxf(upn, 0.0)
			var flat := -vs * CS
			var flong := fdrive * (0.2 if wheel_front[k] else 0.3)
			flong -= clampf(vl * 4000.0, -BRAKE / 4.0, BRAKE / 4.0) * brake
			if hold:
				flong -= clampf(vl * 4000.0, -3500.0, 3500.0)
			flong -= vl * 20.0
			var mx := MU * grip_mul * load
			var tot := sqrt(flat * flat + flong * flong)
			if tot > mx and tot > 0.0:
				var s := mx / tot
				flat *= s
				flong *= s
			var f := up * fs + fd * flong + sd * flat
			F += f
			T += (A - pos).cross(f)
		else:
			w_contact[k] = false
			w_prev[k] = 0.0
			w_bott[k] = false
			w_dist[k] = REST + RAD
			w_vlong[k] *= 0.995

	# caisse contre le sol ou le tablier
	for k in corners.size():
		var A: Vector3 = q * corners[k] + pos
		track.contact(A, hint)
		var pen := -track.q_d
		if pen > 0.0 and pen < 1.5:
			var n := track.q_n
			var vp := vel + w.cross(A - pos)
			var vn := vp.dot(n)
			var fn := maxf(0.0, 90000.0 * pen - 7000.0 * vn)
			var vt_vec := vp - n * vn
			var vt := vt_vec.length()
			var ft := minf(0.7 * fn, vt * 5000.0)
			var f := n * fn
			if vt > 1e-4:
				f -= vt_vec * (ft / vt)
			if not corner_hit[k] and vn < -4.5 - susp_bonus * 0.5:
				impact = maxf(impact, (-vn - 4.5 - susp_bonus * 0.5) * 3.5)
			corner_hit[k] = true
			F += f
			T += (A - pos).cross(f)
		else:
			corner_hit[k] = false

	hit_cd = maxf(0.0, hit_cd - dt)
	if impact > 0.0 and hit_cd <= 0.0:
		_report(minf(impact, MAX_HIT))
		hit_cd = 0.3

	var sp := vel.length()
	F -= vel * (DRAG * sp)
	if ground_count >= 2:
		F -= up * (DOWNFORCE * vF * vF)

	vel += F * (dt / M)
	pos += vel * dt
	var qi := q.inverse()
	var tb := qi * T
	var wb := qi * w
	wb += Vector3(tb.x / IX, tb.y / IY, tb.z / IZ) * dt
	w = (q * wb) * (1.0 - ANG_DAMP * dt)
	var dq := Quaternion(w.x * dt * 0.5, w.y * dt * 0.5, w.z * dt * 0.5, 0.0) * q
	q = Quaternion(q.x + dq.x, q.y + dq.y, q.z + dq.z, q.w + dq.w).normalized()
	grounded = ground_count


## Logique de course après chaque pas : progression, chute, voiture retournée.
func logic(dt: float, racing: bool) -> void:
	track.surf(pos, hint)
	if absf(track.q_u) > 40.0 or absf(track.q_d) > 60.0:
		hint = track.nearest_global(pos)
		track.surf(pos, hint)
	var delta := track.q_i - hint
	if delta > track.N / 2:
		delta -= track.N
	if delta < -track.N / 2:
		delta += track.N
	hint = track.q_i
	track_u = track.q_u
	if not fallen:
		progress += delta

	ghost_t = maxf(0.0, ghost_t - dt)
	if racing and not finished and not wrecked:
		lap_time += dt
		race_time += dt
		if progress >= track.N:
			progress -= track.N
			laps_done += 1
			last_lap = lap_time
			if best_lap < 0.0 or lap_time < best_lap:
				best_lap = lap_time
			lap_time = 0.0
			boost = minf(100.0, boost + 40.0)

	if not fallen and not wrecked and track.q_d < -2.5:
		fallen = true
		fall_t = 0.0
		fell.emit()
	if fallen:
		fall_t += dt
		if fall_t > 1.8:
			fallen = false
			damage = minf(100.0, damage + 6.0)
			if damage >= 100.0:
				wrecked = true
			place_at(hint, 0.0)
	var up := q * Vector3.UP
	if not fallen and not wrecked and up.y < 0.35 and vel.length() < 2.5:
		flip_t += dt
		if flip_t > 1.5:
			flip_t = 0.0
			place_at(hint, 0.0)
	else:
		flip_t = 0.0


func place_at(i: int, u: float, safe := true) -> void:
	if safe:
		i = track.safe_index(i)
		ghost_t = 2.0
	i = posmod(i, track.N)
	pos = track.point(i, u) + Vector3(0, 1.1, 0)
	q = Quaternion(Vector3.UP, track.heading(i))
	vel = Vector3.ZERO
	w = Vector3.ZERO
	steer = 0.0
	hint = i
	for k in 4:
		w_contact[k] = false
		w_prev[k] = 0.0
		w_bott[k] = false
	for k in corner_hit.size():
		corner_hit[k] = false


func total_progress() -> int:
	return laps_done * track.N + progress


func capsule() -> Array:
	var fw := q * Vector3(0, 0, -1)
	return [pos + fw * COLL_HALF, pos - fw * COLL_HALF]


# ================================================================ visuel

func _mat(c: Color, shiny := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.35 if shiny else 0.8
	m.metallic = 0.6 if shiny else 0.0
	return m


func _box(parent: Node3D, size: Vector3, mat: Material, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = p
	parent.add_child(mi)
	return mi


func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, p: Vector3, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = p
	parent.add_child(mi)
	return mi


## Triangle orienté vers l'extérieur (Godot : faces avant dans le sens horaire).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var outv := (a + b + c) / 3.0 - center
	if (b - a).cross(c - a).dot(outv) > 0.0:
		var t := b
		b = c
		c = t
	var n := -(b - a).cross(c - a).normalized()
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Prisme : un profil latéral convexe (z, y) extrudé sur la largeur 2 × hw.
func _prism(parent: Node3D, prof: Array, hw: float, mat: Material, x0 := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c2 := Vector2.ZERO
	for p in prof:
		c2 += p
	c2 /= prof.size()
	var center := Vector3(x0, c2.y, c2.x)
	var n := prof.size()
	var P := func(k: int, side: float) -> Vector3:
		var q: Vector2 = prof[posmod(k, n)]
		return Vector3(x0 + side * hw, q.y, q.x)
	for side in [-1.0, 1.0]:
		for k in range(1, n - 1):
			_tri(st, P.call(0, side), P.call(k, side), P.call(k + 1, side), center)
	for k in n:
		var a: Vector3 = P.call(k, -1.0)
		var b: Vector3 = P.call(k + 1, -1.0)
		var c: Vector3 = P.call(k + 1, 1.0)
		var d: Vector3 = P.call(k, 1.0)
		_tri(st, a, b, c, center)
		_tri(st, a, c, d, center)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Muscle car des années 70 : long capot, ligne fastback, chromes, et un gros compresseur
## qui sort du capot. L'avant est vers -z.
func _build_visual(color: Color) -> void:
	var paint := _mat(color, true)
	paint.metallic = 0.35
	paint.roughness = 0.3
	var dark := _mat(Color("1b1e24"))
	var black := _mat(Color("0d0e14"))
	var glass := _mat(Color("2b3d52"), true)
	var chrome := _mat(Color("d9dde3"), true)
	var metal := _mat(Color("4a4f5c"))
	var lens := _mat(Color("fff6d8"))
	lens.emission_enabled = true
	lens.emission = Color("fff0b0")
	lens.emission_energy_multiplier = 0.6
	var red_lens := _mat(Color("c8322a"))
	var trim := _mat(Color("23262d"))

	# caisse : nez en coin, capot, coffre court
	_prism(self, [Vector2(-2.25, -0.36), Vector2(-2.25, 0.06), Vector2(-2.08, 0.19), Vector2(-0.45, 0.23),
		Vector2(1.95, 0.24), Vector2(2.22, 0.13), Vector2(2.22, -0.36)], 0.93, paint)
	# pavillon et vitres (fastback), puis toit peint
	_prism(self, [Vector2(-0.45, 0.22), Vector2(0.05, 0.62), Vector2(0.62, 0.62), Vector2(1.6, 0.25), Vector2(1.6, 0.22)], 0.74, glass)
	_prism(self, [Vector2(0.03, 0.6), Vector2(0.06, 0.64), Vector2(0.62, 0.64), Vector2(0.66, 0.6)], 0.75, paint)
	# bas de caisse sombre entre les roues
	_box(self, Vector3(1.84, 0.1, 1.6), trim, Vector3(0, -0.4, 0.02))
	# avant : calandre, phares ronds, pare-chocs
	_box(self, Vector3(1.0, 0.2, 0.04), black, Vector3(0, -0.06, -2.26))
	for k in 3:
		_box(self, Vector3(0.98, 0.015, 0.05), chrome, Vector3(0, -0.13 + k * 0.07, -2.27))
	for s in [-1.0, 1.0]:
		var ring := _cyl(self, 0.12, 0.12, 0.05, chrome, Vector3(0.68 * s, -0.05, -2.25), 12)
		ring.rotation.x = PI / 2.0
		var l := _cyl(self, 0.09, 0.09, 0.06, lens, Vector3(0.68 * s, -0.05, -2.26), 12)
		l.rotation.x = PI / 2.0
	_box(self, Vector3(1.96, 0.08, 0.12), chrome, Vector3(0, -0.27, -2.3))
	# arrière : feux, pare-chocs, petit becquet
	for s in [-1.0, 1.0]:
		_box(self, Vector3(0.48, 0.1, 0.04), red_lens, Vector3(0.55 * s, 0.02, 2.23))
	_box(self, Vector3(1.96, 0.08, 0.12), chrome, Vector3(0, -0.27, 2.28))
	_box(self, Vector3(1.7, 0.05, 0.12), paint, Vector3(0, 0.29, 2.12))
	# rétroviseurs et échappements latéraux
	for s in [-1.0, 1.0]:
		_box(self, Vector3(0.12, 0.07, 0.1), chrome, Vector3(0.83 * s, 0.33, -0.38))
		_rod(self, Vector3(0.95 * s, -0.38, -0.7), Vector3(0.95 * s, -0.38, 0.95), 0.055, chrome)

	# habitacle (vu de la place du conducteur, à gauche)
	_box(self, Vector3(1.6, 0.06, 0.3), dark, Vector3(0, 0.25, -0.3))
	_box(self, Vector3(0.34, 0.05, 0.1), black, Vector3(-0.32, 0.3, -0.22))
	for s in [-1.0, 1.0]:
		_rod(self, Vector3(0.73 * s, 0.22, -0.45), Vector3(0.72 * s, 0.61, 0.05), 0.03, paint)
		_rod(self, Vector3(0.73 * s, 0.22, 0.72), Vector3(0.72 * s, 0.61, 0.6), 0.04, paint)
	_rod(self, Vector3(-0.72, 0.61, 0.05), Vector3(0.72, 0.61, 0.05), 0.03, paint)
	_box(self, Vector3(1.4, 0.03, 0.56), metal, Vector3(0, 0.6, 0.33))
	_box(self, Vector3(0.16, 0.05, 0.03), black, Vector3(0, 0.55, 0.07))
	var tilt := Node3D.new()
	tilt.position = Vector3(-0.32, 0.21, 0.04)
	tilt.rotation.x = -0.65
	add_child(tilt)
	steering_spin = Node3D.new()
	tilt.add_child(steering_spin)
	var ring_w := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.12
	tm.outer_radius = 0.145
	tm.rings = 18
	tm.ring_segments = 6
	ring_w.mesh = tm
	ring_w.material_override = black
	ring_w.rotation.x = PI / 2.0
	steering_spin.add_child(ring_w)
	_box(steering_spin, Vector3(0.3, 0.03, 0.02), metal, Vector3.ZERO)
	_box(steering_spin, Vector3(0.03, 0.14, 0.02), metal, Vector3(0, -0.07, 0))

	# compresseur et écope chromés, qui sortent du capot
	engine_node = Node3D.new()
	add_child(engine_node)
	var E := engine_node
	_box(E, Vector3(0.56, 0.1, 0.78), metal, Vector3(0, 0.27, -1.15))
	_box(E, Vector3(0.44, 0.24, 0.64), chrome, Vector3(0, 0.43, -1.15))
	for k in 5:
		_box(E, Vector3(0.46, 0.25, 0.025), metal, Vector3(0, 0.43, -1.4 + k * 0.125))
	_box(E, Vector3(0.12, 0.3, 0.05), black, Vector3(0.14, 0.4, -1.5))
	var pulley := _cyl(E, 0.08, 0.08, 0.06, chrome, Vector3(0.14, 0.5, -1.53), 10)
	pulley.rotation.x = PI / 2.0
	_box(E, Vector3(0.5, 0.15, 0.56), chrome, Vector3(0, 0.63, -1.12))
	_box(E, Vector3(0.42, 0.1, 0.03), black, Vector3(0, 0.63, -1.41))
	for s in [-1.0, 1.0]:
		_box(E, Vector3(0.015, 0.09, 0.03), metal, Vector3(0.1 * s, 0.63, -1.415))
	# flammes : par l'écope (vers l'avant et le haut) et par les échappements latéraux
	var flame_outer := StandardMaterial3D.new()
	flame_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_outer.albedo_color = Color(1.0, 0.42, 0.1, 0.85)
	flame_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var flame_inner := flame_outer.duplicate() as StandardMaterial3D
	flame_inner.albedo_color = Color(1.0, 0.9, 0.55, 0.95)
	var outlets := [
		[E, Vector3(-0.12, 0.63, -1.43), Vector3(0, 0.55, -1), 1.0],
		[E, Vector3(0.12, 0.63, -1.43), Vector3(0, 0.55, -1), 1.0],
		[self, Vector3(-0.95, -0.38, 0.97), Vector3(-0.25, 0.05, 1), 0.8],
		[self, Vector3(0.95, -0.38, 0.97), Vector3(0.25, 0.05, 1), 0.8],
	]
	for o in outlets:
		var pivot := Node3D.new()
		var dir: Vector3 = (o[2] as Vector3).normalized()
		pivot.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)), o[1])
		(o[0] as Node3D).add_child(pivot)
		var fl := Node3D.new()
		pivot.add_child(fl)
		var sc: float = o[3]
		var oc := _cyl(fl, 0.0, 0.08 * sc, 0.55 * sc, flame_outer, Vector3(0, 0.275 * sc, 0), 8)
		var ic := _cyl(fl, 0.0, 0.045 * sc, 0.34 * sc, flame_inner, Vector3(0, 0.17 * sc, 0), 8)
		oc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.visible = false
		flames.append(fl)
	flame_light = OmniLight3D.new()
	flame_light.light_color = Color("ff7a2a")
	flame_light.omni_range = 9.0
	flame_light.light_energy = 0.0
	flame_light.position = Vector3(0, 0.9, -1.3)
	add_child(flame_light)

	# roues : jantes chromées à 5 branches, pneus arrière plus larges
	for k in 4:
		var wn := Node3D.new()
		var width := 0.3 if wheel_front[k] else 0.4
		var tire := _cyl(wn, RAD, RAD, width, dark, Vector3.ZERO, 14)
		tire.rotation.z = PI / 2.0
		var side := -1.0 if wheel_loc[k].x < 0.0 else 1.0
		var rim := _cyl(wn, 0.22, 0.22, 0.04, chrome, Vector3(side * width * 0.5, 0, 0), 12)
		rim.rotation.z = PI / 2.0
		for sp in 5:
			var b := _box(wn, Vector3(0.03, 0.2, 0.05), metal, Vector3(side * (width * 0.5 + 0.025), 0, 0))
			b.rotation.x = TAU * sp / 5.0
			b.position += Vector3(0, cos(TAU * sp / 5.0), sin(TAU * sp / 5.0)) * 0.1
		add_child(wn)
		wheel_nodes.append(wn)
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.material_override != flame_outer and m.material_override != flame_inner:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func update_visual(dt: float) -> void:
	transform = Transform3D(Basis(q), pos)
	for k in 4:
		w_spin[k] -= w_vlong[k] * dt / RAD
		var wn := wheel_nodes[k]
		wn.position = Vector3(wheel_loc[k].x, wheel_loc[k].y - (w_dist[k] - RAD), wheel_loc[k].z)
		wn.rotation = Vector3(w_spin[k], -steer if wheel_front[k] else 0.0, 0.0)
	steering_spin.rotation.z = -steer * 2.2
	var rpm := minf(1.0, absf(vF) / 80.0)
	var jit := 0.003 + 0.006 * rpm + (0.004 if drive != 0.0 else 0.0)
	engine_node.position = Vector3(randf_range(-0.5, 0.5) * jit, randf_range(-0.5, 0.5) * jit, 0.0)
	if prev_drive > 0.0 and drive <= 0.0 and absf(vF) > 20.0:
		pop_t = 0.12
	prev_drive = drive
	pop_t = maxf(0.0, pop_t - dt)
	var fire := 1.0 if boosting else (0.5 if pop_t > 0.0 else 0.0)
	for fl in flames:
		fl.visible = fire > 0.0 and randf() > 0.12
		if fl.visible:
			var l := fire * randf_range(0.6, 1.5)
			fl.scale = Vector3(randf_range(0.8, 1.2), l, randf_range(0.8, 1.2))
	flame_light.light_energy = fire * randf_range(1.5, 3.0) if fire > 0.0 else 0.0


# ================================================================ son

func _setup_audio() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = mix_rate
	gen.buffer_length = 0.1
	if is_player:
		var p := AudioStreamPlayer.new()
		p.stream = gen
		p.volume_db = -8.0
		audio_player = p
	else:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = gen
		p3.unit_size = 8.0
		p3.max_distance = 250.0
		p3.volume_db = -2.0
		audio_player = p3
	add_child(audio_player)
	audio_player.play()
	playback = audio_player.get_stream_playback()


func _process(_dt: float) -> void:
	if playback == null:
		return
	var frames := playback.get_frames_available()
	if frames <= 0:
		return
	var v := absf(vF)
	var f := 38.0 + v * 2.1 + (12.0 if drive != 0.0 else 0.0) + (18.0 if boosting else 0.0)
	var amp := 0.0 if (muted or wrecked) else (0.18 + (0.16 if drive != 0.0 else 0.0))
	var cutoff := 350.0 + v * 16.0 + (700.0 if boosting else 0.0)
	var a := clampf(TAU * cutoff / mix_rate, 0.0, 1.0)
	var inc1 := f / mix_rate
	var inc2 := (f * 0.5 + 1.5) / mix_rate
	var buf := PackedVector2Array()
	buf.resize(frames)
	for n in frames:
		ph1 = fmod(ph1 + inc1, 1.0)
		ph2 = fmod(ph2 + inc2, 1.0)
		var s := (ph1 * 2.0 - 1.0) * 0.6 + (1.0 if ph2 < 0.5 else -1.0) * 0.4
		lp += (s - lp) * a
		var o := lp * amp
		buf[n] = Vector2(o, o)
	playback.push_buffer(buf)
