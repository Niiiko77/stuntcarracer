# Hard Stunt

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

## Carrière

- **4 divisions de 3 pilotes** : vous et deux adversaires, l'un prudent et l'autre casse-cou. On commence en division 4.
- **Une saison = 4 courses** : 3 courses à trois (points 3 / 1 / 0, épave = 0), puis une **finale en duel** entre les deux premiers.
- Le 3e de la saison est éliminé et descend de division. Le vainqueur de la finale monte. Gagner la finale de division 1, c'est être champion.
- **Argent** : chaque course rapporte selon la place (plus en division haute), avec un bonus pour le meilleur tour.
- **Les dégâts restent d'une course à l'autre.** Entre deux courses, l'atelier permet de réparer ou d'acheter des améliorations (3 niveaux chacune) : moteur, réservoir turbo, suspensions, pneus, châssis renforcé.
- Une voiture en épave ne peut pas courir ; si le budget ne suffit pas, le mécanicien la rafistole gratuitement à 80 % de dégâts.
- Abandonner une course depuis la pause compte comme une dernière place sans points.
- La carrière est sauvegardée automatiquement dans `user://career.json`.

Les réglages (adversaires, prix, effets des améliorations, circuits de chaque division) sont regroupés en haut de `scripts/career.gd`.

## Règles de course

- 3 tours, départ arrêté après un compte à rebours.
- Le turbo a une réserve limitée, rechargée de 40 % à chaque tour.
- Les atterrissages brutaux et les chocs abîment le châssis. À 100 %, la voiture est une épave.
- Une chute fait intervenir la grue, qui replace la voiture sur la piste (+6 % de dégâts). Pendant 2 secondes, elle ne peut pas être percutée.
- Les records du tour sont enregistrés dans `user://records.cfg`.

## Circuits

- **Le Tremplin** : boucle d'environ 1,3 km, saut sur la ligne droite, deux séries de bosses.
- **Le Grand Huit** : huit couché avec un pont, saut en descente juste après le pont.
- **Les Montagnes Russes** : piste étroite, fortes pentes, saut en marche descendante.
- **Le Belvédère** : le circuit des débutants, large et doux, avec un petit saut.
- **La Boucle** : un looping en goutte d'eau de 22 m de haut sur la ligne droite. Il faut arriver entre 95 et 115 km/h environ et rester sur l'accélérateur ; trop lent, on décroche, trop vite, on talonne.

Pour ajouter un circuit, il suffit d'ajouter une fonction dans `scripts/track_defs.gd` et de la référencer dans `all()`. Un looping s'ajoute avec la clé `loops` (position dans le tour, rayon au sommet), sur une ligne droite plate d'au moins 150 m de part et d'autre.

## Graphismes

- Au lancement : l'écran **PaPycat** (`assets/papycat.png`), puis l'écran titre **HARD STUNT** où deux buggies sautent vers le joueur. Une touche passe chaque écran.
- Décor en pixel art généré par code (`scripts/pixel_art.gd`) : grain d'asphalte, herbe et parcelles de champs, pylônes en treillis, ciel tramé avec nuages, montagnes rayées et enneigées.
- Icônes 16×16 de l'atelier (clé, moteur, réservoir turbo, ressort, pneu, châssis), dessinées dans le même fichier.

- Le jeu est rendu en **400×225 pixels**, puis agrandi sans lissage par un facteur entier (×4 par défaut, fenêtre 1600×900). En plein écran, la zone de jeu s'élargit pour remplir l'écran.
- Un filtre ramène l'image 3D à une **palette de 39 couleurs** avec un tramage ordonné, pour un rendu « 16 bits ».
- Police pixel : [Silkscreen](https://github.com/googlefonts/silkscreen), sous licence SIL OFL (voir `fonts/OFL.txt`).
- La palette, le thème et les briques d'interface sont dans `scripts/ui_kit.gd`.

## Voiture et tableau de bord

- Muscle car des années 70 (style générique, aucun modèle réel) : long capot, ligne fastback, chromes, phares ronds, jantes à 5 branches, gros compresseur avec écope sur le capot, échappements latéraux. En turbo, les flammes sortent de l'écope et des échappements.
- Vue cockpit depuis la place du conducteur (à gauche) : montant de pare-brise, tableau de bord, volant, compresseur droit devant.
- Tableau de bord de course sans cadres : textes détourés, vitesse en gros chiffres, jauges segmentées (le châssis passe du vert au rouge en se vidant).

## Menus

- **Menu principal** : 1. Carrière, 2. Course rapide, 3. Quitter.
- **Carrière** : continuer ou commencer une nouvelle carrière (avec saisie du nom), puis le **menu de division** : course suivante, essais sur ce circuit, classement de la saison, tableau des divisions, atelier.
- Avant chaque course, **présentation du circuit** vu de haut (gauche/droite pour tourner autour, Entrée pour partir).

## Organisation du code

| Fichier | Rôle |
|---|---|
| `scripts/main.gd` | Menus, construction du monde, déroulé des courses, collisions entre voitures, caméra |
| `scripts/career.gd` | Règles de la carrière : divisions, points, argent, améliorations, sauvegarde |
| `scripts/career_ui.gd` | Écrans de la carrière : menu de division, classement, divisions, atelier, résultats |
| `scripts/ui_kit.gd` | Charte pixel : palette, police, thème, cadres, filtre de palette |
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

`--track` vaut 0 à 4. Le terminal affiche les chocs, les chutes et le résultat.

Une carrière jouée automatiquement (le joueur est piloté par l'ordinateur), sur une sauvegarde de test séparée :

```bash
godot --headless --path . --fixed-fps 240 -- --autocareer=8
```

## Exporter un exécutable Windows

Dans Godot : Projet › Exporter › Ajouter… › Windows Desktop, télécharger les modèles d'export si Godot le demande, puis « Exporter le projet ».
