"""Hache : manche en frêne ovale qui s'évase vers le pied, fer forgé en coin, tranchant affûté.
Même place que le dessin de decor_objets.gd : debout, le manche de y = 0 à 0,72, le fer vers -x."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *
from atelier import _biseau, _srgb

BOIS = (0.56, 0.4, 0.22)
FER = (0.3, 0.31, 0.33)
ACIER = (0.72, 0.73, 0.76)

vide()
# Le manche : ovale (plus large dans le sens du coup), un renflement au pied pour la main.
manche = tour([(0.0, 0.0), (0.004, 0.017), (0.012, 0.021), (0.03, 0.02), (0.06, 0.0155), (0.2, 0.0148),
	(0.45, 0.0138), (0.56, 0.0142), (0.62, 0.0155), (0.7, 0.0158), (0.712, 0.012), (0.716, 0.0)], BOIS, "mat", 14)
manche.scale = (1.0, 0.72, 1.0)    # aplati dans l'épaisseur du fer (y de Blender = z du jeu)
# Le fer, vu de profil : le talon carré côté +x, le tranchant en arc côté -x.
profil = [(0.026, 0.592), (0.026, 0.682), (-0.022, 0.688), (-0.05, 0.703), (-0.074, 0.722), (-0.088, 0.718),
	(-0.097, 0.7), (-0.101, 0.67), (-0.102, 0.64), (-0.1, 0.61), (-0.094, 0.582), (-0.084, 0.562), (-0.072, 0.556),
	(-0.05, 0.572), (-0.022, 0.586)]
fer = plaque(profil, 0.034, FER, "metal")
# Le coin : épais à l'œil, il s'amincit jusqu'au fil du tranchant.
me = fer.data
for v in me.vertices:
	x = v.co.x
	if x < -0.018:
		t = min(1.0, (-0.018 - x) / 0.082)
		v.co.y *= 1.0 - 0.9 * t
_biseau(fer, 0.0025, 2)
# Le fil affûté : une bande claire le long du tranchant (couleur par sommet, sur le fer lui-même).
attr = me.color_attributes["Col"]
for poly in me.polygons:
	for li in poly.loop_indices:
		if me.vertices[me.loops[li].vertex_index].co.x < -0.088:
			attr.data[li].color = (*[c for c in _srgb(ACIER)], 1.0)
# Le coin de serrage dans l'œil, et l'œil qui dépasse un peu du manche.
boite((0.034, 0.006, 0.006), (0.002, 0.716, 0.0), (0.45, 0.33, 0.17), "mat")
usure(0.1, 22.0)
exporter("hache")
