class_name Career
extends RefCounted
## Mode carrière : 4 divisions de 3 pilotes, saisons de 4 courses (3 courses à trois puis une
## finale en duel), argent, réparations, améliorations et sauvegarde.
##
## Saison : courses 1 à 3 à trois pilotes, points 3 / 1 / 0 (épave = 0).
## Après la course 3, les deux premiers vont en finale, le troisième descend de division.
## Finale (course 4) : le vainqueur monte de division, le perdant reste.

static var save_path := "user://career.json"
const SAVE_VERSION := 1
const POINTS := [3, 1, 0]
const START_MONEY := 1500
const REPAIR_PER_PCT := 20
const PATCH_DAMAGE := 80.0         # réparation de fortune gratuite si on ne peut pas payer

## Circuits de chaque saison, dans l'ordre ; le 4e accueille la finale.
## Indices dans TrackDefs.all(). À répartir sur 8 circuits quand ils existeront.
const DIV_TRACKS := {
	4: [3, 0, 1, 2],
	3: [0, 3, 2, 4],
	2: [1, 4, 2, 0],
	1: [4, 2, 1, 0],
}
const PRIZE_MULT := {4: 1.0, 3: 1.5, 2: 2.0, 1: 3.0}
const RACE_PRIZE := [1200, 700, 300]
const FINAL_PRIZE := [3000, 1200]
const BEST_LAP_BONUS := 250

## Adversaires : deux par division, chacun avec un caractère.
## skill : fraction du profil de vitesse visée ; bump : >1 passe les bosses plus vite (risqué) ;
## boost : réserve minimale avant d'utiliser le turbo (bas = en abuse) ; wobble : trajectoire moins propre (m).
const RIVALS := {
	4: [
		{"name": "Gaston Lebrun", "color": "c9a227", "style": "prudent", "skill": 0.79, "bump": 1.0, "boost": 45.0, "wobble": 0.9},
		{"name": "Mila Ferrand", "color": "3fae5a", "style": "casse-cou", "skill": 0.81, "bump": 1.25, "boost": 10.0, "wobble": 1.3},
	],
	3: [
		{"name": "Hector Vial", "color": "8e5bd0", "style": "prudent", "skill": 0.87, "bump": 1.0, "boost": 35.0, "wobble": 0.6},
		{"name": "Inès Morel", "color": "e0752d", "style": "casse-cou", "skill": 0.89, "bump": 1.3, "boost": 10.0, "wobble": 0.9},
	],
	2: [
		{"name": "Bruno Kessler", "color": "7d8794", "style": "prudent", "skill": 0.92, "bump": 1.0, "boost": 30.0, "wobble": 0.4},
		{"name": "Sacha Dubreuil", "color": "d6458f", "style": "casse-cou", "skill": 0.94, "bump": 1.25, "boost": 8.0, "wobble": 0.6},
	],
	1: [
		{"name": "Victor Andrade", "color": "f2f2f2", "style": "prudent", "skill": 0.96, "bump": 1.0, "boost": 25.0, "wobble": 0.2},
		{"name": "Rosa Lindqvist", "color": "18b5b0", "style": "casse-cou", "skill": 0.985, "bump": 1.2, "boost": 5.0, "wobble": 0.3},
	],
}

## Améliorations : 3 niveaux au-delà de l'origine. effect[niveau] s'applique à la voiture.
const UPGRADES := {
	"engine": {"name": "Moteur", "desc": "Plus de puissance et de vitesse de pointe.", "price": [2000, 4000, 7000], "effect": [1.0, 1.08, 1.16, 1.25]},
	"turbo": {"name": "Réservoir turbo", "desc": "Plus de turbo par course.", "price": [1200, 2500, 4500], "effect": [1.0, 1.35, 1.7, 2.1]},
	"suspension": {"name": "Suspensions", "desc": "Encaissent mieux les atterrissages avant de talonner.", "price": [1500, 3000, 5500], "effect": [0.0, 0.8, 1.6, 2.4]},
	"tires": {"name": "Pneus", "desc": "Plus d'adhérence en virage.", "price": [1500, 3000, 5000], "effect": [1.0, 1.05, 1.10, 1.15]},
	"chassis": {"name": "Châssis renforcé", "desc": "Moins de dégâts à chaque choc.", "price": [1800, 3500, 6000], "effect": [1.0, 0.85, 0.72, 0.6]},
}
const UPGRADE_ORDER := ["engine", "turbo", "suspension", "tires", "chassis"]

var player_name := "Pilote"
var division := 4
var season := 1
var round_idx := 0                  # 0..3 ; 3 = finale
var money := START_MONEY
var damage := 0.0
var upgrades := {"engine": 0, "turbo": 0, "suspension": 0, "tires": 0, "chassis": 0}
var points := {"player": 0, "a": 0, "b": 0}
var last_rank := {"player": 0, "a": 0, "b": 0}
var finalists: Array = []
var titles := 0
var best_division := 4


# ---------------------------------------------------------------- informations

static func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func is_final() -> bool:
	return round_idx == 3


func track_index() -> int:
	return DIV_TRACKS[division][round_idx]


func rival(id: String) -> Dictionary:
	return RIVALS[division][0 if id == "a" else 1]


func pilot_name(id: String) -> String:
	return player_name if id == "player" else String(rival(id).name)


## Pilotes au départ de la prochaine course.
func participants() -> Array:
	return finalists.duplicate() if is_final() else ["player", "a", "b"]


func player_in_race() -> bool:
	return "player" in participants()


## Classement de la saison (points, puis meilleure place à la dernière course).
func standings() -> Array:
	var ids := ["player", "a", "b"]
	ids.sort_custom(func(x, y):
		if points[x] != points[y]:
			return points[x] > points[y]
		return last_rank[x] < last_rank[y])
	return ids


## Niveau d'amélioration des adversaires selon la division.
func rival_upgrade_level() -> int:
	return 4 - division


func repair_cost(pct: float) -> int:
	return int(ceil(pct)) * REPAIR_PER_PCT


func next_price(key: String) -> int:
	var lvl: int = upgrades[key]
	if lvl >= 3:
		return -1
	return UPGRADES[key].price[lvl]


func round_label() -> String:
	if is_final():
		return "Finale"
	return "Course %d / 4" % (round_idx + 1)


# ---------------------------------------------------------------- atelier

func repair(pct: float) -> bool:
	pct = minf(pct, damage)
	var cost := repair_cost(pct)
	if pct <= 0.0 or cost > money:
		return false
	money -= cost
	damage = maxf(0.0, damage - pct)
	save()
	return true


func buy(key: String) -> bool:
	var price := next_price(key)
	if price < 0 or price > money:
		return false
	money -= price
	upgrades[key] += 1
	save()
	return true


## Si la voiture est une épave et qu'on ne peut pas payer, le mécanicien la rafistole gratuitement.
func emergency_patch() -> bool:
	if damage >= 100.0 and repair_cost(damage - PATCH_DAMAGE) > money:
		damage = PATCH_DAMAGE
		save()
		return true
	return false


# ---------------------------------------------------------------- résultats

## order : identifiants dans l'ordre d'arrivée (épaves en dernier) ; wrecked : identifiants en épave.
## Renvoie un résumé pour l'écran de résultats.
func record_result(order: Array, wrecked: Array, best_lap_id: String, player_damage: float) -> Dictionary:
	var mult: float = PRIZE_MULT[division]
	var res := {"lines": [], "earned": 0, "headline": "", "season_msg": "", "outcome": ""}
	damage = player_damage
	var player_rank: int = order.find("player")
	if is_final():
		var winner: String = order[0]
		res.headline = ("VICTOIRE EN FINALE" if winner == "player" else "FINALE PERDUE") if "player" in order else ""
		if "player" in order:
			var prize: int = int(FINAL_PRIZE[player_rank] * mult) if not ("player" in wrecked) else 0
			res.earned += prize
		for k in order.size():
			res.lines.append("%d. %s%s" % [k + 1, pilot_name(order[k]), "  (épave)" if order[k] in wrecked else ""])
		if winner == "player":
			if division == 1:
				titles += 1
				res.outcome = "champion"
				res.season_msg = "CHAMPION ! Vous remportez la division 1. Nouvelle saison : défendez votre titre."
			else:
				res.outcome = "promoted"
				res.season_msg = "Vous montez en division %d !" % (division - 1)
				division -= 1
				best_division = mini(best_division, division)
		else:
			res.outcome = "stay"
			res.season_msg = "%s remporte la division. Vous restez en division %d." % [pilot_name(winner), division]
		_new_season()
	else:
		for k in order.size():
			var id: String = order[k]
			var pts: int = 0 if id in wrecked else POINTS[k]
			points[id] += pts
			last_rank[id] = k
			res.lines.append("%d. %s   +%d pt%s%s" % [k + 1, pilot_name(id), pts, "s" if pts > 1 else "", "  (épave)" if id in wrecked else ""])
		if not ("player" in wrecked):
			res.earned += int(RACE_PRIZE[player_rank] * mult)
		res.headline = "ÉPAVE" if "player" in wrecked else ["1re PLACE", "2e PLACE", "3e PLACE"][player_rank]
		round_idx += 1
		if round_idx == 3:
			var st := standings()
			finalists = [st[0], st[1]]
			if "player" in finalists:
				var other: String = st[0] if st[1] == "player" else st[1]
				res.outcome = "finalist"
				res.season_msg = "Qualifié pour la finale contre %s !" % pilot_name(other)
			else:
				res.outcome = "eliminated"
				if division < 4:
					res.season_msg = "Éliminé : 3e de la saison, vous descendez en division %d." % (division + 1)
					division += 1
				else:
					res.season_msg = "Éliminé : 3e de la saison. Nouvelle saison en division 4."
				_new_season()
	if best_lap_id == "player":
		var bonus := int(BEST_LAP_BONUS * mult)
		res.earned += bonus
		res.lines.append("Meilleur tour de la course : +%d €" % bonus)
	money += res.earned
	save()
	return res


func _new_season() -> void:
	season += 1
	round_idx = 0
	points = {"player": 0, "a": 0, "b": 0}
	last_rank = {"player": 0, "a": 0, "b": 0}
	finalists = []


# ---------------------------------------------------------------- sauvegarde

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "name": player_name, "division": division, "season": season, "round": round_idx,
		"money": money, "damage": damage, "upgrades": upgrades, "points": points,
		"last_rank": last_rank, "finalists": finalists, "titles": titles, "best_division": best_division,
	}


func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict(), "  "))


static func load_saved() -> Career:
	var c := Career.new()
	if not has_save():
		return c
	var txt := FileAccess.get_file_as_string(save_path)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return c
	c.player_name = String(d.get("name", "Pilote"))
	c.division = int(d.get("division", 4))
	c.season = int(d.get("season", 1))
	c.round_idx = int(d.get("round", 0))
	c.money = int(d.get("money", START_MONEY))
	c.damage = float(d.get("damage", 0.0))
	c.titles = int(d.get("titles", 0))
	c.best_division = int(d.get("best_division", c.division))
	for k in c.upgrades:
		c.upgrades[k] = int(d.get("upgrades", {}).get(k, 0))
	for k in c.points:
		c.points[k] = int(d.get("points", {}).get(k, 0))
		c.last_rank[k] = int(d.get("last_rank", {}).get(k, 0))
	c.finalists = Array(d.get("finalists", []))
	return c


static func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
