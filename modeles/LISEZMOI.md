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

`sources/personnages.py` écrit cinq tenues : `perso_survivant`, `perso_civil_pull`, `perso_civil_veste`
(survivants et habitants), `perso_zombie`, `perso_zombie_sweat` (morts). Chacune est un seul maillage
lié aux dix-huit os du jeu (mêmes noms, mêmes poses de repos que `scripts/vitrine/perso_maillage.gd`),
au gabarit de référence (graine 0 : 1,80 m, 7,5 têtes). Chaque matière porte le nom d'une **région**
(peau, cheveux, haut, dessous, bas, chaussure, gants, detail) ; la couleur est dans les sommets.

Dans le jeu, `perso_maillage.gd` choisit la tenue d'après la graine du personnage, puis :
- **plie le corps à son gabarit** : chaque sommet suit ses os, de la pose de référence à celle du
  personnage, étiré à sa taille le long de l'os et à sa corpulence en travers ;
- **change les couleurs** par région (palette tirée de la graine, les nuances du modèle restent ;
  plus ternes et la peau grise chez les morts). La graine 0 garde les couleurs du fichier.

Le sac et la batte restent dessinés par le code. Sans les fichiers (ou avec `--sans-modeles`),
l'ancien corps dessiné revient. Au plus 8 000 triangles par corps (environ 7 500 aujourd'hui, dont
la moitié pour la tête : un visage lisible demande une grille fine ; seuls les proches ont un corps).

La tête a une grille serrée du menton au front (nez et narines, arcades, orbites, paupières,
pommettes, lèvres, menton, angle de la mâchoire), deux globes oculaires (blanc, iris, pupille) et
des cheveux en **coque** séparée, dont le bord suit la ligne d'implantation : une couleur peinte
sommet par sommet ferait des escaliers. Lèvres, sourcils et barbe sont en fondus.

**Ombre des plis.** `personnages.py` et `animaux.py` lancent des rayons sur le maillage pour
chaque sommet (aisselles, entrejambe, sous la capuche, orbites) et rangent le résultat dans
l'alpha de la couleur. Le jeu s'en sert comme occlusion ambiante.

**Matière.** Dans le jeu, corps et animaux prennent la matière « vivante » de
`scripts/vitrine/matieres.gd`, calculée comme celles du décor : trame du tissu (toile, sergé du
jean, mailles du tricot, nylon), peau (grain, rougeurs ; marbrures et veines chez les morts),
mèches des cheveux, poil couché des animaux, cuir des chaussures ; terre qui monte des pieds, sang
séché, pluie. Le grain suit la position de repos de chaque sommet, il ne glisse pas quand le corps
bouge. La « saleté » se règle par personnage (`salete`, plus forte chez les morts).

## Animaux

`sources/animaux.py` écrit le chien et le chat en trois pièces chacun (`anim_<espèce>_corps`,
`_patte`, `_queue`), aux mesures et aux pivots que `scripts/actor.gd` anime : tronc, cou, crâne,
museau, truffe, yeux et oreilles d'un seul tenant ; la patte part de la hanche et touche le sol ;
la queue part de son attache. Le pelage est gris neutre, teint à la robe de chaque animal, plus
clair dessous. Sans les fichiers, les anciens volumes reviennent.

```bash
python modeles/sources/personnages.py                  # les cinq tenues
python modeles/sources/personnages.py -- zombie        # une seule
# Contrôle du squelette et des poids (os, sommets sans poids, plus de quatre os, symétrie)
python modeles/sources/outil_skill.py /tmp/perso_zombie.blend .claude/skills/blender-character-rigging/scripts/rig_check.py -- --armature squelette
```

Contrôles du 19 décembre : `qa_check` sans erreur sur les cinq tenues et les six pièces d'animaux, `rig_check` sans erreur (chaque
sommet porté par quatre os au plus, poids normalisés, symétriques) ; `check_export` relit un
maillage lié à 18 os. Alertes voulues : les 18 os n'ont pas de parent (c'est le squelette du jeu,
dont la chute anime chaque os à part) ; le bonnet est vu « enfermé » parce que son centre tombe
dans le crâne. Un test unitaire (`test_personnages_modeles`) vérifie que chaque tenue se lit et
qu'à chaque graine le corps garde les pieds au sol et la tête à sa hauteur ; `test_animaux_modeles`,
que chaque pièce d'animal se lit avec la matière vivante et que la patte touche le sol.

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
| `anim_chien_*.glb`, `anim_chat_*.glb` (corps, patte, queue) | `sources/animaux.py` | chien 1 400 + 288 + 180, chat 1 208 + 288 + 220 | 19 décembre 2026 |

Tous sont des créations originales pour Walker Z, écrites en Python avec Blender 5.3.1 (module `bpy`). Aucun modèle, aucune texture ni aucun morceau ne vient d'ailleurs, et aucun n'a été produit par un générateur d'images ou de modèles.
