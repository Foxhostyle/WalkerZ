# Walker Z

Simulation d'épidémie de zombies en coopération (jusqu'à 6 joueurs), à la première personne, fait avec **Godot 4.7** (rendu Forward+), tout en GDScript. Une partie va d'une journée ordinaire à l'annonce, au bombardement, puis à la recherche d'un remède dans quatre villes (`docs/simulation.md`). Le réalisme et le jeu passent avant l'image. Le joueur lance le jeu sous Windows avec `Jouer.bat`, le mode test avec `Tester.bat` et la démonstration visuelle avec `Vitrine.bat`.

## Conventions

- **Tout est en français** : commentaires, messages de commit, documents de `docs/`, textes du jeu. Les noms de variables et de fonctions du jeu sont en anglais, ceux de la vitrine en français ; garder l'usage du fichier qu'on modifie.
- **Tout est fabriqué par le code.** Les scènes `.tscn` sont presque vides : décor, lumières, caméra, personnages et interface sont créés dans les scripts. Exceptions : quelques objets modélisés avec Blender, les personnages faits à partir de MakeHuman et les animaux faits à partir de modèles publics CC0 (`modeles/`, voir `modeles/LISEZMOI.md`), lus au lancement à la place de leur dessin. **Les ressources libres de droits sont permises** (décision de l'utilisateur, 19 décembre) : CC0 ou licence équivalente qui permet de tout faire sans condition ; noter leur provenance et leur licence à côté des fichiers (comme `modeles/sources/makehuman/LISEZMOI.md`). Depuis le 21 décembre, le jeu peut aussi lire **des sons, des animations et des images libres** : sons enregistrés (`sons/`), clips d'animation (`modeles/animations.bin`), icônes et police (`interface/`), chacun avec son `LISEZMOI.md` de provenance. Les modèles, eux, gardent leurs couleurs dans les sommets. Une licence qui pose des conditions (la police Barlow, OFL) se signale à l'utilisateur. Une vérification qui lit seulement les fichiers de scène ne voit donc ni caméra ni lumière : c'est normal.
- **L'hôte décide de tout.** Les joueurs envoient des demandes (`Net.request_...`), `server.gd` vérifie et applique, puis annonce le résultat à tous. Ne jamais faire décider un client.
- **Le décor est identique chez tous les joueurs** (`layout.gd`), au centimètre : murs, portes, meubles et butin de départ servent à la partie. Ce qui est seulement visuel (lumière, qualité, lampe) reste propre à chaque joueur.
- **Rien n'est chiffré à l'écran, rien n'est expliqué.** L'état du corps se lit en mots (`Body.describe`), les recettes ne s'affichent nulle part : ce sont les livres du jeu qui les décrivent. Ne pas ajouter de jauge, de tutoriel ni de liste de recettes. Seule exception : la console du mode test, qui n'existe que si l'hôte l'a ouverte (`--triche`) ; toute nouvelle triche passe par la demande `triche` et se vérifie avec `server.cheat`.
- **La logique pure vit dans `scripts/sim/` et quelques fichiers sans nœud** (`traits.gd`, `recipes.gd`, `gestes.gd`, `items.gd`, `layout.gd`) : elle se teste sans scène dans `tests/unit.gd`. Y mettre les règles, pas dans `server.gd`.
- **Le moteur physique est Jolt.** Ce qui a une conséquence (place d'un meuble, d'un objet lancé, d'un corps) est simulé ou fixé par l'hôte ; la physique locale n'est qu'un habillage. La place d'un meuble se lit avec `Net.furniture_now(clé)`, jamais dans le cache de `layout.gd`.
- **Ce qu'un joueur peut demander selon son état** (mort, endormi, assis en voiture) se décide dans la table `Net.allowed` ; toute nouvelle demande doit y figurer. Les arguments des demandes sont vérifiés par `Net.args_fit`.
- Les commits de travail non vérifié le disent dans leur titre (« En cours : … — non vérifié »).
- Ne pas committer les fichiers que Godot fabrique en ouvrant le projet (`*.uid` nouveaux, `*.import`) sans le décider avec l'utilisateur : ils existent peut-être déjà, non suivis, sur son PC.

## Où est quoi

| Fichier | Rôle |
|---|---|
| `scripts/main.gd` | Point d'entrée, menu, options de lancement |
| `scripts/net.gd` | Réseau (ENet) et état partagé ; chargé partout sous le nom `Net` |
| `scripts/server.gd` | Logique de l'hôte : temps, phases, corps des joueurs, objets, portes, combat, fabrication, bombardement, remède, sauvegarde |
| `scripts/voitures.gd`, `manutention.gd`, `essais.gd` | Côté hôte aussi, sortis de `server.gd` : voitures ; meubles poussés et objets lancés ; commandes du mode test. Les demandes arrivent dans `server.gd`, qui les leur transmet |
| `scripts/reglages.gd`, `menu_pause.gd` | Réglages du joueur (souris, vue, volumes, écran, touches), propres à son PC ; menu d'Échap et sa page de réglages |
| `scripts/world.gd` | Le monde : collisions, portes, chemins, objets posés, joueurs, personnages incarnés, habillage des villes |
| `scripts/layout.gd` | Plan de la vallée (six lieux le long de la route), bâtiments, meubles, butin de départ |
| `scripts/sim/clock.gd`, `timeline.gd` | Temps du jeu, lumière, température ; calendrier de l'épidémie, bulletins de radio, réseaux qui lâchent, événements tardifs, épilogue |
| `scripts/sim/body.gd` | Le corps : faim, soif, fatigue, froid, sang, infection, mots d'état |
| `scripts/sim/population.gd` | Habitants, malades, zombies et animaux en données ; seuls ceux proches d'un joueur ont un corps |
| `scripts/sim/navgrid.gd` | Grille de chemins par lieu |
| `scripts/sim/wounds.gd` | Blessures localisées et soins (règles pures, branchées dans `body.gd`) |
| `scripts/sim/hygiene.gd` | Crasse et sang sur soi et sur le linge, se laver |
| `scripts/sim/containers.gd` | Meubles qui contiennent le butin : grilles, répartition, fouille, froid |
| `scripts/prises.gd`, `scripts/a_terre.gd`, `scripts/sim/secours.gd` | Côté hôte : mort qui agrippe et qu'on repousse ; joueur à terre, relevé, traîné, objet tendu ; règles pures du secours et de celui qui arrive après une mort |
| `scripts/sim/autorites.gd`, `scripts/autorites_view.gd` | Barrages, postes de tri et citernes à l'entrée des villes (règles pures : places, butin, volumes) ; leur habillage |
| `scripts/sim/temps.gd` | Enchaînement du temps qu'il fait, vent, lune, bois mouillé (règles pures) |
| `scripts/sim/horde.gd`, `windows.gd` | Variétés de morts, coups, groupes et bruit ; fenêtres (places, états, passage) |
| `scripts/sim/physique.gd`, `scripts/chute.gd` | Poids et poussée des meubles, porte calée, effort des morts, lancer (règles pures) ; chute articulée d'un corps (habillage) |
| `scripts/sim/locks.gd`, `vehicles.gd`, `firearms.gd` | Serrures, clés et alarmes ; voitures (contact, essence, chocs) ; armes à feu (tir, précision, enrayement) |
| `scripts/sim/faune.gd`, `scripts/bete.gd` | Faune sauvage (chevreuil, lapin, rat, corbeau) : où elles vivent, fuite, saignement, renouvellement (règles pures, déplacées en données par la population) ; leur habillage, sans corps physique |
| `scripts/sim/survivors.gd`, `scripts/habitants.gd` | Survivants après la chute : réserves, sorties, foyers, tempérament, confiance, échanges (règles pures) ; leur vie chez l'hôte, étalée sur les images |
| `scripts/sim/skills.gd`, `mood.gd` | Savoir-faire qui viennent en pratiquant, lecture des livres ; moral (panique, abattement, ennui) |
| `scripts/sim/power.gd`, `garden.gd`, `provisions.gd`, `scripts/autonomie.gd`, `autonomie_view.gd` | Groupe électrogène par bâtiment, potager, pêche, collets, conserves, eau, bois ; leur état chez l'hôte et leur habillage |
| `scripts/sim/lights.gd`, `lampes.gd`, `scripts/interrupteurs.gd`, `eclairage.gd` | Lampadaires et lune ; pièces de chaque bâtiment, plafonniers, interrupteurs et qui allume quand (règles pures) ; interrupteurs levés, côté hôte ; tout ce qui s'en voit |
| `scripts/sim/quotidien.gd` | La vie d'avant l'annonce : places où l'on se tient chez soi et au travail, lits, horaires, pas de chacun (règles pures, suivies par `population.gd`) |
| `scripts/sim/gens.gd`, `scripts/rencontres.gd` | S'arrêter pour écouter, fuir ou se défendre, témoins, arme pointée, coup de feu, causeries (règles pures ; côté hôte) |
| `scripts/towns.gd`, `decor_ville.gd` | Plan des quatre villes (rues, îlots, genres de bâtiments, mobilier de rue) ; leur habillage |
| `scripts/sim/forest.gd`, `forest_view.gd` | Forêt, rivière, sentiers, cueillette (calcul pur, mêmes arbres chez tous) ; leur habillage |
| `scripts/traits.gd` | Métiers, traits, défauts, animaux |
| `scripts/recipes.gd`, `gestes.gd` | Recettes et livres ; reconnaissance des gestes de souris |
| `scripts/actor.gd` | Zombie, habitant, chien, chat (les bêtes sauvages sont dans `bete.gd`) : comportement chez l'hôte, marionnette chez les autres |
| `scripts/player.gd` | Le joueur : déplacement, souffle, visée, actions |
| `scripts/sounds.gd`, `sons/` | Sons : un enregistrement libre de `sons/` s'il existe sous ce nom, sinon le son fabriqué par le code (`--sans-sons` : tous fabriqués) ; bus Effets, Ambiance et Etouffe, créés par le code |
| `scripts/grid.gd`, `inventory_ui.gd`, `items.gd`, `hud.gd` | Inventaire à contenants (poches, sacs, deux mains), poids, établi, objets, affichage |
| `scripts/decor.gd`, `decor_maison.gd` | Habillage du jeu, qualité automatique (F2 lumière, F3 qualité, F4 lampe) |
| `scripts/vitrine/` | Décor, matières, personnages animés ; partagés par la vitrine et le jeu |
| `scripts/decor_mains.gd` | Mains et avant-bras à la première personne |
| `scripts/vitrine/clips.gd`, `modeles/animations.bin` | Clips d'animation des personnages (Universal Animation Library, CC0), reportés sur notre squelette par `modeles/sources/animations.gd` ; `--sans-clips` rend l'animation calculée |
| `scripts/interface.gd`, `hud_viseur.gd`, `interface/` | Allure commune des écrans : police, thème, icônes des objets (rendues par `modeles/sources/icones.gd`), invite à cartouches et point de visée |
| `scripts/decor_objets.gd`, `decor_meubles.gd` | Forme de chaque objet (un maillage par type, mis en cache, cinq matières en tout) ; détails des meubles |
| `scripts/triches.gd`, `console.gd` | Mode test (`Tester.bat`, `--triche`) : console ² ou F1, donner, faire apparaître, voler, invisible, invincible… ; commandes reconnues (règles pures) et console à l'écran |
| `modeles/` | Objets modélisés avec Blender, animaux (`anim_chien.glb`, `anim_chat.glb`, `anim_chevreuil.glb`, `anim_lapin.glb`, `anim_rat.glb`, `anim_corbeau.glb`, `anim_corbeau_vol.glb`, d'après des modèles CC0, `modeles/sources/animaux_libres.py`), personnages (`perso_*.glb`, cinq tenues) faits à partir de MakeHuman, CC0 (`modeles/sources/makehuman.py` et ses données) : même repère, mêmes matières que les dessins, même squelette que `perso_maillage.gd` ; `--sans-modeles` les retire pour comparer |
| `scripts/autotest.gd` | Scénarios de test joués à la place du joueur |
| `scripts/autotest_vues.gd`, `autotest_perf.gd` | Planches d'images (`--test=vue-objets`, `vue-equipements`, `vue-scenes`) ; mesures (`--test=perf`, lignes `PERF`) |
| `docs/etude-design.md` | Direction du jeu, piliers, étapes à venir, décisions en attente |
| `docs/audit-realisme.md` | Audit de réalisme par métier : constats classés, corrections proposées, décisions en attente |
| `docs/simulation.md` | **Dernier état du jeu** : ce qui est simulé, touches, vérifié ou non, recettes |
| `docs/jeu-habille.md` | État du décor et des personnages (avant la simulation) |

## Lancer, tester, capturer

Les options du jeu se passent après `--` (liste en tête de `scripts/main.gd`) ; celles de la vitrine sont en tête de `scripts/vitrine/vitrine.gd`.

**Tests** (tests unitaires puis cinquante-deux étapes de scénarios, sans fenêtre, cinquante minutes) :

- Windows : `powershell -ExecutionPolicy Bypass -File tests\lancer-tests.ps1`
- Linux : `GODOT=/chemin/vers/godot tests/lancer-tests.sh` (ajouter `--tout` pour voir aussi les réussites)

Les tests unitaires seuls (quelques secondes) : `godot --headless --path . --script res://tests/unit.gd`. Pour aller plus vite, `-- --part=2/4` n'en joue qu'un quart (quatre à la fois). Un scénario seul : `godot --headless --path . -- --host --new --save=user://t.sav --port=24990 --test=corps --sans-habitants` (les options de chaque scénario sont dans `tests/lancer-tests.sh`).

Le code de sortie est le nombre d'échecs. Les scénarios se jouent en temps réel (combat, poursuite) : sur la machine du cloud, une machine chargée peut en faire échouer un. Le 13 décembre 2026, trois séries complètes de suite sont passées sans échec ; les anciens scénarios, eux, échouaient une fois sur deux sans cause trouvée. Avant de conclure à une régression, relancer le scénario seul. Sans `--graine=N`, le monde est tiré de l'horloge : noter la graine d'un échec aide à le rejouer.

**Dans une session cloud**, Godot n'est pas installé. Le télécharger dans le dossier temporaire de la session :

```bash
curl -sSL -o g.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip && unzip -q g.zip
```

**Capture d'écran sans carte graphique** (rendu logiciel, compter environ 3 minutes par image ; chaque Godot prend près de 3 Go, pas plus de deux à la fois ; `--cam=x,y,z,vx,vy,vz` place la caméra, `--meteo=brouillard` choisit le temps) :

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

`.claude/skills/` contient 31 skills : 19 copiés du pack *awesome-gamedev-agent-skills* (Godot 4.7, audio, multijoueur, performance, images et modèles…), 11 de *EL4CTEO/blender-skills* (modéliser, habiller, gréer, contrôler et exporter avec Blender) et `character-artist` de *arjun988/blender-skills* (méthode pour les personnages). Provenance et sélection : `.claude/skills/README.md`. Ils donnent des conseils généraux ; quand ils contredisent les conventions ci-dessus, ce sont les conventions du projet qui gagnent.
