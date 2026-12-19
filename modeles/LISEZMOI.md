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

Tous sont des créations originales pour Walker Z, écrites en Python avec Blender 5.3.1 (module `bpy`). Aucun modèle, aucune texture ni aucun morceau ne vient d'ailleurs, et aucun n'a été produit par un générateur d'images ou de modèles.
