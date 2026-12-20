"""Canette de soda : fond bombé en aluminium, corps peint rouge à bande blanche, col rétréci, couvercle
serti, languette et ouverture. Même place que le dessin : posée, de y = 0 à 0,1235, rayon 0,0336."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

ALU = (0.72, 0.73, 0.76)
ROUGE = (0.8, 0.1, 0.15)
BLANC = (0.93, 0.93, 0.9)

vide()
# Le fond : l'anneau sur lequel elle tient, le dôme rentré.
tour([(0.012, 0.0), (0.006, 0.012), (0.001, 0.022), (0.0, 0.025), (0.003, 0.03), (0.008, 0.0336)], ALU, "metal", 20, ferme=False, lisse=50)
# Le corps peint : rouge, une vague blanche au milieu.
tour([(0.008, 0.0336), (0.04, 0.0336)], ROUGE, "lisse", 20, ferme=False, lisse=80)
tour([(0.04, 0.0336), (0.07, 0.0336)], BLANC, "lisse", 20, ferme=False, lisse=80)
tour([(0.07, 0.0336), (0.104, 0.0336)], ROUGE, "lisse", 20, ferme=False, lisse=80)
# Le col rétréci, le serti, le couvercle un peu creux.
tour([(0.104, 0.0336), (0.11, 0.031), (0.116, 0.0275), (0.1195, 0.0268), (0.1225, 0.0272), (0.1235, 0.026),
	(0.1228, 0.0245), (0.1202, 0.0238), (0.12, 0.0)], ALU, "metal", 20, ferme=False, lisse=45)
# La languette, son rivet, l'ouverture (encore fermée).
boite((0.012, 0.0012, 0.022), (0.0, 0.1222, 0.005), ALU, "metal", biseau=0.002)
tour([(0.1195, 0.0025), (0.1222, 0.0025)], ALU, "metal", 8)
boite((0.011, 0.0006, 0.013), (0.0, 0.1208, -0.0115), (0.45, 0.45, 0.48), "metal")
usure(0.04, 60.0)
exporter("soda")
