extends RefCounted
## Plan du quartier : maisons, butin de départ, points d'apparition.
## Le décor est le même chez tous les joueurs ; le butin de départ n'est tiré qu'une fois,
## par l'hôte, à la création du monde.

const Items := preload("res://scripts/items.gd")

const HOUSE_W := 8.0
const HOUSE_D := 8.0
const HOUSE_H := 3.0
const WALL := 0.2
const DOOR_W := 1.2
const DOOR_H := 2.1

const ZOMBIE_SPAWN := Vector3(22, 0, 2)
const LOOT_TYPES := ["conserve", "eau", "bandage", "piles", "antibiotiques", "allumettes", "desinfectant", "attelle"]


static func house_centers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cz: float in [10.0, -10.0]:
		for cx: float in [-12.0, 0.0, 12.0]:
			out.append(Vector3(cx, 0, cz))
	return out


## Direction de la rue vue depuis le centre de la maison (+1 ou -1 sur l'axe z).
static func street_dir(c: Vector3) -> float:
	return -signf(c.z)


static func table_pos(c: Vector3) -> Vector3:
	return Vector3(c.x - 2.0, 0.4, c.z - street_dir(c) * 2.0)


static func shelf_pos(c: Vector3) -> Vector3:
	return Vector3(c.x + 1.5, 0.9, c.z - street_dir(c) * 3.6)


## Butin présent à la création du monde : [{type, pos}].
static func initial_items() -> Array:
	var out := []
	var houses := house_centers()
	for index in houses.size():
		var c := houses[index]
		var table := table_pos(c)
		var shelf := shelf_pos(c)
		var spots: Array[Vector3] = [
			Vector3(table.x - 0.4, 0.8, table.z),
			Vector3(table.x + 0.4, 0.8, table.z),
			Vector3(shelf.x, 1.8, shelf.z),
			Vector3(c.x + 3.0, 0.0, c.z + street_dir(c) * 2.5),
		]
		for slot in spots.size():
			var type: String = LOOT_TYPES[(index * 3 + slot * 5) % LOOT_TYPES.size()]
			out.append({"type": type, "pos": _resting(type, spots[slot])})
	# La batte : par terre, juste à droite en entrant dans la maison en face du point de départ.
	out.append({"type": "batte", "pos": _resting("batte", Vector3(1.3, 0.0, -6.7))})
	return out


# --- Murs, portes et fenêtres ---
# Chaque maison a une porte et cinq fenêtres. Leur place est la même chez tous les joueurs ;
# leur état (ouverte, verrouillée, vitre cassée, planches) est tenu par l'hôte.
# Un mur a son repère : x le long du mur (u, à partir d'un coin), y vers le haut (v),
# z vers l'extérieur ; l'origine est au sol, au milieu de l'épaisseur.

const MURS := ["facade", "fond", "est", "ouest"]
const PORTE_PV := 100          # ce qu'une porte encaisse avant de céder
const PLANCHES_MAX := 3


## Repère de la maison : centre au sol, façade (porte) vers +z.
static func repere_maison(c: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY if street_dir(c) > 0.0 else Basis(Vector3.UP, PI), c)


static func longueur_mur(mur: String) -> float:
	return HOUSE_W + WALL if mur == "facade" or mur == "fond" else HOUSE_D - WALL


static func repere_mur(c: Vector3, mur: String) -> Transform3D:
	var lf := HOUSE_W + WALL
	var ls := HOUSE_D - WALL
	var o := repere_maison(c)
	match mur:
		"facade":
			return o * Transform3D(Basis.IDENTITY, Vector3(-lf / 2.0, 0, HOUSE_D / 2.0))
		"fond":
			return o * Transform3D(Basis(Vector3.UP, PI), Vector3(lf / 2.0, 0, -HOUSE_D / 2.0))
		"est":
			return o * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(HOUSE_W / 2.0, 0, ls / 2.0))
	return o * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-HOUSE_W / 2.0, 0, -ls / 2.0))


## Les ouvertures d'une maison : [{id, type, maison, mur, u0, u1, v0, v1}], rangées par mur
## dans le sens des u croissants. type : "porte" ou "fenetre".
static func ouvertures(index: int) -> Array:
	var c := house_centers()[index]
	var lf := HOUSE_W + WALL
	var ls := HOUSE_D - WALL
	var etagere := repere_maison(c).affine_inverse() * shelf_pos(c)
	# La fenêtre du fond évite l'étagère ; celles des côtés varient d'une maison à l'autre.
	var u_fond := lf / 2.0 + signf(etagere.x) * 2.1 - 0.5
	var u_est := ls / 2.0 - 0.5 + (float((index * 37 + 11) % 21) / 10.0 - 1.0)
	var u_ouest := ls / 2.0 - 0.5 + (float((index * 53 + 5) % 21) / 10.0 - 1.0)
	var out := [
		{"type": "fenetre", "mur": "facade", "u0": 1.25, "u1": 2.35},
		{"type": "porte", "mur": "facade", "u0": lf / 2.0 - DOOR_W / 2.0, "u1": lf / 2.0 + DOOR_W / 2.0},
		{"type": "fenetre", "mur": "facade", "u0": lf - 2.35, "u1": lf - 1.25},
		{"type": "fenetre", "mur": "fond", "u0": u_fond, "u1": u_fond + 1.0},
		{"type": "fenetre", "mur": "est", "u0": u_est, "u1": u_est + 1.0},
		{"type": "fenetre", "mur": "ouest", "u0": u_ouest, "u1": u_ouest + 1.0},
	]
	for k in out.size():
		var o: Dictionary = out[k]
		o["id"] = index * 10 + k
		o["maison"] = index
		o["v0"] = 0.0 if o["type"] == "porte" else 0.95
		o["v1"] = DOOR_H if o["type"] == "porte" else 2.15
	return out


static func toutes_ouvertures() -> Array:
	var out := []
	for index in house_centers().size():
		out.append_array(ouvertures(index))
	return out


## Milieu d'une ouverture, dans le monde (au milieu de l'épaisseur du mur, à mi-hauteur).
static func centre_ouverture(o: Dictionary) -> Vector3:
	var c := house_centers()[int(o["maison"])]
	return repere_mur(c, o["mur"]) * Vector3((float(o["u0"]) + float(o["u1"])) / 2.0, (float(o["v0"]) + float(o["v1"])) / 2.0, 0.0)


## Direction qui sort de la maison par cette ouverture.
static func dehors(o: Dictionary) -> Vector3:
	var c := house_centers()[int(o["maison"])]
	return repere_mur(c, o["mur"]).basis.z


## État d'une ouverture à la création du monde.
##   porte : {ouverte, verrou, pv} ; pv à 0 : défoncée, elle ne ferme plus
##   fenêtre : {vitre, planches}
static func etat_initial(o: Dictionary) -> Dictionary:
	var index := int(o["maison"])
	if o["type"] == "porte":
		# La maison d'en face du point de départ (4) et deux autres sont ouvertes ; une est verrouillée.
		return {"ouverte": index == 1 or index == 4 or index == 5, "verrou": index == 0, "pv": PORTE_PV}
	var condamnee := (int(o["id"]) * 7) % 10 < 3
	return {"vitre": true, "planches": PLANCHES_MAX if condamnee else 0}


static func player_spawn(id: int) -> Vector3:
	return Vector3(float(id % 5) * 1.5 - 3.0, 0.2, 0.0)


## Position du centre d'un objet posé sur une surface.
static func _resting(type: String, surface: Vector3) -> Vector3:
	var size: Vector3 = Items.TYPES[type]["taille"]
	return surface + Vector3(0, size.y / 2.0, 0)
