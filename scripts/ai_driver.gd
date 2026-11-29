class_name AIDriver
extends RefCounted
## Pilote de l'adversaire : suit un profil de vitesse précalculé (courbure, crêtes, bosses, sauts),
## vise un point devant lui (poursuite pure) et se décale pour dépasser.

const WHEELBASE := 2.55

var skill := 0.92          # fraction du profil de vitesse visée
var lane := 0.0            # décalage latéral visé (m)
var lane_target := 0.0


func update(car: Car, opponent: Car, dt: float) -> void:
	var t := car.track
	var i := car.hint
	var v := car.vF

	# vitesse cible : petit regard vers l'avant pour anticiper
	var look := int(clampf(absf(v) * 0.35 / t.ds, 1.0, 40.0))
	var target_v := minf(t.vmax[(i + 2) % t.N], t.vmax[(i + look) % t.N]) * skill

	# dépassement : si l'adversaire est juste devant dans la même trajectoire, on change de côté
	lane_target = 0.0
	if opponent != null and not opponent.fallen:
		var gap_ahead := opponent.total_progress() - car.total_progress()
		if gap_ahead > -4 and gap_ahead < 40 and absf(opponent.track_u - car.track_u) < 2.4:
			var side := -1.0 if opponent.track_u > 0.0 else 1.0
			lane_target = side * (t.half - 1.7)
	lane = move_toward(lane, lane_target, 1.6 * dt)

	# poursuite pure vers un point devant sur la trajectoire
	var ld := 6.0 + absf(v) * 0.45
	var j := (i + int(ld / t.ds)) % t.N
	var tgt := Vector2(t.px[j] + t.rx[j] * lane, t.pz[j] + t.rz[j] * lane)
	var fw := car.q * Vector3(0, 0, -1)
	var rt := car.q * Vector3(1, 0, 0)
	var d := tgt - Vector2(car.pos.x, car.pos.z)
	var lx := d.dot(Vector2(rt.x, rt.z))
	var lz := d.dot(Vector2(fw.x, fw.z))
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
	car.in_boost = v < target_v - 8.0 and car.boost > 25.0 and absf(alpha) < 0.12 and car.grounded >= 3
