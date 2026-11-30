class_name AIDriver
extends RefCounted
## Pilote géré par l'ordinateur : suit un profil de vitesse précalculé (courbure, crêtes, bosses,
## sauts), vise un point devant lui (poursuite pure) et se décale pour dépasser.
## Son caractère (prudent, casse-cou…) se règle avec les paramètres ci-dessous.

const WHEELBASE := 2.55

var skill := 0.92          # fraction du profil de vitesse visée
var bump_factor := 1.0     # > 1 : passe les bosses plus vite que la vitesse sûre (risque de casse)
var boost_reserve := 25.0  # n'utilise le turbo qu'au-dessus de cette réserve
var wobble := 0.0          # amplitude (m) d'une trajectoire moins propre
var lane := 0.0            # décalage latéral courant (m)
var t := 0.0
var phase := 0.0


static func from_profile(p: Dictionary) -> AIDriver:
	var a := AIDriver.new()
	a.skill = p.get("skill", 0.92)
	a.bump_factor = p.get("bump", 1.0)
	a.boost_reserve = p.get("boost", 25.0)
	a.wobble = p.get("wobble", 0.0)
	a.phase = randf() * TAU
	return a


## others : les autres voitures en piste.
func update(car: Car, others: Array, dt: float) -> void:
	var tr := car.track
	var i := car.hint
	var v := car.vF
	t += dt

	# vitesse cible avec un petit regard vers l'avant
	var look := int(clampf(absf(v) * 0.35 / tr.ds, 1.0, 40.0))
	var j0 := (i + 2) % tr.N
	var j1 := (i + look) % tr.N
	var target_v := minf(_target(tr, j0), _target(tr, j1)) * skill

	# dépassement : la voiture la plus proche devant, si elle est sur notre trajectoire
	var lane_target := sin(t * 0.37 + phase) * wobble
	var best_gap := 1_000_000
	for o in others:
		var other := o as Car
		if other == car or other.fallen or other.finished:
			continue
		var gap_ahead := other.total_progress() - car.total_progress()
		if gap_ahead > -4 and gap_ahead < 40 and gap_ahead < best_gap and absf(other.track_u - car.track_u) < 2.4:
			best_gap = gap_ahead
			var side := -1.0 if other.track_u > 0.0 else 1.0
			lane_target = side * (tr.half - 1.7)
	lane = move_toward(lane, clampf(lane_target, -(tr.half - 1.5), tr.half - 1.5), 1.6 * dt)

	# poursuite pure vers un point devant sur la trajectoire
	var ld := 6.0 + absf(v) * 0.45
	var j := (i + int(ld / tr.ds)) % tr.N
	if tr.loopzone[i] == 1 or tr.loopzone[j] == 1:
		lane = 0.0                       # dans le looping : bien au centre
	var tgt := tr.point(j, lane)
	var fw := car.q * Vector3(0, 0, -1)
	var rt := car.q * Vector3(1, 0, 0)
	var d := tgt - car.pos
	var lx := d.dot(rt)
	var lz := d.dot(fw)
	var alpha := atan2(lx, lz)
	var steer_angle := atan(2.0 * WHEELBASE * sin(alpha) / maxf(ld, 1.0))
	var max_steer := 0.55 / (1.0 + absf(v) / 16.0)
	car.in_steer = clampf(steer_angle / max_steer, -1.0, 1.0)

	# gaz / frein
	if v < target_v - 0.5:
		car.in_throttle = 1.0
		car.in_brake = 0.0
	elif v > target_v + 3.0:
		car.in_throttle = 0.0
		car.in_brake = 1.0
	elif v > target_v + 1.0:
		car.in_throttle = 0.0
		car.in_brake = 0.0
	else:
		car.in_throttle = 0.35
		car.in_brake = 0.0
	car.in_boost = v < target_v - 8.0 and car.boost > boost_reserve and absf(alpha) < 0.12 and car.grounded >= 3


func _target(tr: Track, k: int) -> float:
	if tr.bumpzone[k] == 1:
		return tr.vmax[k] * bump_factor
	return tr.vmax[k]
