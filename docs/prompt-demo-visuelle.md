# Prompt — Vitrine visuelle de Walker Z

*Version relue par quatre regards : direction artistique et lumière, animation de personnages, ingénierie Godot, réalisation de démo. Les faits techniques cités ont été vérifiés en les exécutant dans le conteneur (Godot 4.7, rendu logiciel). Tout ce qui suit le trait est le prompt à envoyer.*

---

Je veux une démonstration de ce que tu sais faire de plus beau sur Walker Z : décor, personnages, animation. Je veux être impressionné au premier lancement.

## Le contexte

Walker Z est mon jeu de survie coopératif à la première personne (Godot 4.7, rendu Forward+, tout en GDScript). Le prototype est jouable mais laid : le décor, les joueurs et le zombie sont des blocs de couleur unie sous un ciel bleu, posés sur une dalle plate, et tout est construit par le code (`scripts/world.gd`, `scripts/zombie.gd`, `scripts/player.gd`). Lis ces fichiers et `docs/etude-design.md` avant de commencer. L'étude fixe la direction : un « réalisme sobre » fait de lieux ordinaires, de lumière grise et de couleurs ternes, où le rouge est réservé au sang et au danger.

Cette démonstration ne fait pas avancer le jeu. Elle me montre le plafond : jusqu'où l'image peut monter avec ce que tu produis toi-même. Je la jugerai à l'œil, sur mon PC Windows, sans rien connaître à la technique.

## Ce que je verrai

Un double-clic sur un lanceur (comme `Jouer.bat` aujourd'hui) ouvre directement une visite guidée, sans menu. Elle commence sur ton meilleur plan, dure 60 à 90 secondes, puis boucle. Les touches utiles sont affichées discrètement : passer en marche libre à la première personne, changer de lumière, changer de qualité.

Le sujet est celui du prototype, pour que la différence vienne uniquement de la qualité de fabrication : une maison et son intérieur, un bout de rue, une voiture, un zombie, un survivant avec sa batte, quelques objets à ramasser. Un seul tableau d'une trentaine de mètres, travaillé jusqu'au détail, vaut mieux qu'un quartier traité à moitié. Comme cadre, prends la proposition A de l'étude : une vallée de moyenne montagne, fin d'automne. Ce choix n'est pas arrêté, c'est une hypothèse pour la démonstration.

Pendant la visite, les personnages jouent une courte scène enchaînée, pas une galerie de poses : le zombie erre, repère le survivant, le poursuit, reçoit un coup de batte et tombe. La caméra de la visite est à hauteur d'œil, avec un champ plus serré qu'en jeu et des mouvements lents.

Trois lumières sur le même lieu, parce que c'est la lumière qui fait le ton. Le crépuscule dans la brume est l'image vedette et ouvre la visite. Le jour gris et la nuit à la lampe torche sont des variantes.

**C'est réussi quand cinq images de la visite pourraient passer pour celles d'un jeu indépendant publié.** S'il faut couper, coupe dans cet ordre : la nuit, l'intérieur, la voiture (mets-la au second plan ou sous une bâche), la marche libre. Ne coupe jamais le plan d'ouverture ni la scène des personnages.

## Le décor et la lumière

Godot fournit le brouillard volumétrique, la lumière rebondie et l'occlusion ambiante, et l'étude dit déjà quoi régler. Les réglages ne suffisent pas ; voici ce qui fait la différence entre une démo technique et une belle image.

- **L'image avant le détail.** Valide d'abord les volumes en gris sous les trois lumières. Chaque plan de la visite doit se lire en petite vignette et en niveaux de gris : des masses claires, moyennes et sombres bien séparées, un point focal, des silhouettes détachées sur le ciel ou la brume.
- **Sobre ne veut pas dire fade.** « Gris et terne » pris à la lettre donne une bouillie de gris moyens. Chaque plan a un point de contraste : une fenêtre éclairée, du bitume mouillé qui reflète, un soleil bas dans la brume. Une source chaude est permise ; l'orange n'est pas le rouge réservé. Chaque lumière a sa propre exposition, et la nuit garde un remplissage bleu très faible pour que les silhouettes restent lisibles.
- **Un lieu, pas une maquette.** Autour du tableau, des plans de profondeur peu coûteux : talus et haie, lisière d'arbres, crêtes qui s'effacent dans la brume. Le sol n'est jamais plat : dévers de la route, fossé, bordure, flaques.
- **La végétation de fin d'automne** : feuillus nus aux branches générées, résineux sombres au loin, herbe jaunie, feuilles mortes en amas contre les murs. Pas de cônes verts.
- **Une vraie maison.** Maison de moyenne montagne française : crépi sur soubassement de pierre, toit pentu avec débord, volets, cheminée, fenêtres, cotes réelles (une porte fait environ 0,90 × 2,05 m, un mur 30 cm d'épaisseur). Des murs épais évitent aussi que la lumière rebondie fuie à travers les parois.
- **Des matières, pas du bruit.** Les motifs structurés (tuiles, bardage, volets, pierres) sont en géométrie ou en motif avec relief. Le bruit sert seulement à varier la rugosité et à salir, et la saleté se dépose là où elle se dépose vraiment : pied de mur, coulures sous les appuis de fenêtre, mousse côté nord. Les arêtes visibles de près ne sont pas des angles vifs parfaits.
- **Un post-traitement à peine perceptible** et un anticrénelage soigné, les branches nues en ont besoin.

## Les personnages et l'animation

C'est la partie la plus difficile et celle où je veux la plus grande part de ton effort. L'étude prédit que les personnages resteront nettement en dessous du reste : fais-la mentir autant que possible.

La solution facile, celle qu'il ne faut pas livrer, consiste à ajouter des blocs au pantin actuel et à faire osciller ses membres avec des sinus. On obtient un pantin plus détaillé qui glisse sur le sol.

- **Le corps.** Un personnage cohérent avec le décor et bien éclairé vaut mieux qu'un humain réaliste raté. La meilleure piste est un maillage unique déformé par un squelette, les deux générés par le code, où la silhouette vient du vêtement (veste, capuche, pantalon ample, chaussures) qui cache l'anatomie. Mains simples, visage dans l'ombre. Cadre les personnages là où ils sont les plus forts : à mi-distance, dans la brume, à contre-jour. La technique reste ton choix.
- **Le poids.** Les pieds restent plantés pendant l'appui : la marche avance avec la distance parcourue, pas avec l'horloge, et le bassin se déduit des pieds. Le bassin descend après le contact du talon et monte au passage, le poids passe d'un pied sur l'autre, les épaules tournent à l'opposé du bassin, le reste du corps suit avec un retard. Un coup se prépare, frappe, accompagne et se récupère. La batte se tient à deux mains.
- **Zombie et survivant se distinguent en silhouette noire à trente mètres.** C'est l'un des enjeux du jeu (partie 6 de l'étude). Le zombie boite de façon structurée (un appui écourté, un pied traîné, une épaule tombante), pas par tremblement aléatoire. Sa chasse n'est pas une marche accélérée. Sa chute n'est pas une planche qui pivote.
- **L'ordre de travail.** D'abord la marche du zombie et celle du survivant, jusqu'à ce qu'elles soient irréprochables. Ensuite le repos, les coups et l'encaissement. Enfin la course et la chute. Les transitions comptent autant que les cycles. Je préfère que tu m'annonces un mouvement non livré plutôt que d'en livrer un raté.

## Les contraintes

- Tout est produit par le code, comme dans le prototype : géométrie, matières, textures, animation. Le dépôt est public, donc rien qui ne soit pas sous licence CC0. Dans cet environnement, ambientCG et Poly Haven sont bloqués : les textures sont générées.
- La vitrine a sa propre scène (lancée par `godot --path . res://scenes/vitrine.tscn`) et son propre lanceur `.bat`. Ne modifie ni `main.gd` ni `net.gd`, et `project.godot` garde sa scène principale. Rejoue les scénarios de `tests/lancer-tests.ps1` avant et après ton travail : PowerShell est absent du conteneur, mais ils passent en bash avec les mêmes arguments.
- Pas de son : c'est le chantier suivant.
- Je ne connais pas la puissance de mon PC et tu ne peux pas la mesurer. Prévois trois niveaux de qualité commutables par une touche, avec l'affichage des images par seconde. Le niveau bas coupe les effets les plus chers. Rends chaque effet coûteux commutable au clavier pour que je puisse comparer chez moi.
- Fais apparaître toutes les matières pendant un fondu d'ouverture, pour éviter les à-coups de compilation pendant la visite.
- Commentaires du code en français, dans le style des fichiers existants.

## Comment vérifier ton travail

Tu ne peux pas juger une image sans la voir. Voici ce qui a été vérifié dans ce conteneur :

- Godot 4.7 pour Linux se télécharge depuis les versions publiées sur GitHub. Le rendu Forward+ fonctionne en logiciel avec `xvfb-run` et `/opt/lavapipe/use-lavapipe.sh`. Les captures échouent en `--headless`.
- Compte environ 0,35 seconde par image en 720p tous effets actifs, 0,9 seconde en 1080p, et 5 à 10 secondes de compilation au démarrage. Itère en 720p, garde le 1080p pour les captures finales, et laisse 30 à 40 images à la lumière rebondie pour converger avant de capturer.
- `--write-movie x.png --fixed-fps 30 --quit-after N` produit une séquence d'images à pas de temps fixe, quel que soit le temps de rendu. Pilote donc toute animation par `delta`, jamais par l'horloge réelle. `ffmpeg` est installé pour assembler planches et vidéos.
- Une `NoiseTexture2D` se génère en arrière-plan : attends son signal `changed` avant de capturer.
- `Skeleton3D` avec un maillage construit par `SurfaceTool` se déforme correctement. Pour les pieds, `TwoBoneIK3D` existe en 4.7 ; `SkeletonIK3D` est l'ancienne voie.
- Les scénarios `vitrine-*` de `scripts/autotest.gd` dépendent d'une partie hébergée et de l'horloge réelle : ne t'appuie pas dessus.

Capture tôt et souvent, regarde tes images, et critique-les comme un directeur artistique avant de continuer. Écris les captures intermédiaires hors du dépôt.

Une animation ne se juge pas sur une image fixe, et tu ne vois pas le mouvement. Exporte les positions des articulations image par image et contrôle : le pied d'appui ne dérive pas (moins d'un centimètre), aucun pied ne flotte ni ne s'enfonce, aucun genou ne s'inverse ni ne claque, le bassin fait deux bosses par cycle, les vitesses sont continues au bouclage et aux transitions. Fais ces mesures sur un trajet réel avec départ, arrêt, virage et changement d'allure, pas sur place. Regarde aussi des planches de profil et de face avec la ligne de sol, et le test des silhouettes noires à trente mètres.

Commence par capturer le prototype actuel (la maison de face, le zombie en pied, la rue) pour un avant/après sur le même sujet et le même cadrage.

## Ce que tu me rends

- La vitrine et son lanceur, poussés sur la branche de travail.
- Une vidéo de la visite guidée dans `docs/` : c'est ce que je regarderai si le lancement échoue chez moi.
- Un seul document illustré dans `docs/`, écrit pour quelqu'un qui n'est pas développeur. Il commence par la paire avant/après la plus forte, explique en trois lignes comment lancer et quoi faire si c'est lent, puis dit ce qui est convaincant et ce qui ne l'est pas. Pas de chiffres techniques : tes mesures restent un outil interne.
- Dans ce document, sépare ce que tu as vu sur tes captures de ce que tu supposes. Le rendu logiciel ne te dit rien de la fluidité, du scintillement ni des fuites de lumière sur une vraie carte graphique : liste ce que tu n'as pas pu juger et que je dois regarder moi-même.
- Une ligne de conclusion sur la décision 3 de l'étude (personnages faits en code ou modèles importés), en précisant ce qui survivrait au branchement de ces animations sur le vrai déplacement du jeu.
