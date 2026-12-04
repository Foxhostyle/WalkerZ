extends SceneTree
## Dessine le plan d'un morceau de la carte dans une image : rues, bâtiments, bois et haies,
## zombies de départ.
## Usage : godot --headless --path . -s outils/plan_carte.gd -- x0 z0 x1 z1 metres_par_pixel fichier.png

const Layout := preload("res://scripts/layout.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var x0 := float(a[0]); var z0 := float(a[1]); var x1 := float(a[2]); var z1 := float(a[3])
	var pas := float(a[4])
	var img := Image.create(int((x1 - x0) / pas), int((z1 - z0) / pas), false, Image.FORMAT_RGB8)
	for j in img.get_height():
		for i in img.get_width():
			var x := x0 + (i + 0.5) * pas
			var z := z0 + (j + 0.5) * pas
			var e := absf(Layout.ecart_rue(x, z))
			var c := Color(0.42, 0.5, 0.33)
			if e < 3.0:
				c = Color(0.25, 0.25, 0.27)
			elif e < 4.3:
				c = Color(0.6, 0.6, 0.58)
			var b := Layout.batiment_ici(x, z)
			if not b.is_empty():
				c = Color(0.75, 0.45, 0.3) if b["genre"] == "maison" or b["genre"] == "pavillon" else Color(0.85, 0.75, 0.3)
			img.set_pixel(i, j, c)
	# Les arbres de la campagne : bois (vert sombre), haies (vert moyen).
	for dx in range(floori(x0 / Layout.DALLE), floori(x1 / Layout.DALLE) + 1):
		for dz in range(floori(z0 / Layout.DALLE), floori(z1 / Layout.DALLE) + 1):
			for arbre: Array in Layout.arbres_dalle(Vector2i(dx, dz)):
				var ai := int((float(arbre[0]) - x0) / pas)
				var aj := int((float(arbre[1]) - z0) / pas)
				var rayon := maxi(0, int(2.5 / pas)) if arbre[4] == "bois" else 0
				for di in range(-rayon, rayon + 1):
					for dj in range(-rayon, rayon + 1):
						if ai + di >= 0 and ai + di < img.get_width() and aj + dj >= 0 and aj + dj < img.get_height():
							img.set_pixel(ai + di, aj + dj, Color(0.16, 0.3, 0.16) if arbre[4] == "bois" else Color(0.26, 0.4, 0.2))
	var zs := Layout.zombies_campagne()
	zs.append_array(Layout.zombies_villes())
	zs.append_array(Layout.zombies_fermes())
	for z: Array in zs:
		var p: Vector3 = z[0]
		var i := int((p.x - x0) / pas)
		var j := int((p.z - z0) / pas)
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if i + d.x >= 0 and i + d.x < img.get_width() and j + d.y >= 0 and j + d.y < img.get_height():
				img.set_pixel(i + d.x, j + d.y, Color(0.9, 0.1, 0.1))
	img.save_png(a[5])
	quit()
