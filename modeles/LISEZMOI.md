# Modèles des objets

Les objets ci-dessous sont modélisés avec Blender plutôt que dessinés par le code. Chacun remplace le dessin de `scripts/decor_objets.gd` pour son type ; sans son fichier (ou avec l'option `--sans-modeles`), c'est le dessin qui sert.

## Règles

- **Même repère et même place que le dessin** : y vers le haut, posé sur y = 0, l'objet long debout, la poignée en bas, aux dimensions du dessin (un test unitaire compare les deux boîtes).
- **Les cinq matières du jeu** : chaque pièce porte le nom d'une matière (« mat », « lisse », « metal », « verre », « lueur ») ; la couleur est dans les sommets. Pas de texture : le jeu garde ses cinq matières communes.
- **Lus au lancement** par `decor_objets.gd` (`GLTFDocument`), sans passer par l'importation de l'éditeur : le dossier porte un `.gdignore`, Godot ne fabrique donc aucun fichier `.import` ici.
- **Un objet qu'on trouve partout reste léger** : 1 500 triangles au plus ; un sac, plus grand et plus rare, 2 200.

## Refaire un modèle

Blender n'a pas besoin d'être installé : son module Python suffit (`pip install bpy`, version 5.3, Python 3.13).

```bash
python modeles/sources/hache.py      # écrit modeles/hache.glb
python modeles/sources/sacs.py       # une source peut en écrire plusieurs : les quatre sacs
```

`sources/atelier.py` contient les outils communs : boîte, solide de révolution, profil extrudé, tube, tranchant aminci, volume souple bombé (`coussin`) et ses points de surface (`sur_coussin`, pour y coudre une fermeture ou une sangle), sangle ou fil le long d'une courbe (`ruban`, `fil`, `courbe`), usure des couleurs, export.

## Contrôler un modèle

Avec les outils des skills Blender (`.claude/skills/blender-asset-qa`, `blender-export-pipelines`), lancés par `sources/outil_skill.py` :

```bash
# Faces superposées, pièces flottantes, normales, faces dégénérées (au dixième de millimètre)
python modeles/sources/outil_skill.py modeles/fusil.glb .claude/skills/blender-asset-qa/scripts/qa_check.py -- --eps 0.0001 --tol 0.0005 --no-uv
# Le fichier livré, rouvert dans une scène vide
python modeles/sources/outil_skill.py - .claude/skills/blender-export-pipelines/scripts/check_export.py -- --file modeles/fusil.glb --max-tris 1500 --max-materials 5 --require materials
# La scène pièce par pièce (pour savoir quelles pièces se superposent) : ATELIER_BLEND ({nom} : un fichier par modèle)
ATELIER_BLEND=/tmp/{nom}.blend python modeles/sources/sacs.py
```

Le 19 décembre, les vingt-deux modèles passent les deux contrôles, sans erreur. Restent des alertes sans conséquence :
- des faces cachées dos à dos là où une pièce est posée sur une autre (fusil, marteau, bidons, jerricans, sacs de randonnée et militaire) : un contact voulu ;
- des « sommets en double » : le format glTF sépare les sommets aux arêtes vives, la hache en a autant ;
- l'étiquette déchirée de la bouteille vide est vue comme « enfermée » parce qu'elle est presque collée au flacon ;
- les sacs d'écolier et de randonnée descendent de 2 mm sous le sol : la toile qui s'affaisse.

## Personnages

Depuis le 19 décembre, les cinq tenues viennent de **MakeHuman** (corps, vêtements, cheveux et
chaussures publiés sous licence CC0 ; données et provenance dans `sources/makehuman/`).
`sources/makehuman.py` écrit `perso_survivant` (veste et jean, bottes), `perso_civil_pull` (chemise
et jean), `perso_civil_veste` (femme : chemisier, jupe, queue-de-cheval), `perso_zombie` (salopette)
et `perso_zombie_sweat` (t-shirt et jean) :

1. le corps de base de MakeHuman reçoit ses cibles (homme ou femme, jeune adulte, poids, muscle) ;
2. chaque vêtement est ajusté dessus comme dans MakeHuman (`.mhclo` : chaque sommet du vêtement
   suit trois sommets du corps) ; la peau qu'un vêtement recouvre vraiment est retirée (un rayon
   partant de la peau doit le rencontrer, sinon une encolure ouverte laisserait voir à travers) ;
3. bras et jambes sont tournés dans la pose de repos du jeu, les jointures recalées sur les
   dix-huit os de `scripts/vitrine/perso_maillage.gd`, les poids de MakeHuman reportés sur ces os ;
4. la couleur de chaque sommet est prise dans l'image du vêtement (réduite et floutée : les plis
   peints feraient des taches à cette densité) ; une matière par **région** (peau, cheveux, haut,
   bas, chaussure, lisse pour les yeux) ; le haut et le bas d'une tenue se séparent à la taille,
   et entre la taille et les cuisses selon la couleur la plus proche (pan de veste ou jean) ;
5. réduction à 7 600 triangles, les bords entre régions protégés.

`sources/personnages.py` (l'ancien corps modélisé à la main) reste la source du squelette et de
l'ombre des plis, que `makehuman.py` réutilise ; le lancer réécrirait les tenues dessinées à la main.

Dans le jeu, `perso_maillage.gd` choisit la tenue d'après la graine du personnage, puis :
- **plie le corps à son gabarit** : chaque sommet suit ses os, de la pose de référence à celle du
  personnage, étiré à sa taille le long de l'os et à sa corpulence en travers ;
- **change les couleurs** par région (palette tirée de la graine, les nuances du modèle restent ;
  plus ternes et la peau grise chez les morts). La graine 0 garde les couleurs du fichier.

Le sac et la batte restent dessinés par le code. Sans les fichiers (ou avec `--sans-modeles`),
l'ancien corps dessiné revient. Au plus 8 000 triangles par corps (7 600 aujourd'hui ; seuls les
proches ont un corps). Le crâne et les cheveux montent jusqu'à 26 cm au-dessus de l'os de la tête.

**Ombre des plis.** `personnages.py`, `makehuman.py` et `animaux_libres.py` lancent des rayons sur le maillage pour
chaque sommet (aisselles, entrejambe, sous la capuche, orbites) et rangent le résultat dans
l'alpha de la couleur. Le jeu s'en sert comme occlusion ambiante.

**Matière.** Dans le jeu, corps et animaux prennent la matière « vivante » de
`scripts/vitrine/matieres.gd`, calculée comme celles du décor : trame du tissu (toile, sergé du
jean, mailles du tricot, nylon), peau (grain, rougeurs ; marbrures et veines chez les morts),
mèches des cheveux, poil couché des animaux, cuir des chaussures ; terre qui monte des pieds, sang
séché, pluie. Le grain suit la position de repos de chaque sommet, il ne glisse pas quand le corps
bouge. La « saleté » se règle par personnage (`salete`, plus forte chez les morts).

## Animaux

Le chien (un jack russell) et le chat viennent de deux modèles publics CC0 (provenance dans
`sources/animaux_libres/LISEZMOI.md`). `sources/animaux_libres.py` les relit, les tourne dans le
repère du jeu, remplace leur squelette par les sept os que `scripts/actor.gd` anime (corps, tête,
quatre pattes, queue ; chaque sommet porté par quatre os au plus), redresse les pattes, les met à
la taille du jeu (chien 78 cm de long, chat 47 cm), adoucit, allège et calcule l'ombre des plis.
Un seul maillage souple par espèce : les pattes, la tête et la queue plient le pelage au lieu de
se déboîter. Le pelage est gris neutre, teint à la robe de chaque animal, plus clair dessous.
Sans les fichiers, les anciens volumes reviennent.

La faune sauvage (`scripts/bete.gd`) suit la même voie, sur le même squelette de sept os :
chevreuil (1,15 m), lapin, rat et corbeau, d'après quatre autres modèles CC0. Le script redresse
les pattes du chevreuil et du lapin, replie les ailes du corbeau posé ; pour le corbeau en vol, un
second maillage garde les ailes ouvertes (`anim_corbeau_vol.glb`) et `patte_0`/`patte_2` sont alors
les ailes. Les dépouilles posées au sol réutilisent ces maillages, couchés et figés.

```bash
python modeles/sources/animaux_libres.py               # anim_chien.glb et anim_chat.glb
python modeles/sources/animaux_libres.py -- chevreuil lapin rat corbeau corbeau_vol
```

```bash
python modeles/sources/personnages.py                  # les cinq tenues
python modeles/sources/personnages.py -- zombie        # une seule
# Contrôle du squelette et des poids (os, sommets sans poids, plus de quatre os, symétrie)
python modeles/sources/outil_skill.py /tmp/perso_zombie.blend .claude/skills/blender-character-rigging/scripts/rig_check.py -- --armature squelette
```

Contrôles du 19 décembre : `qa_check` sans erreur sur les cinq tenues , `rig_check` sans erreur (chaque
sommet porté par quatre os au plus, poids normalisés, symétriques) ; `check_export` relit un
maillage lié à 18 os. Alertes voulues : les 18 os n'ont pas de parent (c'est le squelette du jeu,
dont la chute anime chaque os à part) ; le bonnet est vu « enfermé » parce que son centre tombe
dans le crâne. Un test unitaire (`test_personnages_modeles`) vérifie que chaque tenue se lit et
qu'à chaque graine le corps garde les pieds au sol et la tête à sa hauteur ; `test_animaux_modeles`,
que chaque animal se lit avec la matière vivante, garde ses sept os, a les pattes au sol, la tête
devant et la queue derrière.

## Provenance

| Modèle | Source | Triangles (dessin avant) | Fait le |
|---|---|---|---|
| `hache.glb` | `sources/hache.py` | 548 (104) | 19 décembre 2026 |
| `couteau.glb` | `sources/couteau.py` | 548 (100) | 19 décembre 2026 |
| `lampe.glb` | `sources/lampe.py` | 1 292 (214) | 19 décembre 2026 |
| `pistolet.glb` | `sources/pistolet.py` | 936 (308) | 19 décembre 2026 |
| `fusil.glb` | `sources/fusil.py` | 1 112 (336) | 19 décembre 2026 |
| `conserve.glb` | `sources/conserve.py` | 1 000 (144) | 19 décembre 2026 |
| `eau.glb`, `bouteille.glb` | `sources/bouteilles.py` | 1 168 (256), 980 (160) | 19 décembre 2026 |
| `soda.glb` | `sources/soda.py` | 724 (200) | 19 décembre 2026 |
| `alcool.glb` | `sources/alcool.py` | 788 (240) | 19 décembre 2026 |
| `marteau.glb` | `sources/marteau.py` | 728 (228) | 19 décembre 2026 |
| `pied_de_biche.glb` | `sources/pied_de_biche.py` | 388 (160) | 19 décembre 2026 |
| `batte.glb`, `batte_cloutee.glb` | `sources/batte.py` | 788 (160), 1 124 | 19 décembre 2026 |
| `essence.glb`, `bidon.glb`, `jerrican.glb`, `jerrican_eau.glb` | `sources/bidons.py` | 488 (416), 488 (416), 1 278 (416), 1 302 (460) | 19 décembre 2026 |
| `sac_ecole.glb`, `sac_rando.glb`, `sac_militaire.glb`, `sac_sport.glb` | `sources/sacs.py` | 1 260 (264), 2 068 (560), 1 864 (528), 1 404 (304) | 19 décembre 2026 |

| `perso_survivant.glb`, `perso_civil_pull.glb`, `perso_civil_veste.glb` | `sources/personnages.py` | 7 582, 7 216, 6 652 (≈ 2 900) | 19 décembre 2026 |
| `perso_zombie.glb`, `perso_zombie_sweat.glb` | `sources/personnages.py` | 7 216, 7 582 (≈ 2 600) | 19 décembre 2026 |
| `anim_chien.glb`, `anim_chat.glb` | `sources/animaux_libres.py` (modèles CC0) | 5 200, 3 222 (avant : trois pièces, 1 868 et 1 716 par jeu de pièces) | 20 décembre 2026 |
| `anim_chevreuil.glb`, `anim_lapin.glb`, `anim_rat.glb`, `anim_corbeau.glb`, `anim_corbeau_vol.glb` | `sources/animaux_libres.py` (modèles CC0) | 3 264, 3 000, 2 400, 2 999, 3 000 (nouveaux) | 20 décembre 2026 |

Les objets sont des créations originales pour Walker Z, écrites en Python avec Blender 5.3.1 (module `bpy`). Aucun objet ne vient d'ailleurs, et aucun modèle n'a été produit par un générateur d'images ou de modèles.
Les personnages partent de MakeHuman et les animaux de six modèles publics, tous CC0 : leur provenance est notée dans `sources/makehuman/LISEZMOI.md` et `sources/animaux_libres/LISEZMOI.md`.
