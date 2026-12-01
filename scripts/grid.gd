extends RefCounted
## Règles de la grille d'inventaire, partagées par l'hôte (qui décide) et l'affichage.
## Un objet rangé est décrit par : {uid, type, slot, x, y, rot}
##   slot : "sac" (dans la grille) ou "main" (tenu en main)
##   rot  : vrai si l'objet est pivoté d'un quart de tour

const Items := preload("res://scripts/items.gd")

const COLS := 7
const ROWS := 5


## Nombre de cases occupées (largeur, hauteur), en tenant compte de la rotation.
static func footprint(type: String, rot: bool) -> Vector2i:
	var cases: Vector2i = Items.TYPES[type]["cases"]
	if rot:
		return Vector2i(cases.y, cases.x)
	return cases


## Vrai si l'objet tient à cet endroit sans dépasser ni chevaucher un autre objet.
static func can_place(items: Array, type: String, x: int, y: int, rot: bool, ignore_uid := -1) -> bool:
	var s := footprint(type, rot)
	if x < 0 or y < 0 or x + s.x > COLS or y + s.y > ROWS:
		return false
	for it in items:
		if it["slot"] != "sac" or int(it["uid"]) == ignore_uid:
			continue
		var o := footprint(it["type"], it["rot"])
		var ox := int(it["x"])
		var oy := int(it["y"])
		if x < ox + o.x and ox < x + s.x and y < oy + o.y and oy < y + s.y:
			return false
	return true


## Première place libre pour cet objet : {x, y, rot}, ou {} s'il n'y en a pas.
static func find_spot(items: Array, type: String) -> Dictionary:
	for rot in [false, true]:
		for y in ROWS:
			for x in COLS:
				if can_place(items, type, x, y, rot):
					return {"x": x, "y": y, "rot": rot}
	return {}
