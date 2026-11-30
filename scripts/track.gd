class_name Track
extends Node3D
## Circuit suspendu : échantillonnage de la ligne centrale, requêtes de surface pour la physique,
## profil de vitesse pour l'IA et génération du maillage.

const THICK := 0.9          # épaisseur du tablier
const SAMPLE := 0.8         # pas d'échantillonnage visé (m)
const G := 9.81
var BUMP_SPEED := -1.0   # < 0 : calculée d'après la forme des bosses

var def: Dictionary
var N := 0
var ds := 1.0
var length := 0.0
var half := 5.0

var px := PackedFloat32Array()
var pz := PackedFloat32Array()
var tx := PackedFloat32Array()
var tz := PackedFloat32Array()
var rx := PackedFloat32Array()
var rz := PackedFloat32Array()
var H := PackedFloat32Array()
var SL := PackedFloat32Array()
var LAT := PackedFloat32Array()
var gap := PackedByteArray()
var vmax := PackedFloat32Array()
var bumpzone := PackedByteArray()   # 1 dans les séries de bosses
var gap_ranges: Array = []     # [[début, fin)] en indices

# Résultat de la dernière requête (évite d'allouer un dictionnaire à chaque appel)
var q_i := 0
var q_u := 0.0
var q_y := 0.0
var q_n := Vector3.UP
var q_on := false
var q_track := false


func build(d: Dictionary) -> void:
	def = d
	half = d.half
	_sample_centerline(d.ctrl)
	_heights(d)
	_banking()
	_speed_profile(d)
	_build_mesh()
	_build_pillars()


# ---------------------------------------------------------------- ligne centrale

static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var t0 := 0.0
	var t1 := t0 + sqrt(maxf(p0.distance_to(p1), 1e-4))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 1e-4))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 1e-4))
	var t := lerpf(t1, t2, u)
	var a1 := p0 * (t1 - t) / (t1 - t0) + p1 * (t - t0) / (t1 - t0)
	var a2 := p1 * (t2 - t) / (t2 - t1) + p2 * (t - t1) / (t2 - t1)
	var a3 := p2 * (t3 - t) / (t3 - t2) + p3 * (t - t2) / (t3 - t2)
	var b1 := a1 * (t2 - t) / (t2 - t0) + a2 * (t - t0) / (t2 - t0)
	var b2 := a2 * (t3 - t) / (t3 - t1) + a3 * (t - t1) / (t3 - t1)
	return b1 * (t2 - t) / (t2 - t1) + b2 * (t - t1) / (t2 - t1)


func _sample_centerline(ctrl: Array) -> void:
	var dense: Array[Vector2] = []
	var n := ctrl.size()
	for s in n:
		var p0: Vector2 = ctrl[posmod(s - 1, n)]
		var p1: Vector2 = ctrl[s]
		var p2: Vector2 = ctrl[(s + 1) % n]
		var p3: Vector2 = ctrl[(s + 2) % n]
		for k in 80:
			dense.append(_cr(p0, p1, p2, p3, k / 80.0))
	var dn := dense.size()
	var cum := PackedFloat32Array()
	cum.resize(dn + 1)
	cum[0] = 0.0
	var total := 0.0
	for k in dn:
		total += dense[k].distance_to(dense[(k + 1) % dn])
		cum[k + 1] = total
	length = total
	N = int(round(total / SAMPLE))
	ds = total / N
	# (les Packed*Array sont des valeurs : on redimensionne chacun explicitement)
	px.resize(N); pz.resize(N); tx.resize(N); tz.resize(N); rx.resize(N); rz.resize(N)
	H.resize(N); SL.resize(N); LAT.resize(N); vmax.resize(N)
	bumpzone.resize(N)
	gap.resize(N)
	var seg := 0
	for i in N:
		var target := i * ds
		while seg < dn - 1 and cum[seg + 1] < target:
			seg += 1
		var f := (target - cum[seg]) / maxf(cum[seg + 1] - cum[seg], 1e-6)
		var p := dense[seg].lerp(dense[(seg + 1) % dn], f)
		px[i] = p.x
		pz[i] = p.y
	for i in N:
		var a := posmod(i - 1, N)
		var b := (i + 1) % N
		var dx := px[b] - px[a]
		var dz := pz[b] - pz[a]
		var l := sqrt(dx * dx + dz * dz)
		tx[i] = dx / l
		tz[i] = dz / l
		rx[i] = -tz[i]
		rz[i] = tx[i]


func _key_height(keys: Array, f: float) -> float:
	for k in keys.size() - 1:
		var f0: float = keys[k][0]
		var h0: float = keys[k][1]
		var f1: float = keys[k + 1][0]
		var h1: float = keys[k + 1][1]
		if f >= f0 and f <= f1:
			return h0 + (h1 - h0) * (f - f0) / maxf(f1 - f0, 1e-6)
	return keys[0][1]


func _smooth(src: PackedFloat32Array, rad: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N)
	var s := 0.0
	for k in range(-rad, rad + 1):
		s += src[posmod(k, N)]
	for i in N:
		out[i] = s / (2 * rad + 1)
		s += src[(i + rad + 1) % N] - src[posmod(i - rad, N)]
	return out


func _heights(d: Dictionary) -> void:
	var raw := PackedFloat32Array()
	raw.resize(N)
	for i in N:
		var f := float(i) / N
		var h := _key_height(d.keys, f)
		for b in d.bumps:
			var a0: float = b[0]
			var a1: float = b[1]
			if f > a0 and f < a1:
				h += float(b[3]) * pow(sin(PI * float(b[2]) * (f - a0) / (a1 - a0)), 2.0)
		raw[i] = h
		gap[i] = 0
	gap_ranges.clear()
	for g in d.gaps:
		var s := int(ceil(float(g[0]) * N))
		var e := int(ceil(float(g[1]) * N))
		gap_ranges.append([s, e])
		for i in range(s, e):
			gap[posmod(i, N)] = 1
	H = _smooth(_smooth(raw, 4), 3)
	for i in N:
		SL[i] = (H[(i + 1) % N] - H[posmod(i - 1, N)]) / (2.0 * ds)


func _banking() -> void:
	var lat := PackedFloat32Array()
	lat.resize(N)
	for i in N:
		var a := posmod(i - 2, N)
		var b := (i + 2) % N
		var k := ((tx[b] - tx[a]) * rx[i] + (tz[b] - tz[a]) * rz[i]) / (4.0 * ds)
		lat[i] = -clampf(k * 9.0, -0.28, 0.28)
	LAT = _smooth(_smooth(lat, 12), 12)


func _speed_profile(d: Dictionary) -> void:
	# Vitesse maximale conseillée en chaque point, pour l'IA
	for i in N:
		var a := posmod(i - 6, N)
		var b := (i + 6) % N
		var v := _curve_speed(i)
		var kv := -(H[b] - 2.0 * H[i] + H[a]) / (36.0 * ds * ds)
		if kv > 0.0005:
			v = minf(v, sqrt(G / kv) * 1.35)
		vmax[i] = v
	# Bosses : soit on reste collé (lent), soit on les survole (rapide). Entre les deux,
	# la voiture retombe de face sur la bosse suivante : c'est la zone à éviter.
	# L'IA choisit de rester collée : vitesse à laquelle la crête ne fait pas encore décoller.
	for bmp in d.bumps:
		var a0 := int(float(bmp[0]) * N) - 10
		var a1 := int(float(bmp[1]) * N)
		var wavelength := (float(bmp[1]) - float(bmp[0])) * length / float(bmp[2])
		var kmax := 2.0 * PI * PI * float(bmp[3]) / (wavelength * wavelength)
		var vb := sqrt(G / kmax) * 0.95 if BUMP_SPEED < 0.0 else BUMP_SPEED
		for i in range(a0, a1):
			var k := posmod(i, N)
			vmax[k] = minf(vb, _curve_speed(k))
			bumpzone[k] = 1
	for _round in 2:
		for i in range(N - 1, -1, -1):
			var nxt := vmax[(i + 1) % N]
			vmax[i] = minf(vmax[i], sqrt(nxt * nxt + 2.0 * 8.0 * ds))
	for g in gap_ranges:
		for i in range(int(g[0]) - 110, int(g[1]) + 15):
			vmax[posmod(i, N)] = maxf(vmax[posmod(i, N)], 36.0)


func _curve_speed(i: int) -> float:
	var a := posmod(i - 6, N)
	var b := (i + 6) % N
	var cr := tx[a] * tz[b] - tz[a] * tx[b]
	var dt := tx[a] * tx[b] + tz[a] * tz[b]
	var k := absf(atan2(cr, dt)) / (12.0 * ds)
	return minf(95.0, sqrt(1.3 * G * (1.0 + absf(LAT[i])) / maxf(k, 1e-4)))


# ---------------------------------------------------------------- requêtes

func _d2(i: int, x: float, z: float) -> float:
	var dx := x - px[i]
	var dz := z - pz[i]
	return dx * dx + dz * dz


## Échantillon le plus proche en partant de l'indice `hint` (descente le long de la piste).
func nearest(x: float, z: float, hint: int) -> int:
	var i := posmod(hint, N)
	var d := _d2(i, x, z)
	for _guard in 600:
		var a := (i + 1) % N
		var da := _d2(a, x, z)
		if da < d:
			i = a
			d = da
			continue
		var b := (i - 1 + N) % N
		var db := _d2(b, x, z)
		if db < d:
			i = b
			d = db
			continue
		break
	return i


func nearest_global(x: float, z: float) -> int:
	var best := 0
	var bd := INF
	for i in N:
		var d := _d2(i, x, z)
		if d < bd:
			bd = d
			best = i
	return best


## Surface de la piste sous (x, z) : remplit q_i, q_u, q_y, q_n, q_on.
func surf(x: float, z: float, hint: int) -> void:
	var i := nearest(x, z, hint)
	var dx := x - px[i]
	var dz := z - pz[i]
	var a := dx * tx[i] + dz * tz[i]
	var j := (i + 1) % N if a >= 0.0 else (i - 1 + N) % N
	var f := minf(1.0, absf(a) / ds)
	var h := H[i] + (H[j] - H[i]) * f
	var sl := SL[i] + (SL[j] - SL[i]) * f
	var lat := LAT[i] + (LAT[j] - LAT[i]) * f
	var u := dx * rx[i] + dz * rz[i]
	q_i = i
	q_u = u
	q_y = h + u * lat
	q_n = Vector3(-sl * tx[i] - lat * rx[i], 1.0, -sl * tz[i] - lat * rz[i]).normalized()
	q_on = absf(u) <= half and gap[i if f < 0.5 else j] == 0


## Surface de contact : le tablier si le point est dessus, sinon le sol.
func contact(p: Vector3, hint: int) -> void:
	surf(p.x, p.z, hint)
	if q_on and p.y > q_y - 1.2:
		q_track = true
		return
	q_y = 0.0
	q_n = Vector3.UP
	q_track = false


func point(i: int, u: float, down := 0.0) -> Vector3:
	i = posmod(i, N)
	return Vector3(px[i] + rx[i] * u, H[i] + LAT[i] * u - down, pz[i] + rz[i] * u)


func heading(i: int) -> float:
	i = posmod(i, N)
	return atan2(-tx[i], -tz[i])


## Indice sûr pour replacer une voiture (jamais sur le tremplin ni au-dessus du vide).
func safe_index(i: int) -> int:
	i = posmod(i, N)
	for g in gap_ranges:
		var rel := posmod(i - int(g[0]), N)
		if rel < int(g[1]) - int(g[0]) + 6 or rel > N - 60:
			return posmod(int(g[0]) - 130, N)
	return i


# ---------------------------------------------------------------- maillage

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	# Godot considère les faces tournant dans le sens horaire comme faces avant
	for v in [a, c, b, a, d, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_a := Color("3b404b")
	var c_b := Color("454b57")
	var c_red := Color("d23b2a")
	var c_white := Color("eeeeee")
	var c_side := Color("2a2e36")
	var c_side_hi := Color("e0a12a")
	var c_bottom := Color("23262d")
	var c_black := Color("111111")
	var lanes := [-half, -half + 0.7, half - 0.7, half]
	for i in N:
		var j := i + 1
		if gap[i] == 1 or gap[j % N] == 1:
			continue
		for l in 3:
			var u0: float = lanes[l]
			var u1: float = lanes[l + 1]
			if l == 1 and i < 3:
				var cells := 8
				var w := (u1 - u0) / cells
				for k in cells:
					var cc := c_black if (k + i) % 2 == 1 else c_white
					_quad(st, point(i, u0 + k * w), point(i, u0 + (k + 1) * w), point(j, u0 + (k + 1) * w), point(j, u0 + k * w), cc)
				continue
			var col: Color
			if l == 1:
				col = c_a if (i / 8) % 2 == 1 else c_b
			else:
				col = c_red if (i / 3) % 2 == 1 else c_white
			_quad(st, point(i, u0), point(i, u1), point(j, u1), point(j, u0), col)
		var sc := c_side_hi if (i / 10) % 2 == 1 else c_side
		_quad(st, point(i, half), point(i, half, THICK), point(j, half, THICK), point(j, half), sc)
		_quad(st, point(i, -half), point(j, -half), point(j, -half, THICK), point(i, -half, THICK), sc)
		_quad(st, point(i, half, THICK), point(i, -half, THICK), point(j, -half, THICK), point(j, half, THICK), c_bottom)
	for g in gap_ranges:
		for i in [int(g[0]) - 1, int(g[1])]:
			_quad(st, point(i, -half), point(i, half), point(i, half, THICK), point(i, -half, THICK), c_side_hi)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _build_pillars() -> void:
	var list: Array[Vector3] = []
	for i in range(0, N, 14):
		if gap[i] == 1 or gap[(i + 4) % N] == 1 or gap[posmod(i - 4, N)] == 1:
			continue
		for s in [-1.0, 1.0]:
			var p := point(i, s * (half - 1.2), THICK)
			# pas de pilier planté sur une autre portion de piste (passage en pont)
			var blocked := false
			for k in range(0, N, 2):
				var di := absi(k - i)
				if mini(di, N - di) < 60:
					continue
				if _d2(k, p.x, p.z) < pow(half + 1.5, 2.0):
					blocked = true
					break
			if not blocked:
				list.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 1.0, 0.8)
	mm.mesh = box
	mm.instance_count = list.size()
	for k in list.size():
		var p := list[k]
		var t := Transform3D(Basis().scaled(Vector3(1.0, p.y, 1.0)), Vector3(p.x, p.y * 0.5, p.z))
		mm.set_instance_transform(k, t)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8d8f96")
	mmi.material_override = mat
	add_child(mmi)
