# Prompt — Vitrine visuelle de Walker Z

*Brouillon soumis à relecture.*

---

Je veux une démonstration de ce que tu sais faire de plus beau sur Walker Z : décor, personnages, animation.

## Le contexte

Walker Z est mon jeu de survie coopératif à la première personne (Godot 4.7, rendu Forward+, tout en GDScript). Le prototype est jouable mais laid : le décor, les joueurs et le zombie sont des blocs de couleur unie sous un ciel bleu, et tout est construit par le code (`scripts/world.gd`, `scripts/zombie.gd`, `scripts/player.gd`). Lis ces fichiers et `docs/etude-design.md` avant de commencer : l'étude fixe la direction, un « réalisme sobre » fait de lieux ordinaires, de lumière grise, de couleurs ternes, où le rouge est réservé au sang et au danger.

Cette démonstration ne fait pas avancer le jeu. Elle sert à me montrer le plafond : jusqu'où le rendu peut monter avec ce que tu produis toi-même. Je la jugerai à l'œil, en la lançant sur mon PC Windows et en regardant tes captures. Elle servira aussi à trancher la décision 3 de l'étude (personnages faits en code, ou modèles importés). L'étude prédit que les personnages et les animations « resteront nettement en dessous » du reste. Je veux que tu mettes cette prédiction à l'épreuve aussi durement que possible, et que tu me dises ensuite honnêtement ce qui tient et ce qui ne tient pas.

## Ce que tu construis

Une scène vitrine à part, qui reprend le sujet du prototype : une maison et son intérieur, un bout de rue, une voiture, un zombie, un survivant avec sa batte, quelques objets à ramasser. Le même sujet qu'aujourd'hui, pour que la différence vienne uniquement de la qualité de fabrication. Un seul tableau d'une trentaine de mètres, travaillé jusqu'au détail, vaut mieux qu'un quartier entier traité à moitié.

Comme cadre, prends la proposition A de l'étude (une vallée de moyenne montagne, fin d'automne). Ce choix n'est pas encore arrêté : c'est une hypothèse pour la démonstration.

La vitrine doit se lancer sans toucher au jeu : le multijoueur, la sauvegarde et les tests existants continuent de fonctionner à l'identique. Je lance le jeu par double-clic sur `Jouer.bat` ; il me faut un lancement aussi simple pour la vitrine. Elle propose deux façons de regarder : une visite guidée où la caméra parcourt seule les meilleurs points de vue, et une marche libre à la première personne.

Je veux voir trois lumières sur le même lieu, parce que c'est la lumière qui fait le ton : le jour gris, le crépuscule dans la brume, et la nuit à la lampe torche.

## Où est la difficulté

Le décor et la lumière sont la partie où tu partiras avec le plus d'avance : Godot fournit le brouillard volumétrique, la lumière rebondie et l'occlusion ambiante, et l'étude dit déjà quoi régler. Ne t'arrête pas aux réglages. Ce qui fait qu'un lieu paraît vrai, ce sont les matières qui réagissent à la lumière (rugosité, relief, humidité), l'usure et la saleté là où elles se déposent réellement, les arêtes qui ne sont pas des angles vifs parfaits, et les petites irrégularités : une gouttière tordue, une clôture qui penche, des feuilles accumulées contre un mur.

Les personnages et l'animation sont la vraie épreuve, et c'est là que je veux la plus grande part de ton effort. La solution facile, celle qu'il ne faut pas livrer, consiste à ajouter des blocs au pantin actuel et à faire osciller ses membres avec des sinus : on obtient un pantin plus détaillé qui glisse sur le sol. Un personnage paraît vivant quand sa silhouette se lit à contre-jour, quand ses proportions sont justes, quand ses pieds restent plantés au sol pendant l'appui, quand le bassin porte le poids et que le reste du corps suit avec un retard, et quand rien n'est symétrique. Le zombie doit se reconnaître de loin à sa posture et à sa démarche, comme le décrit la partie 6 de l'étude. Le survivant doit bouger comme quelqu'un de vivant et de prudent : la différence entre les deux, visible en silhouette, est l'un des enjeux du jeu. Montre au minimum : le zombie immobile, errant, en chasse, frappant, encaissant un coup et tombant ; le survivant au repos, marchant, courant et donnant un coup de batte. À toi de choisir la technique (squelette construit par le code, maillage généré, cinématique inverse pour les pieds, ou autre).

## Les contraintes

- Tout est produit par le code, comme dans le prototype : géométrie, matières, textures, animation. Le dépôt est public, donc aucune ressource dont la licence ne soit pas CC0. Dans cet environnement, ambientCG et Poly Haven ne sont pas joignables : pars du principe que les textures seront générées (bruit, shaders).
- Pas de son : c'est le chantier suivant, hors de cette démonstration.
- Je ne connais pas la puissance exacte de mon PC. Vise une image fluide en 1080p sur une carte graphique de jeu de milieu de gamme, et prévois un réglage de qualité réduit.
- Les commentaires du code sont en français, dans le style des fichiers existants.

## Comment vérifier ton travail

Tu ne peux pas juger une image sans la voir. Godot 4.7 pour Linux se télécharge depuis les versions publiées sur GitHub (vérifié), et le conteneur fournit un rendu Vulkan logiciel (`/opt/lavapipe/use-lavapipe.sh`) ainsi que `xvfb-run`. Le rendu logiciel est lent mais suffit pour produire des captures. Fais des captures tôt et souvent, regarde-les, et critique-les comme le ferait un directeur artistique avant de continuer. `scripts/autotest.gd` contient déjà des scénarios `vitrine-*` qui prennent des captures : inspire-t'en.

Une animation ne se juge pas sur une image fixe. Produis des séquences d'images d'un cycle de marche vu de profil, regarde-les côte à côte, et mesure le glissement des pieds au sol plutôt que de l'estimer.

Commence par capturer le prototype actuel depuis trois ou quatre points de vue, que tu reprendras à l'identique à la fin pour un avant/après.

## Ce que tu me rends

- La vitrine, poussée sur la branche de travail, avec son lanceur.
- Les captures avant/après dans `docs/`, pour les trois lumières, plus des planches montrant les animations.
- Un compte rendu court : ce qui est convaincant, ce qui ne l'est pas, et ta recommandation sur la décision 3. Sépare ce que tu as vu sur les captures de ce que tu supposes : le rendu logiciel du conteneur ne te dira rien de la fluidité réelle sur mon PC, dis-le.
