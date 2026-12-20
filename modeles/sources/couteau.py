"""Couteau de cuisine : manche noir à trois rivets, mitre d'acier, lame qui s'amincit jusqu'au fil.
Même place que le dessin : debout, le manche de y = 0 à 0,115, la lame jusqu'à 0,32, le dos vers -x."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

NOIR = (0.07, 0.07, 0.08)
ACIER = (0.72, 0.73, 0.76)
LAME = (0.8, 0.8, 0.85)

vide()
# Le manche : arrondi, un peu plus épais au milieu, le talon relevé.
manche = plaque([(-0.012, 0.0), (0.011, 0.002), (0.013, 0.03), (0.0125, 0.085), (0.0115, 0.108), (-0.0125, 0.108),
	(-0.0135, 0.06), (-0.0135, 0.02), (-0.015, 0.004)], 0.018, NOIR, "lisse", 0.006, 3)
for y in (0.022, 0.055, 0.088):
	tube((0.0, y, -0.0094), (0.0, y, 0.0094), 0.0036, ACIER, "metal", 10)
# La mitre, entre le manche et la lame.
plaque([(-0.0135, 0.106), (0.0125, 0.106), (0.016, 0.118), (-0.0155, 0.118)], 0.011, ACIER, "metal", 0.0015, 2)
# La lame : le dos droit, le fil qui remonte vers la pointe.
lame = plaque([(-0.0155, 0.117), (0.017, 0.117), (0.0178, 0.16), (0.0172, 0.22), (0.0148, 0.26), (0.0105, 0.29),
	(0.004, 0.31), (-0.008, 0.318), (-0.0155, 0.32), (-0.0158, 0.22)], 0.0026, LAME, "metal")
amincir(lame, 0, 0.002, 0.016, 2, 0.15)
colorer(lame, lambda co: co.x > 0.0135, (0.9, 0.9, 0.93))
usure(0.06, 40.0)
exporter("couteau")
