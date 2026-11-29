# Haute Voltige

Duels de buggies V8 sur des circuits suspendus, sans rambardes. Projet Godot 4.3.

## Lancer le jeu

1. Installer [Godot 4.3](https://godotengine.org/download) (version standard, pas .NET).
2. Ouvrir Godot, « Importer », choisir `project.godot`.
3. Appuyer sur F5.

Le projet n'a ni scène ni ressource à éditer à la main : circuits, voitures et interface sont générés par code.

## Commandes

| Action | Clavier (AZERTY / QWERTY) | Manette |
|---|---|---|
| Accélérer | ↑ ou Z / W | A ou gâchette droite |
| Freiner, puis reculer | ↓ ou S | B ou gâchette gauche |
| Diriger | ← → ou Q D / A D | stick gauche |
| Turbo | Espace ou Maj | X |
| Caméra cockpit / poursuite | C | Y |
| Replacer la voiture | R | Select |
| Pause | Échap ou P | Start |
| Couper le son | M | — |

Les touches lettres sont lues par position physique : Z/Q/S/D sur un clavier AZERTY correspondent à W/A/S/D en QWERTY.

## Règles

- Course en duel sur 3 tours contre l'ordinateur, départ arrêté après un compte à rebours.
- Le turbo a une réserve limitée, rechargée de 40 % à chaque tour.
- Les atterrissages brutaux et les chocs abîment le châssis. À 100 %, la voiture est une épave et la course est perdue.
- Une chute fait intervenir la grue, qui replace la voiture sur la piste (+6 % de dégâts).
- Les records du tour sont enregistrés dans `user://records.cfg`.

## Circuits

- **Le Tremplin** : boucle d'environ 1,3 km, saut sur la ligne droite, deux séries de bosses.
- **Le Grand Huit** : huit couché avec un pont, saut en descente juste après le pont.
- **Les Montagnes Russes** : piste étroite, fortes pentes, saut en marche descendante.

Pour ajouter un circuit, il suffit d'ajouter une fonction dans `scripts/track_defs.gd` et de la référencer dans `all()`.

## Organisation du code

| Fichier | Rôle |
|---|---|
| `scripts/main.gd` | Menu, construction du monde, déroulé de la course, collisions entre voitures, caméra |
| `scripts/track_defs.gd` | Données des circuits (tracé, profil de hauteur, bosses, trous, ambiance) |
| `scripts/track.gd` | Échantillonnage de la piste, requêtes de surface, profil de vitesse de l'IA, maillage |
| `scripts/car.gd` | Physique du buggy (corps rigide, suspensions, adhérence), dégâts, visuel, son du moteur |
| `scripts/ai_driver.gd` | Pilote de l'adversaire |
| `scripts/hud.gd` | Tableau de bord, menus, pause, résultats |

La physique tourne à 240 Hz (`physics/common/physics_ticks_per_second`).

## Test automatique

Une course entre deux IA, sans affichage :

```bash
godot --headless --path . --fixed-fps 240 -- --autotest --track=0
```

`--track` vaut 0, 1 ou 2. Le terminal affiche les chocs, les chutes et le résultat.

## Exporter un exécutable Windows

Dans Godot : Projet › Exporter › Ajouter… › Windows Desktop, télécharger les modèles d'export si Godot le demande, puis « Exporter le projet ».
