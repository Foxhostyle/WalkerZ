# Walker Z

Simulation d'épidémie de zombies en coopération (jusqu'à 6 joueurs), à la première personne, fait avec **Godot 4.7** (rendu Forward+), tout en GDScript. Une partie va d'une journée ordinaire à l'annonce, au bombardement, puis à la recherche d'un remède dans quatre villes (`docs/simulation.md`). Le réalisme et le jeu passent avant l'image. Le joueur lance le jeu sous Windows avec `Jouer.bat` et la démonstration visuelle avec `Vitrine.bat`.

## Conventions

- **Tout est en français** : commentaires, messages de commit, documents de `docs/`, textes du jeu. Les noms de variables et de fonctions du jeu sont en anglais, ceux de la vitrine en français ; garder l'usage du fichier qu'on modifie.
- **Tout est fabriqué par le code.** Les scènes `.tscn` sont presque vides : décor, lumières, caméra, personnages et interface sont créés dans les scripts. Il n'y a ni modèle 3D, ni texture, ni son importé pour l'instant. Une vérification qui lit seulement les fichiers de scène ne voit donc ni caméra ni lumière : c'est normal.
- **L'hôte décide de tout.** Les joueurs envoient des demandes (`Net.request_...`), `server.gd` vérifie et applique, puis annonce le résultat à tous. Ne jamais faire décider un client.
- **Le décor est identique chez tous les joueurs** (`layout.gd`), au centimètre : murs, portes, meubles et butin de départ servent à la partie. Ce qui est seulement visuel (lumière, qualité, lampe) reste propre à chaque joueur.
- **Rien n'est chiffré à l'écran, rien n'est expliqué.** L'état du corps se lit en mots (`Body.describe`), les recettes ne s'affichent nulle part : ce sont les livres du jeu qui les décrivent. Ne pas ajouter de jauge, de tutoriel ni de liste de recettes.
- **La logique pure vit dans `scripts/sim/` et quelques fichiers sans nœud** (`traits.gd`, `recipes.gd`, `gestes.gd`, `items.gd`, `layout.gd`) : elle se teste sans scène dans `tests/unit.gd`. Y mettre les règles, pas dans `server.gd`.
- Les commits de travail non vérifié le disent dans leur titre (« En cours : … — non vérifié »).
- Ne pas committer les fichiers que Godot fabrique en ouvrant le projet (`*.uid` nouveaux, `*.import`) sans le décider avec l'utilisateur : ils existent peut-être déjà, non suivis, sur son PC.

## Où est quoi

| Fichier | Rôle |
|---|---|
| `scripts/main.gd` | Point d'entrée, menu, options de lancement |
| `scripts/net.gd` | Réseau (ENet) et état partagé ; chargé partout sous le nom `Net` |
| `scripts/server.gd` | Logique de l'hôte : temps, phases, corps des joueurs, objets, portes, combat, fabrication, bombardement, remède, sauvegarde |
| `scripts/world.gd` | Le monde : collisions, portes, chemins, objets posés, joueurs, personnages incarnés, habillage des villes |
| `scripts/layout.gd` | Plan de la vallée (six lieux le long de la route), bâtiments, meubles, butin de départ |
| `scripts/sim/clock.gd`, `timeline.gd` | Temps du jeu, lumière, température ; calendrier de l'épidémie et bulletins de radio |
| `scripts/sim/body.gd` | Le corps : faim, soif, fatigue, froid, sang, infection, mots d'état |
| `scripts/sim/population.gd` | Habitants, malades, zombies et animaux en données ; seuls ceux proches d'un joueur ont un corps |
| `scripts/sim/navgrid.gd` | Grille de chemins par lieu |
| `scripts/traits.gd` | Métiers, traits, défauts, animaux |
| `scripts/recipes.gd`, `gestes.gd` | Recettes et livres ; reconnaissance des gestes de souris |
| `scripts/actor.gd` | Zombie, habitant, chien, chat : comportement chez l'hôte, marionnette chez les autres |
| `scripts/player.gd` | Le joueur : déplacement, souffle, visée, actions |
| `scripts/sounds.gd` | Sons fabriqués par le code |
| `scripts/grid.gd`, `inventory_ui.gd`, `items.gd`, `hud.gd` | Inventaire en grille et établi, objets, affichage |
| `scripts/decor.gd`, `decor_maison.gd` | Habillage du jeu, qualité automatique (F2 lumière, F3 qualité, F4 lampe) |
| `scripts/vitrine/` | Décor, matières, personnages animés ; partagés par la vitrine et le jeu |
| `scripts/autotest.gd` | Scénarios de test joués à la place du joueur |
| `docs/etude-design.md` | Direction du jeu, piliers, étapes à venir, décisions en attente |
| `docs/simulation.md` | **Dernier état du jeu** : ce qui est simulé, touches, vérifié ou non, recettes |
| `docs/jeu-habille.md` | État du décor et des personnages (avant la simulation) |

## Lancer, tester, capturer

Les options du jeu se passent après `--` (liste en tête de `scripts/main.gd`) ; celles de la vitrine sont en tête de `scripts/vitrine/vitrine.gd`.

**Tests** (tests unitaires puis dix scénarios, sans fenêtre, une dizaine de minutes) :

- Windows : `powershell -ExecutionPolicy Bypass -File tests\lancer-tests.ps1`
- Linux : `GODOT=/chemin/vers/godot tests/lancer-tests.sh` (ajouter `--tout` pour voir aussi les réussites)

Les tests unitaires seuls (quelques secondes) : `godot --headless --path . --script res://tests/unit.gd`. Un scénario seul : `godot --headless --path . -- --host --new --save=user://t.sav --port=24990 --test=corps --sans-habitants` (les options de chaque scénario sont dans `tests/lancer-tests.sh`).

Le code de sortie est le nombre d'échecs. Les scénarios se jouent en temps réel (combat, poursuite) : sur la machine du cloud ils sont **instables**. Le 9 décembre 2026, deux séries complètes sur quatre ont eu un échec, pas toujours le même (« zombie tué à la batte », « les 2 objets sont tombés au sol »), et le scénario en cause repassait seul trois fois de suite. La cause n'est pas trouvée. Avant de conclure à une régression, relancer.

**Dans une session cloud**, Godot n'est pas installé. Le télécharger dans le dossier temporaire de la session :

```bash
curl -sSL -o g.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip && unzip -q g.zip
```

**Capture d'écran sans carte graphique** (rendu logiciel, compter environ 3 minutes par image) :

```bash
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . -- \
  --host --new --save=user://cap.sav --port=24998 --screenshot=/chemin/image.png
```

Après avoir lancé Godot dans le dépôt, retirer ce qu'il a fabriqué avant de committer : `git clean -fd -- docs scripts` (vérifier d'abord avec `git status` qu'aucun fichier voulu n'est concerné).

## Ce qu'on ne peut pas vérifier depuis le cloud

- **La fluidité** : pas de carte graphique. La qualité automatique (60 images par seconde) n'a jamais été essayée sur une vraie machine.
- **Le son** : le pilote audio est factice, on peut tester qu'un son se joue, pas ce qu'on entend.
- **Le ressenti** d'une partie à plusieurs à l'écran.

Dans ces cas, le dire clairement et demander à l'utilisateur d'essayer sur son PC.

## Skills

`.claude/skills/` contient 18 skills copiés du pack *awesome-gamedev-agent-skills* (Godot 4.7, audio, multijoueur, performance…). Provenance et sélection : `.claude/skills/README.md`. Ils donnent des conseils généraux ; quand ils contredisent les conventions ci-dessus, ce sont les conventions du projet qui gagnent.
