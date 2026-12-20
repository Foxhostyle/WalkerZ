"""Lance un outil des skills Blender (.claude/skills/blender-*/scripts/) avec le module bpy,
à la place de l'exécutable Blender qu'attend leur lanceur (run_in_blender.py).

  python modeles/sources/outil_skill.py FICHIER OUTIL -- ARGUMENTS
  FICHIER : un .glb (importé dans une scène vide), un .blend, ou « - » pour une scène vide.
  ex. : python modeles/sources/outil_skill.py modeles/hache.glb .claude/skills/blender-asset-qa/scripts/qa_check.py --
"""
import os
import runpy
import sys

import bpy

i = sys.argv.index("--")
fichier, outil, args = sys.argv[1], sys.argv[2], sys.argv[i + 1:]
if fichier.endswith(".glb"):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	bpy.ops.import_scene.gltf(filepath=fichier)
elif fichier != "-":
	bpy.ops.wm.open_mainfile(filepath=fichier)
sys.argv = [outil, "--"] + args
sys.path.insert(0, os.path.dirname(os.path.abspath(outil)))
runpy.run_path(outil, run_name="__main__")
