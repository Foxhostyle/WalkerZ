# Skills du projet

Ces dossiers sont copiés tels quels du pack **awesome-gamedev-agent-skills**
(https://github.com/gamedev-skills/awesome-gamedev-agent-skills), sous licence Apache 2.0
(`LICENSE-gamedev-skills`, `NOTICE-gamedev-skills`).

- Version copiée : commit `38c4a0267b7fc7e454a53186992ba30d209f04ac` du 7 décembre 2026.
- Copiés le 9 décembre 2026, sans modification.
- Avant la copie : recherche de commandes à risque, de liens sortants et de caractères cachés
  dans tous les fichiers (rien trouvé) ; lecture complète des skills audio, multijoueur,
  tests sans fenêtre et 3D ; lecture des scripts fournis. Les autres skills ont été survolés.

## Sélection

Sur les 79 skills du pack, 19 sont gardés :

- **Godot 4.7** (13) : `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`,
  `godot-physics`, `godot-ui-control`, `godot-animation`, `godot-shaders`,
  `godot-3d-essentials`, `godot-resources`, `godot-audio`, `godot-multiplayer`,
  `godot-export`, `godot-gdscript-headless-testing`.
- **Métier** (4) : `audio-design`, `performance-optimization`, `game-feel`, `game-ai`.
- **Genre** (1) : `survival-crafting`.
- **Images et modèles** (1) : `create-game-assets` (ajouté le 19 décembre pour les modèles faits avec Blender ;
  sa partie 3D est `references/three-d-pipeline.md`, ses scripts ne font que lire des images avec Pillow).

Laissés de côté : les autres moteurs, la 2D, les tuiles et C#, qui ne concernent pas Walker Z.
Certains skills renvoient à des skills non copiés (`camera-systems`, `save-systems`…) : ces
renvois ne mènent nulle part ici.

## Mettre à jour

Recopier les mêmes dossiers depuis une version plus récente du pack, relire ce qui a changé,
puis mettre à jour le commit et la date ci-dessus.

## Skills Blender (autre source)

Dix skills viennent de [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills)
(licence MIT, `LICENSE-blender-skills`), copiés le 19 décembre 2026 depuis le commit
`164b01d` (16 décembre 2026), pour Blender 5.2 et 5.3 : `blender-core`, `blender-asset-qa`,
`blender-hardsurface-modeling`, `blender-export-pipelines`, `blender-game-optimization`,
`blender-pbr-materials`, `blender-texture-baking`, `blender-retopology-uv`,
`blender-character-rigging`, `blender-animation`. Les dix-huit autres du dépôt (sculpture,
vidéo, cheveux, simulation…) ne servent pas ici ; `blender-addon-development` est laissé de
côté (il lance Blender pour empaqueter une extension). Les dossiers `agents/` sont retirés.

Relecture : aucun accès au réseau dans les scripts ; seul `run_in_blender.py` lance un
programme, Blender lui-même. Leurs renvois à `shared/` et aux skills non copiés ne mènent nulle part.

**Lancer leurs outils ici.** Leur lanceur attend l'exécutable Blender ; nous n'avons que le
module Python (`pip install bpy`). `modeles/sources/outil_skill.py` fait le même travail :

```bash
python modeles/sources/outil_skill.py modeles/pistolet.glb .claude/skills/blender-asset-qa/scripts/qa_check.py -- --eps 0.0001 --tol 0.0005 --no-uv
```

Pour nos petits objets, `--eps` (1 mm par défaut) doit descendre au dixième de millimètre, et
`--no-uv` : nos modèles n'ont pas de texture.

## Personnages (19 décembre 2026)

Les skills Blender ci-dessus savent gréer, lier la peau, poser et contrôler un personnage
(`blender-character-rigging`, `blender-asset-qa`), mais aucun ne fabrique un corps sans
interface. Deux skills sont ajoutés :

- `blender-clothing`, du même dépôt EL4CTEO (même commit, MIT) : vêtements qui suivent le corps,
  poids transférés, faces cachées. Script relu (aucun accès réseau, aucun programme lancé).
- `character-artist`, de [arjun988/blender-skills](https://github.com/arjun988/blender-skills)
  (commit `7b6c2b1`, licence MIT, `LICENSE-arjun988-blender-skills`) : méthode de modélisation
  (proportions en têtes, boucles aux articulations, visage). Texte seulement, aucun script.

Pistes regardées et écartées : [HUNGPHAM789/claude-blender-lowpoly-humanoid](https://github.com/HUNGPHAM789/claude-blender-lowpoly-humanoid)
(MIT, personnages par sections transversales, sans visage : seule l'idée des sections a servi,
rien n'est copié) ; MPFB2 / MakeHuman (greffon Blender qui importe des corps tout faits, contraire
à la règle « tout est fabriqué par le code »).

Recherche du 19 décembre (personnages et animaux qui jurent avec le décor) : aucun skill sérieux
ne fabrique un humain ou un animal réaliste sans sculpture ni corps importé. Trouvés et non
copiés : `blender-hair-grooming` d'EL4CTEO (cheveux en courbes ou en cartes, utile pour plus tard),
`godot-shaders-vfx` d'[EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills) (Godot 4.8 :
vérifie les shaders sans fenêtre), `godot-3d-materials` de *thedivergentai/gd-agentic-skills*
(peau en mode « skin », non relu). La matière « vivante » a été écrite à la main sur le modèle
des matières du décor (`scripts/vitrine/matieres.gd`).
