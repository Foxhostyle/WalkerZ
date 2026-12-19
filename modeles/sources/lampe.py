"""Lampe torche : culot moleté, corps à bagues de prise, tête évasée, verre et réflecteur, bouton rouge.
Même place que le dessin : debout, de y = 0 à 0,196, la lumière en haut, le bouton vers +z."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

CORPS = (0.2, 0.2, 0.22)
BAGUE = (0.3, 0.3, 0.32)
ROUGE = (0.75, 0.14, 0.1)

vide()
p = [(0.0, 0.0), (0.001, 0.015), (0.004, 0.0185)]
# Le culot moleté : de petites crêtes.
y = 0.006
while y < 0.024:
	p += [(y, 0.0188), (y + 0.003, 0.0198)]
	y += 0.006
p += [(0.026, 0.0186), (0.027, 0.0195)]
# Le corps, avec ses bagues de prise.
p += [(0.03, 0.0198)]
for yb in (0.034, 0.046, 0.058):
	p += [(yb, 0.0198), (yb + 0.001, 0.0207), (yb + 0.006, 0.0207), (yb + 0.007, 0.0198)]
p += [(0.118, 0.0198), (0.125, 0.021), (0.142, 0.0285), (0.148, 0.03), (0.19, 0.0302), (0.193, 0.0295), (0.195, 0.027)]
p += [(0.193, 0.0255), (0.19, 0.025)]
tour(p, CORPS, "lisse", 16, ferme=False, lisse=50)
# Le fond du culot et le réflecteur au fond de la tête.
tour([(0.0, 0.0), (0.0005, 0.015)], CORPS, "lisse", 16, ferme=False)
tour([(0.168, 0.006), (0.188, 0.025)], (0.8, 0.8, 0.82), "metal", 16, ferme=False, lisse=60)
tour([(0.168, 0.0), (0.168, 0.006)], (1.0, 0.95, 0.7), "lueur", 16, ferme=False)
# Le verre : un disque clair, la lumière derrière lui.
tour([(0.189, 0.0), (0.189, 0.0251)], (1.0, 0.95, 0.7), "lueur", 16, ferme=False)
# La bague de la tête, plus claire, et le bouton en caoutchouc.
tour([(0.1475, 0.0302), (0.152, 0.031), (0.157, 0.031), (0.1615, 0.0302)], BAGUE, "metal", 16, ferme=False)
boite((0.013, 0.024, 0.008), (0.0, 0.09, 0.0195), ROUGE, "mat", biseau=0.0025, segments=2)
usure(0.08, 30.0)
exporter("lampe")
