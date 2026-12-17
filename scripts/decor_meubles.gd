extends RefCounted
## Ce qui fait reconnaître un meuble de cuisine ou de chambre : les feux et la porte du four
## d'une cuisinière, les poignées d'un frigo, les portes d'un placard… Ces détails s'ajoutent au
## volume du meuble, dans le même chantier (donc dans le même maillage) : ils ne changent ni sa
## place ni sa taille.

const Geo := preload("res://scripts/vitrine/geo.gd")


## Le côté par où l'on se sert du meuble : à l'opposé du mur contre lequel il est posé.
## "b" : le bâtiment ({c, w, d}) ; un meuble carré regarde à l'opposé du mur le plus proche.
static func face(pos: Vector3, size: Vector3, b: Dictionary) -> Vector3:
	var c: Vector3 = b.get("c", pos)
	var vers_x := Vector3(-signf(pos.x - c.x) if absf(pos.x - c.x) > 0.01 else 1.0, 0.0, 0.0)
	var vers_z := Vector3(0.0, 0.0, -signf(pos.z - c.z) if absf(pos.z - c.z) > 0.01 else 1.0)
	if absf(size.x - size.z) > 0.05:
		return vers_z if size.x > size.z else vers_x
	var marge_x := float(b.get("w", 8.0)) / 2.0 - absf(pos.x - c.x)
	var marge_z := float(b.get("d", 8.0)) / 2.0 - absf(pos.z - c.z)
	return vers_z if marge_z <= marge_x else vers_x


## Ajoute les détails du meuble "genre" posé en "sol" (le centre de sa base), de taille "s",
## tourné vers "devant".
static func details(g: Geo, genre: String, sol: Vector3, s: Vector3, devant: Vector3) -> void:
	var cote := Vector3.UP.cross(devant)
	var base := Basis(cote, Vector3.UP, devant)
	var l := s.x if absf(devant.z) > 0.5 else s.z      # largeur, vue de face
	var p := (s.z if absf(devant.z) > 0.5 else s.x) / 2.0   # du centre à la façade
	var b := func(taille: Vector3, ou: Vector3, mat: String, teinte := Color.WHITE, chanfrein := 0.004) -> void:
		g.boite(taille, Transform3D(base, sol + base * ou), mat, teinte, chanfrein)
	match genre:
		"cuisiniere":
			# Quatre feux, le dosseret, les boutons, la porte du four avec sa vitre et sa barre.
			for u: float in [-1.0, 1.0]:
				for w: float in [-1.0, 1.0]:
					var feu := sol + base * Vector3(u * l * 0.23, s.y, w * p * 0.42 - 0.02)
					g.cylindre(feu, feu + Vector3(0.0, 0.012, 0.0), 0.085 if u * w > 0.0 else 0.065, 10, "fer", Color(1.2, 1.2, 1.2))
					g.cylindre(feu + Vector3(0.0, 0.012, 0.0), feu + Vector3(0.0, 0.016, 0.0), 0.035, 8, "fer_blanc", Color(0.5, 0.5, 0.5))
			b.call(Vector3(l, 0.1, 0.03), Vector3(0.0, s.y + 0.05, -p + 0.015), "email", Color(0.8, 0.8, 0.8))
			b.call(Vector3(l - 0.04, 0.09, 0.012), Vector3(0.0, s.y - 0.1, p + 0.004), "plastique_noir", Color.WHITE, 0.0)
			for k in 4:
				var bouton := sol + base * Vector3(-l * 0.33 + l * 0.22 * float(k), s.y - 0.1, p + 0.008)
				g.cylindre(bouton, bouton + devant * 0.022, 0.02, 8, "email", Color(0.85, 0.85, 0.82))
			b.call(Vector3(l - 0.08, s.y - 0.36, 0.014), Vector3(0.0, (s.y - 0.36) / 2.0 + 0.1, p + 0.005), "email", Color(0.7, 0.7, 0.7))
			b.call(Vector3(l - 0.22, s.y - 0.6, 0.016), Vector3(0.0, (s.y - 0.36) / 2.0 + 0.1, p + 0.006), "verre_sale", Color(0.2, 0.2, 0.22), 0.0)
			var barre := sol + base * Vector3(0.0, s.y - 0.22, p + 0.045)
			g.cylindre(barre - cote * (l * 0.36), barre + cote * (l * 0.36), 0.011, 6, "fer_blanc", Color(0.8, 0.8, 0.8))
			for u: float in [-1.0, 1.0]:
				b.call(Vector3(0.016, 0.016, 0.045), Vector3(u * l * 0.34, s.y - 0.22, p + 0.022), "fer_blanc", Color(0.8, 0.8, 0.8), 0.0)
		"frigo":
			# Deux portes, deux poignées du même côté.
			for y: Array in [[s.y * 0.68 + 0.06, minf(0.3, s.y * 0.2)], [s.y * 0.68 - 0.06 - 0.38, 0.38]]:
				b.call(Vector3(0.025, float(y[1]), 0.03), Vector3(l / 2.0 - 0.07, float(y[0]) + float(y[1]) / 2.0, p + 0.018), "fer_blanc", Color(0.8, 0.8, 0.8), 0.008)
		"placard", "evier":
			# Des portes : un joint tous les soixante centimètres, une poignée à chacune.
			var portes := maxi(1, int(round(l / 0.6)))
			var pas := l / float(portes)
			for k in portes:
				var u := -l / 2.0 + pas * (float(k) + 0.5)
				if k > 0:
					b.call(Vector3(0.008, s.y - 0.14, 0.008), Vector3(u - pas / 2.0, (s.y - 0.06) / 2.0, p + 0.002), "plastique_noir", Color.WHITE, 0.0)
				var bord := 1.0 if k % 2 == 0 else -1.0
				b.call(Vector3(0.016, 0.12, 0.022), Vector3(u + bord * (pas / 2.0 - 0.06), s.y - 0.26, p + 0.012), "fer_blanc", Color(0.8, 0.8, 0.8), 0.004)
			b.call(Vector3(l, 0.07, 0.01), Vector3(0.0, 0.035, p - 0.04), "plastique_noir", Color.WHITE, 0.0)
		"armoire", "casier":
			for u: float in [-1.0, 1.0]:
				b.call(Vector3(0.018, 0.16, 0.025), Vector3(u * 0.05, s.y * 0.52, p + 0.014), "fer_blanc", Color(0.8, 0.8, 0.8), 0.004)
			if genre == "casier":
				for k in 3:
					b.call(Vector3(l * 0.3, 0.012, 0.006), Vector3(-l * 0.25, s.y - 0.16 - 0.035 * float(k), p + 0.004), "plastique_noir", Color.WHITE, 0.0)
					b.call(Vector3(l * 0.3, 0.012, 0.006), Vector3(l * 0.25, s.y - 0.16 - 0.035 * float(k), p + 0.004), "plastique_noir", Color.WHITE, 0.0)
		"chevet":
			b.call(Vector3(l - 0.06, 0.006, 0.006), Vector3(0.0, s.y * 0.62, p + 0.003), "plastique_noir", Color.WHITE, 0.0)
			var bouton := sol + base * Vector3(0.0, s.y * 0.8, p)
			g.cylindre(bouton, bouton + devant * 0.025, 0.016, 8, "fer_blanc", Color(0.8, 0.75, 0.5))
			b.call(Vector3(l - 0.06, 0.006, 0.006), Vector3(0.0, s.y * 0.3, p + 0.003), "plastique_noir", Color.WHITE, 0.0)
