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


static func player_spawn(id: int) -> Vector3:
	return Vector3(float(id % 5) * 1.5 - 3.0, 0.2, 0.0)


## Position du centre d'un objet posé sur une surface.
static func _resting(type: String, surface: Vector3) -> Vector3:
	var size: Vector3 = Items.TYPES[type]["taille"]
	return surface + Vector3(0, size.y / 2.0, 0)
