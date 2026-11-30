class_name TrackDefs
extends RefCounted
## Définition des circuits.
## ctrl   : points de passage (x, z) en mètres, boucle fermée (spline Catmull-Rom centripète)
## keys   : profil de hauteur [fraction du tour, hauteur en m], interpolé linéairement puis lissé
## bumps  : [début, fin, nombre de bosses, amplitude en m]
## gaps   : [début, fin] en fraction du tour : trous à franchir en sautant
## half   : demi-largeur de la piste
## loops  : [position en fraction du tour, rayon en m] : loopings, à placer sur une ligne droite
##          plate (environ 150 m de plat avant et après)


static func all() -> Array:
	return [tremplin(), grand_huit(), montagnes(), belvedere(), la_boucle()]


static func tremplin() -> Dictionary:
	return {
		"name": "Le Tremplin",
		"desc": "Une grande boucle pour se mettre en jambes : un saut sur la ligne droite, deux séries de bosses et une descente rapide.",
		"half": 5.0,
		"ctrl": [Vector2(0, -200), Vector2(0, 0), Vector2(0, 150), Vector2(60, 230), Vector2(160, 230), Vector2(220, 150),
			Vector2(220, 50), Vector2(150, 0), Vector2(150, -100), Vector2(200, -180), Vector2(140, -260), Vector2(40, -260)],
		"keys": [[0.0, 8.0], [0.07, 8.0], [0.13, 11.0], [0.155, 15.5], [0.172, 12.2], [0.2, 11.0], [0.26, 9.0], [0.40, 9.0],
			[0.47, 17.0], [0.60, 17.0], [0.66, 7.0], [0.86, 7.0], [0.92, 10.0], [0.96, 8.0], [1.0, 8.0]],
		"bumps": [[0.30, 0.40, 5, 1.8], [0.74, 0.84, 6, 2.2], [0.52, 0.58, 2, 0.9]],
		"gaps": [[0.155, 0.172]],
		"env": {
			"sky_top": Color("3d6aa3"), "sky_hor": Color("f0c79c"), "fog": Color("d9c2a6"),
			"ground_a": Color("6f8a45"), "ground_b": Color("62793c"), "sun": Color("fff0d8"),
			"sun_dir": Vector3(-0.45, 1.0, 0.35), "rock": Color("8b8a78"),
		},
	}


static func grand_huit() -> Dictionary:
	# Huit couché : la piste se croise elle-même, une branche passe en pont au-dessus de l'autre.
	var pts: Array = []
	for k in 20:
		var t := TAU * k / 20.0
		pts.append(Vector2(200.0 * cos(t), 62.0 * sin(2.0 * t)))
	return {
		"name": "Le Grand Huit",
		"desc": "Un huit rapide qui passe sous son propre pont. Saut en descente juste après le pont, grosses collines à la fin.",
		"half": 5.0,
		"ctrl": pts,
		"keys": [[0.0, 9.0], [0.1, 14.0], [0.25, 20.0], [0.29, 19.0], [0.32, 19.6], [0.335, 16.0], [0.42, 10.0],
			[0.5, 9.0], [0.6, 7.0], [0.75, 5.0], [0.82, 6.0], [0.95, 8.0], [1.0, 9.0]],
		"bumps": [[0.55, 0.68, 4, 1.6], [0.84, 0.96, 3, 2.6]],
		"gaps": [[0.32, 0.335]],
		"env": {
			"sky_top": Color("2f74c8"), "sky_hor": Color("bcd9f0"), "fog": Color("c4d6e2"),
			"ground_a": Color("8f9b52"), "ground_b": Color("7f8a47"), "sun": Color("ffffff"),
			"sun_dir": Vector3(0.3, 1.0, -0.5), "rock": Color("9b8f80"),
		},
	}


static func montagnes() -> Dictionary:
	return {
		"name": "Les Montagnes Russes",
		"desc": "Piste plus étroite, montées raides et chutes vertigineuses. Le saut en marche descendante tombe au milieu de la grande ligne droite.",
		"half": 4.0,
		"ctrl": [Vector2(0, -220), Vector2(0, 120), Vector2(50, 190), Vector2(130, 170), Vector2(160, 100), Vector2(230, 70),
			Vector2(290, 130), Vector2(340, 80), Vector2(330, -150), Vector2(260, -230), Vector2(180, -180),
			Vector2(110, -250), Vector2(40, -280)],
		"keys": [[0.0, 8.0], [0.04, 8.0], [0.09, 20.0], [0.13, 22.0], [0.19, 9.0], [0.22, 8.0], [0.28, 14.0], [0.33, 8.0],
			[0.39, 16.0], [0.45, 10.0], [0.52, 12.0], [0.56, 20.0], [0.6, 22.0], [0.612, 17.0], [0.665, 9.0], [0.75, 9.0],
			[0.85, 15.0], [0.92, 10.0], [1.0, 8.0]],
		"bumps": [[0.70, 0.80, 5, 1.6]],
		"gaps": [[0.6, 0.612]],
		"env": {
			"sky_top": Color("3b2f6b"), "sky_hor": Color("f08a5d"), "fog": Color("c98a7a"),
			"ground_a": Color("6a7a4a"), "ground_b": Color("5c6b40"), "sun": Color("ffc9a0"),
			"sun_dir": Vector3(0.8, 0.45, 0.2), "rock": Color("6e5a66"),
		},
	}


static func belvedere() -> Dictionary:
	return {
		"name": "Le Belvédère",
		"desc": "Le circuit des débutants : piste large, pentes douces, un petit saut et quelques bosses sages.",
		"half": 5.5,
		"ctrl": [Vector2(0, -150), Vector2(0, 80), Vector2(60, 170), Vector2(170, 170), Vector2(230, 90), Vector2(200, 0),
			Vector2(140, -30), Vector2(150, -120), Vector2(100, -190), Vector2(30, -210)],
		"keys": [[0.0, 7.0], [0.1, 7.0], [0.16, 9.5], [0.168, 8.5], [0.25, 8.0], [0.35, 12.0], [0.5, 12.0], [0.6, 8.0], [1.0, 7.0]],
		"bumps": [[0.68, 0.76, 3, 1.0]],
		"gaps": [[0.16, 0.168]],
		"env": {
			"sky_top": Color("4f86c6"), "sky_hor": Color("e8dcc0"), "fog": Color("dcd3bd"),
			"ground_a": Color("7c9a4e"), "ground_b": Color("6d8945"), "sun": Color("fff6e6"),
			"sun_dir": Vector3(-0.3, 1.0, -0.6), "rock": Color("a09684"),
		},
	}


static func la_boucle() -> Dictionary:
	return {
		"name": "La Boucle",
		"desc": "Un looping au milieu de la ligne droite : arrivez entre 95 et 115 km/h. Trop lent, on retombe ; trop vite, on talonne. Ensuite, un saut et des collines.",
		"half": 5.0,
		"ctrl": [Vector2(0, -250), Vector2(0, 150), Vector2(50, 240), Vector2(150, 250), Vector2(230, 180), Vector2(240, 60),
			Vector2(200, -60), Vector2(220, -180), Vector2(160, -280), Vector2(60, -300)],
		"keys": [[0.0, 8.0], [0.27, 8.0], [0.35, 14.0], [0.45, 10.0], [0.57, 14.0], [0.615, 16.5], [0.628, 13.5],
			[0.7, 10.0], [0.92, 8.0], [1.0, 8.0]],
		"bumps": [[0.75, 0.85, 4, 1.4]],
		"gaps": [[0.615, 0.628]],
		"loops": [[0.15, 7.0]],
		"env": {
			"sky_top": Color("24507e"), "sky_hor": Color("9fc4c9"), "fog": Color("a9c3c4"),
			"ground_a": Color("5f7f4a"), "ground_b": Color("537043"), "sun": Color("f4f0e0"),
			"sun_dir": Vector3(0.5, 1.0, 0.4), "rock": Color("7d8578"),
		},
	}
