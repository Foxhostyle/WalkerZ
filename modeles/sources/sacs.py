"""Sacs : d'écolier, de randonnée, militaire (à dos) et de sport (en toile, couché).
Même place que les dessins : posés, le dos (les bretelles) vers -z, l'avant vers +z.
Toile souple et bombée, fermetures éclair qui suivent les arêtes, bretelles rembourrées, poches.
Écolier 0,3 × 0,42 × 0,18 ; randonnée 0,34 × 0,62 × 0,24 ; militaire 0,38 × 0,66 × 0,28 ; sport 0,6 × 0,28 × 0,28."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import bpy
import bmesh
from atelier import *

NOIR = (0.07, 0.07, 0.08)
ACIER = (0.72, 0.73, 0.76)
FER = (0.3, 0.31, 0.33)


def sombre(c, k):
	return tuple(x * (1.0 - k) for x in c)


def fermeture(taille, centre, qs, rayon, bombe, plis, decoupes, couleur=NOIR):
	"""Une fermeture éclair le long d'une rangée de sommets du volume (à moitié dans la toile), et son curseur."""
	pts = [sur_coussin(taille, centre, q, rayon, bombe, plis, decoupes) for q in qs]
	ruban(pts, 0.008, 0.008, couleur, "mat", segments=4, haut=(0, 1, 0))
	# Le curseur et sa tirette, pendue au premier tiers.
	a = pts[len(pts) // 3]
	boite((0.014, 0.0115, 0.014), a, ACIER, "metal")
	boite((0.008, 0.03, 0.003), (a[0], a[1] - 0.019, a[2] + 0.006), NOIR, "mat", rot=(0.25, 0, 0))


def sac_a_dos(nom, T, k, grand):
	vide()
	dos = -T[2] / 2.0
	p = T[2] * 0.72
	r = 0.05 if not grand else 0.06
	# Le corps : la grande poche, gonflée devant et dessus.
	tc = (T[0], T[1] * 0.9, p)
	cc = (0.0, T[1] * 0.45, dos + p / 2.0)
	bc = {"+z": 0.016, "+y": 0.012, "+x": 0.006, "-x": 0.006}
	coussin(tc, cc, k, "mat", r, bc, 0.0015)
	# Le dos rembourré, plus sombre.
	coussin((T[0] * 0.8, T[1] * 0.62, 0.026), (0.0, T[1] * 0.46, dos + 0.004), sombre(k, 0.45), "mat", 0.012, {"-z": 0.008}, decoupes=3)
	# La fermeture de la grande poche : du flanc gauche, par-dessus, au flanc droit.
	qs = [(-1, y, 1) for y in (-1 / 3, 0, 1 / 3, 2 / 3)] + [(x, 1, 1) for x in (-1, -2 / 3, -1 / 3, 0, 1 / 3, 2 / 3, 1)] + \
		[(1, y, 1) for y in (2 / 3, 1 / 3, 0, -1 / 3)]
	fermeture(tc, cc, qs, r, bc, 0.0015, 5)
	# La poche de devant, et sa fermeture sur l'arête du haut.
	tp = (T[0] * 0.72, T[1] * (0.36 if not grand else 0.34), T[2] * 0.3)
	cp = (0.0, T[1] * 0.26, T[2] / 2.0 - T[2] * 0.15)
	bp = {"+z": 0.01}
	coussin(tp, cp, sombre(k, 0.12), "mat", 0.03, bp, 0.001, decoupes=3)
	fermeture(tp, cp, [(x, 1, 1) for x in (-1, -0.5, 0, 0.5, 1)], 0.03, bp, 0.001, 3)
	haut = T[1] * 0.9 + 0.012
	if grand:
		# Le rabat du haut, bombé ; ses deux sangles qui descendent sur le devant, à boucles.
		tl = (T[0] * 1.02, T[1] * 0.14, p * 1.05)
		cl = (0.0, T[1] * 0.9, dos + p / 2.0 + 0.004)
		coussin(tl, cl, sombre(k, 0.2), "mat", 0.035, {"+y": 0.014, "+z": 0.01}, 0.001, decoupes=3)
		haut = T[1] * 0.97 + 0.014
		for s in (-1, 1):
			qx = s / 3.0
			# Sur le corps, la sangle suit une rangée de sommets ; sur le rabat, elle tombe au même x, entre
			# deux rangées (interpolées : la face du rabat est plane entre elles).
			bas = [sur_coussin(tc, cc, (qx, y, 1), r, bc, 0.0015, 5) for y in (1 / 3, 0)]
			x0 = bas[0][0]
			bl = {"+y": 0.014, "+z": 0.01}
			pts = []
			for (qy, qz) in ((1, 0.5), (1, 1), (0, 1)):
				a = sur_coussin(tl, cl, (0, qy, qz), 0.035, bl, 0.001, 3)
				e = sur_coussin(tl, cl, (s * 0.5, qy, qz), 0.035, bl, 0.001, 3)
				t = (x0 - a[0]) / (e[0] - a[0])
				pts.append(tuple(a[i] + (e[i] - a[i]) * t for i in range(3)))
			pts += bas
			pts = [(a[0], a[1], a[2] + 0.003) for a in pts]
			ruban(pts, 0.024, 0.004, NOIR, "mat")
			b = pts[-2]
			boite((0.032, 0.02, 0.008), (b[0], b[1] - 0.02, b[2] + 0.003), ACIER if nom == "sac_rando" else FER, "metal")
			# Les poches de côté, et la sangle de compression qui les serre.
			tps = (0.05, T[1] * 0.3, p * 0.6)
			cps = (s * (T[0] / 2.0 + 0.015), T[1] * 0.22, dos + p / 2.0)
			coussin(tps, cps, sombre(k, 0.16), "mat", 0.018, {("+x" if s > 0 else "-x"): 0.008}, decoupes=1)
			ruban([(s * (T[0] / 2.0 - 0.02), T[1] * 0.3, dos + p * 0.12), (s * (T[0] / 2.0 + 0.042), T[1] * 0.3, dos + p * 0.28),
				(s * (T[0] / 2.0 + 0.042), T[1] * 0.3, dos + p * 0.72), (s * (T[0] / 2.0 - 0.02), T[1] * 0.3, dos + p * 0.88)],
				0.006, 0.022, NOIR, "mat", haut=(0, 1, 0))
			# La ceinture, rembourrée, qui part du bas du dos.
			ruban(courbe([(s * T[0] * 0.18, T[1] * 0.07, dos - 0.012), (s * T[0] * 0.42, T[1] * 0.07, dos - 0.016),
				(s * (T[0] / 2.0 + 0.008), T[1] * 0.07, dos + 0.02), (s * (T[0] / 2.0 + 0.012), T[1] * 0.07, dos + 0.06)], 2),
				0.016, 0.07, sombre(k, 0.45), "mat", haut=(0, 1, 0))
		if nom == "sac_rando":
			# Le tapis de sol roulé, sanglé sous le sac.
			rouleau = tour([(-T[0] * 0.46, 0.0), (-T[0] * 0.46, 0.036), (-T[0] * 0.455, 0.04), (T[0] * 0.455, 0.04), (T[0] * 0.46, 0.036), (T[0] * 0.46, 0.0)],
				(0.3, 0.32, 0.36), "mat", 12, centre=(0.0, 0.055, dos + p + 0.03), rot=(0, 0, -math.pi / 2.0))
			for x in (-T[0] * 0.25, T[0] * 0.25):
				# En spirale : le bout repasse par-dessus le début, sans se confondre avec lui.
				pts = [(x, 0.055 + (0.0425 + 0.001 * i) * math.sin(i * 0.68), dos + p + 0.03 + (0.0425 + 0.001 * i) * math.cos(i * 0.68))
					for i in range(11)]
				ruban(pts, 0.004, 0.02, NOIR, "mat", haut=(1, 0, 0))
		else:
			# Les rangées de sangles cousues sur la poche de devant, pour y accrocher du matériel.
			for i in range(3):
				y = cp[1] - tp[1] * 0.3 + i * tp[1] * 0.25
				qy = (y - cp[1]) / (tp[1] / 2.0)
				# Entre deux rangées de sommets, la face est plane : la sangle y est posée à plat.
				q1 = 0.5 if qy > 0 else -0.5
				pts = []
				for x in (-0.5, 0, 0.5):
					m = sur_coussin(tp, cp, (x, 0, 1), 0.03, bp, 0.001, 3)
					e = sur_coussin(tp, cp, (x, q1, 1), 0.03, bp, 0.001, 3)
					t = (y - m[1]) / (e[1] - m[1])
					pts.append((m[0] + (e[0] - m[0]) * t, y, m[2] + (e[2] - m[2]) * t + 0.0015))
				ruban(pts, 0.004, 0.02, sombre(k, 0.25), "mat", haut=(0, 1, 0))
	# La poignée du haut, en sangle.
	ruban(courbe([(-0.035, haut - 0.012, dos + 0.03), (-0.022, haut + 0.012, dos + 0.03), (0.022, haut + 0.012, dos + 0.03),
		(0.035, haut - 0.012, dos + 0.03)], 3), 0.006, 0.024, NOIR, "mat", haut=(0, 0, 1))
	# Les bretelles rembourrées, et leurs sangles de réglage vers les coins du bas.
	for s in (-1, 1):
		pts = courbe([(s * T[0] * 0.18, T[1] * 0.86, dos + 0.012), (s * T[0] * 0.24, T[1] * 0.72, dos - 0.03),
			(s * T[0] * 0.28, T[1] * 0.45, dos - 0.04), (s * T[0] * 0.3, T[1] * 0.2, dos - 0.024)], 2)
		ruban(pts, 0.055, 0.014, sombre(k, 0.35), "mat", haut=(0, 0, 1))
		ruban([pts[-1], (s * T[0] * 0.38, T[1] * 0.08, dos - 0.008), (s * T[0] * 0.42, T[1] * 0.04, dos + 0.006)], 0.022, 0.004, NOIR, "mat", haut=(0, 0, 1))
		boite((0.03, 0.02, 0.008), (s * T[0] * 0.3, T[1] * 0.2 - 0.012, dos - 0.026), FER, "metal", rot=(0, 0, s * 0.3))
	usure(0.12, 14.0)
	exporter(nom)


def sac_sport(k):
	vide()
	T = (0.54, 0.25, 0.25)
	c = (-0.01, 0.131, 0.0)
	b = {"+y": 0.022}
	r = 0.1
	coussin(T, c, k, "mat", r, b, 0.0015)
	clair = (0.75, 0.75, 0.78)
	# La fermeture tout le long du dessus.
	fermeture(T, c, [(x, 1, 0) for x in (-2 / 3, -1 / 3, 0, 1 / 3, 2 / 3)], r, b, 0.0015, 5, clair)
	# Deux sangles claires qui font le tour du sac et montent en poignées.
	for x in (-0.14, 0.12):
		# Le tour de la section, de sommet en sommet (le carré [-1, 1]² parcouru par tiers).
		bord = [(-1 + i / 3, -1) for i in range(6)] + [(1, -1 + i / 3) for i in range(6)] + \
			[(1 - i / 3, 1) for i in range(6)] + [(-1, 1 - i / 3) for i in range(6)]
		bord.append(bord[0])
		pts = [sur_coussin(T, c, ((x - c[0]) / (T[0] / 2.0), qy, qz), r, b, 0.0015, 5) for (qz, qy) in bord]
		# Écarte la sangle de la toile : vers l'extérieur de la section.
		out = []
		for a in pts:
			dy, dz = a[1] - c[1], a[2] - c[2]
			l = math.hypot(dy, dz) or 1.0
			out.append((a[0], c[1] + dy * (1 + 0.004 / l), c[2] + dz * (1 + 0.004 / l)))
		ruban(out, 0.004, 0.03, clair, "mat", haut=(1, 0, 0))
	for z in (-1, 1):
		pts = courbe([(-0.14, 0.2, z * 0.11), (-0.1, 0.278, z * 0.05), (-0.04, 0.292, z * 0.012), (0.02, 0.292, z * 0.012), (0.08, 0.278, z * 0.05), (0.12, 0.2, z * 0.11)], 3)
		ruban(pts, 0.026, 0.006, clair, "mat", haut=(0, 0, z))
	# Le manchon de la poignée, qui réunit les deux sangles.
	fil([(-0.045, 0.292, 0.0), (0.025, 0.292, 0.0)], 0.02, NOIR, "lisse", 10)
	# La poche du bout, et sa fermeture.
	tb = (0.06, 0.14, 0.16)
	cb = (0.252, 0.125, 0.0)
	coussin(tb, cb, sombre(k, -0.6), "mat", 0.04, {"+x": 0.01}, decoupes=3)
	fermeture(tb, cb, [(1, 1, z) for z in (-0.5, 0, 0.5)], 0.04, {"+x": 0.01}, 0.0, 3, clair)
	usure(0.12, 14.0)
	exporter("sac_sport")


sac_a_dos("sac_ecole", (0.3, 0.42, 0.18), (0.2, 0.3, 0.6), False)
sac_a_dos("sac_rando", (0.34, 0.62, 0.24), (0.75, 0.4, 0.12), True)
sac_a_dos("sac_militaire", (0.38, 0.66, 0.28), (0.3, 0.33, 0.2), True)
sac_sport((0.12, 0.12, 0.14))
