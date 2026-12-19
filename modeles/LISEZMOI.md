# Modèles des objets

Les objets ci-dessous sont modélisés avec Blender plutôt que dessinés par le code. Chacun remplace le dessin de `scripts/decor_objets.gd` pour son type ; sans son fichier (ou avec l'option `--sans-modeles`), c'est le dessin qui sert.

## Règles

- **Même repère et même place que le dessin** : y vers le haut, posé sur y = 0, l'objet long debout, la poignée en bas, aux dimensions du dessin (un test unitaire compare les deux boîtes).
- **Les cinq matières du jeu** : chaque pièce porte le nom d'une matière (« mat », « lisse », « metal », « verre », « lueur ») ; la couleur est dans les sommets. Pas de texture : le jeu garde ses cinq matières communes.
- **Lus au lancement** par `decor_objets.gd` (`GLTFDocument`), sans passer par l'importation de l'éditeur : le dossier porte un `.gdignore`, Godot ne fabrique donc aucun fichier `.import` ici.
- **Un objet qu'on trouve partout reste léger** : un peu plus d'un millier de triangles au plus.

## Refaire un modèle

Blender n'a pas besoin d'être installé : son module Python suffit (`pip install bpy`, version 5.3, Python 3.13).

```bash
python modeles/sources/hache.py      # écrit modeles/hache.glb
```

`sources/atelier.py` contient les outils communs (boîte, solide de révolution, profil extrudé, tube, tranchant aminci, usure des couleurs, export).

## Contrôler un modèle

Avec les outils des skills Blender (`.claude/skills/blender-asset-qa`, `blender-export-pipelines`), lancés par `sources/outil_skill.py` :

```bash
# Faces superposées, pièces flottantes, normales, faces dégénérées (au dixième de millimètre)
python modeles/sources/outil_skill.py modeles/fusil.glb .claude/skills/blender-asset-qa/scripts/qa_check.py -- --eps 0.0001 --tol 0.0005 --no-uv
# Le fichier livré, rouvert dans une scène vide
python modeles/sources/outil_skill.py - .claude/skills/blender-export-pipelines/scripts/check_export.py -- --file modeles/fusil.glb --max-tris 1500 --max-materials 5 --require materials
# La scène pièce par pièce (pour savoir quelles pièces se superposent) : ATELIER_BLEND
ATELIER_BLEND=/tmp/fusil.blend python modeles/sources/fusil.py
```

Le 19 décembre, les six modèles passent les deux contrôles. Seule alerte restante : six paires de faces cachées dos à dos sur le fusil, là où deux pièces se touchent (un contact voulu).

## Provenance

| Modèle | Source | Triangles (dessin avant) | Fait le |
|---|---|---|---|
| `hache.glb` | `sources/hache.py` | 548 (104) | 19 décembre 2026 |
| `couteau.glb` | `sources/couteau.py` | 548 (100) | 19 décembre 2026 |
| `lampe.glb` | `sources/lampe.py` | 1 292 (214) | 19 décembre 2026 |
| `pistolet.glb` | `sources/pistolet.py` | 936 (308) | 19 décembre 2026 |
| `fusil.glb` | `sources/fusil.py` | 1 112 (336) | 19 décembre 2026 |
| `conserve.glb` | `sources/conserve.py` | 1 000 (144) | 19 décembre 2026 |

Tous sont des créations originales pour Walker Z, écrites en Python avec Blender 5.3.1 (module `bpy`). Aucun modèle, aucune texture ni aucun morceau ne vient d'ailleurs, et aucun n'a été produit par un générateur d'images ou de modèles.
