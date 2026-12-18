extends RefCounted
## Règles de l'inventaire, partagées par l'hôte (qui décide) et l'affichage.
## On ne range que dans ce qu'on porte : les poches du pantalon, celles de la veste, les
## compartiments du sac qu'on a sur le dos ou à la taille, et ceux d'un sac tenu à la main.
## Chaque poche est une petite grille (voir Items.CONTENANTS).
##
## Un objet de l'inventaire : {uid, type, slot, dans, poche, x, y, rot, etat}
##   slot  : "main" (main droite, la main forte : on frappe d'abord avec elle), "main2" (main
##           gauche ; on frappe et on éclaire avec l'une ou l'autre, voir striking),
##           "porte" (vêtement ou sac porté), "poche" (rangé)
##   dans  : pour "poche", l'uid du vêtement ou du sac qui le contient ; PANTALON pour le pantalon
##   poche : numéro du compartiment dans ce contenant
##   x, y, rot : case du coin haut-gauche, et vrai si l'objet est pivoté d'un quart de tour
##
## Un sac posé au sol garde ce qu'il contient dans son état : etat["contenu"] (voir pack).

const Items := preload("res://scripts/items.gd")

const PANTALON := -1
const AUCUN := -999
const MAINS := ["main", "main2"]
## Ce qu'on tient à bout de bras pèse plus que ce qu'on a sur le dos ; un vêtement porté, moins.
const POIDS_MAIN := 1.25
const POIDS_VETEMENT := 0.5


## Nombre de cases occupées (largeur, hauteur), en tenant compte de la rotation.
static func footprint(type: String, rot: bool) -> Vector2i:
	var cases: Vector2i = Items.TYPES[type]["cases"]
	if rot:
		return Vector2i(cases.y, cases.x)
	return cases


## Un objet long (batte, hache, planche, lance) : aucune poche ordinaire n'en veut.
static func is_long(type: String) -> bool:
	var cases: Vector2i = Items.TYPES[type]["cases"]
	return maxi(cases.x, cases.y) >= 4


## Longueur de l'objet, en mètres.
static func length(type: String) -> float:
	var t: Vector3 = Items.TYPES[type]["taille"]
	return maxf(t.x, maxf(t.y, t.z))


## Compartiments d'un type de contenant ([] si ce n'en est pas un).
static func pockets(type: String) -> Array:
	if not Items.CONTENANTS.has(type):
		return []
	return Items.CONTENANTS[type]["poches"]


static func find(inv: Array, uid: int) -> Dictionary:
	for it: Dictionary in inv:
		if int(it["uid"]) == uid:
			return it
	return {}


## Ce qui est rangé dans ce contenant.
static func contents(inv: Array, uid: int) -> Array:
	var out := []
	for it: Dictionary in inv:
		if it["slot"] == "poche" and int(it.get("dans", PANTALON)) == uid:
			out.append(it)
	return out


## Les contenants où l'on peut ranger, dans l'ordre où on les remplit : [{uid, type, slot}].
## Le pantalon d'abord, puis les vêtements à poches, les sacs portés, enfin un sac tenu en main.
static func containers(inv: Array) -> Array:
	var out := [{"uid": PANTALON, "type": "pantalon", "slot": "porte"}]
	var sacs := []
	var tenus := []
	for it: Dictionary in inv:
		if not Items.is_container(it["type"]):
			continue
		var c := {"uid": int(it["uid"]), "type": it["type"], "slot": it["slot"]}
		if it["slot"] == "porte":
			if Items.is_bag(it["type"]):
				# La banane avant le sac à dos.
				if Items.CONTENANTS[it["type"]]["place"] == "dos":
					sacs.push_back(c)
				else:
					sacs.push_front(c)
			else:
				out.append(c)
		elif MAINS.has(it["slot"]):
			tenus.append(c)
	return out + sacs + tenus


## Type du contenant "dans" si on peut y ranger en ce moment, "" sinon.
static func container_type(inv: Array, dans: int) -> String:
	if dans == PANTALON:
		return "pantalon"
	var it := find(inv, dans)
	if it.is_empty() or not Items.is_container(it["type"]):
		return ""
	if it["slot"] != "porte" and not MAINS.has(it["slot"]):
		return ""
	return it["type"]


## Vrai si ce genre d'objet a le droit d'aller dans ce compartiment, quelle que soit la place libre.
static func fits_kind(type: String, compartiment: Dictionary) -> bool:
	if not Items.stowable(type):
		return false    # trop lourd pour une main : ni poche, ni sac, ni sangle
	if is_long(type):
		return float(compartiment.get("long", 0.0)) >= length(type)
	return not compartiment.get("sangle", false)


## Vrai si l'objet tient à cet endroit : le contenant est sur soi, le compartiment existe et
## accepte ce genre d'objet, rien ne dépasse ni ne chevauche. "ignore_uid" : l'objet qu'on
## déplace. Un sac ou une veste dont les poches ne sont pas vides ne se range nulle part.
static func can_place(inv: Array, type: String, dans: int, poche: int, x: int, y: int, rot: bool, ignore_uid := AUCUN) -> bool:
	if not Items.TYPES.has(type) or dans == ignore_uid:
		return false
	var comps := pockets(container_type(inv, dans))
	if poche < 0 or poche >= comps.size():
		return false
	var comp: Dictionary = comps[poche]
	if not fits_kind(type, comp):
		return false
	if ignore_uid != AUCUN and not contents(inv, ignore_uid).is_empty():
		return false
	var s := footprint(type, rot)
	var cases: Vector2i = comp["cases"]
	if x < 0 or y < 0 or x + s.x > cases.x or y + s.y > cases.y:
		return false
	for it: Dictionary in inv:
		if it["slot"] != "poche" or int(it["uid"]) == ignore_uid:
			continue
		if int(it.get("dans", PANTALON)) != dans or int(it.get("poche", 0)) != poche:
			continue
		var o := footprint(it["type"], it["rot"])
		var ox := int(it["x"])
		var oy := int(it["y"])
		if x < ox + o.x and ox < x + s.x and y < oy + o.y and oy < y + s.y:
			return false
	return true


## Première place libre dans un contenant précis : {dans, poche, x, y, rot}, ou {}.
static func find_spot_in(inv: Array, type: String, dans: int, ignore_uid := AUCUN) -> Dictionary:
	var comps := pockets(container_type(inv, dans))
	for poche in comps.size():
		var cases: Vector2i = comps[poche]["cases"]
		for rot: bool in [false, true]:
			for y in cases.y:
				for x in cases.x:
					if can_place(inv, type, dans, poche, x, y, rot, ignore_uid):
						return {"dans": dans, "poche": poche, "x": x, "y": y, "rot": rot}
	return {}


## Première place libre sur soi pour cet objet : {dans, poche, x, y, rot}, ou {} s'il n'y en a pas.
static func find_spot(inv: Array, type: String, ignore_uid := AUCUN) -> Dictionary:
	for c: Dictionary in containers(inv):
		var spot := find_spot_in(inv, type, int(c["uid"]), ignore_uid)
		if not spot.is_empty():
			return spot
	return {}


## Ce qui est tenu dans cette main ("main" ou "main2"), ou {}.
static func held(inv: Array, main := "main") -> Dictionary:
	for it: Dictionary in inv:
		if it["slot"] == main:
			return it
	return {}


## Une main libre pour cet objet : la gauche d'abord (la droite sert à frapper), "" s'il n'y en
## a pas. Ce qui se tient à deux mains occupe les deux : il faut qu'elles soient vides, et tant
## qu'on le tient, aucune main n'est libre.
static func free_hand(inv: Array, type := "") -> String:
	var droite := held(inv, "main")
	var gauche := held(inv, "main2")
	# Deux planches se portent en fagot, à pleins bras (Items.bundles) : la seconde rejoint la première.
	if not droite.is_empty() and gauche.is_empty() and Items.bundles(droite["type"], type):
		return "main2"
	if not gauche.is_empty() and droite.is_empty() and Items.bundles(gauche["type"], type):
		return "main"
	if both_hands_taken(inv):
		return ""
	if Items.two_handed(type):
		return "main" if droite.is_empty() and gauche.is_empty() else ""
	if gauche.is_empty():
		return "main2"
	if droite.is_empty():
		return "main"
	return ""


## Vrai si l'on tient quelque chose qui demande les deux mains.
static func both_hands_taken(inv: Array) -> bool:
	for main: String in MAINS:
		var it := held(inv, main)
		if not it.is_empty() and Items.two_handed(it["type"]):
			return true
	return false


## Pourquoi cet objet ("uid" : le sien s'il est déjà sur soi) ne peut pas aller dans cette main
## ("" s'il le peut). On ne compte pas l'objet lui-même s'il est déjà dans une main.
static func hand_error(inv: Array, type: String, main: String, uid := AUCUN) -> String:
	if not MAINS.has(main):
		return "Ce n'est pas une main."
	var autre: String = "main2" if main == "main" else "main"
	var ici := held(inv, main)
	var la := held(inv, autre)
	if not ici.is_empty() and int(ici["uid"]) == uid:
		return ""
	if not la.is_empty() and int(la["uid"]) == uid:
		la = {}
	if not ici.is_empty():
		return "Tu as déjà quelque chose dans cette main."
	if not la.is_empty() and Items.bundles(la["type"], type):
		return ""
	if not la.is_empty() and Items.two_handed(la["type"]):
		return "Tes deux mains sont prises : %s ne se tient pas d'une seule." % Items.nom(la["type"]).to_lower()
	if Items.two_handed(type) and not la.is_empty():
		return "Il te faut les deux mains pour ça."
	return ""


## Échange ce que tiennent les deux mains. Renvoie faux s'il n'y a rien à échanger.
static func swap_hands(inv: Array) -> bool:
	var droite := held(inv, "main")
	var gauche := held(inv, "main2")
	if droite.is_empty() and gauche.is_empty():
		return false
	if not droite.is_empty():
		droite["slot"] = "main2"
	if not gauche.is_empty():
		gauche["slot"] = "main"
	return true


## Vrai si une des deux mains tient un objet de ce type.
static func holds(inv: Array, type: String) -> bool:
	for it: Dictionary in inv:
		if MAINS.has(it.get("slot", "")) and it["type"] == type:
			return true
	return false


## L'arme avec laquelle on frappe : celle de la main droite (la main forte) d'abord, sinon celle
## de la main gauche. {} : on cogne du poing.
static func striking(inv: Array) -> Dictionary:
	for main: String in MAINS:
		var it := held(inv, main)
		if not it.is_empty() and Items.is_weapon(it["type"]):
			return it
	return {}


## Vrai si l'on peut porter un coup : pas quand les deux mains portent une charge qui n'est pas
## une arme (une planche, une caisse, un grand sac).
static func can_strike(inv: Array) -> bool:
	return not striking(inv).is_empty() or not both_hands_taken(inv)


## La lumière qu'on tient (lampe, torche), dans une main ou dans l'autre, ou {}.
static func held_light(inv: Array) -> Dictionary:
	for main: String in MAINS:
		var it := held(inv, main)
		if not it.is_empty() and Items.TYPES[it["type"]].has("lumiere"):
			return it
	return {}


## Ce que les autres voient de quelqu'un : ce qu'il tient dans chaque main, le sac qu'il a sur
## le dos, la lumière allumée. {main, main2, sac, lampe}. "allumee" : l'hôte dit si elle l'est.
static func appearance(inv: Array, allumee := false) -> Dictionary:
	var vu := {"main": "", "main2": "", "sac": "", "lampe": false}
	for it: Dictionary in inv:
		if MAINS.has(it["slot"]):
			vu[it["slot"]] = it["type"]
		elif it["slot"] == "porte" and Items.is_bag(it["type"]) and Items.CONTENANTS[it["type"]]["place"] == "dos":
			vu["sac"] = it["type"]
	vu["lampe"] = allumee and not held_light(inv).is_empty()
	return vu


## Décide où va un objet qu'on reçoit ou qu'on ramasse, et l'écrit dans "entry" (slot, dans,
## poche, x, y, rot). Renvoie faux s'il n'y a de place nulle part.
##   plein   : c'est un sac ou une veste aux poches pleines : il ne se range pas, il se porte ou se tient
##   habille : un vêtement s'enfile tout de suite si on n'en porte pas de pareil
##   mains   : à défaut de poche, l'objet va dans une main libre
## Une arme va dans la main droite si elle est vide ; un sac s'enfile si la place est libre.
static func place_new(inv: Array, entry: Dictionary, plein := false, habille := false, mains := true) -> bool:
	var type: String = entry["type"]
	if Items.is_weapon(type) and held(inv, "main").is_empty() and hand_error(inv, type, "main") == "":
		entry["slot"] = "main"
		return true
	if (Items.is_bag(type) or (plein and Items.is_wearable(type)) or (habille and Items.is_clothing(type))) and wear_error(inv, entry) == "":
		entry["slot"] = "porte"
		return true
	if not plein:
		var spot := find_spot(inv, type)
		if not spot.is_empty():
			entry["slot"] = "poche"
			entry.merge(spot, true)
			return true
	var main := free_hand(inv, type) if mains else ""
	if main != "":
		entry["slot"] = main
		return true
	return false


## Pourquoi on ne peut pas enfiler cet objet ("" si on peut) : un seul vêtement de chaque
## sorte, un seul sac sur le dos, une seule sacoche à la taille.
static func wear_error(inv: Array, it: Dictionary) -> String:
	var type: String = it["type"]
	if not Items.is_wearable(type):
		return "Ça ne se porte pas."
	for other: Dictionary in inv:
		if other["slot"] != "porte" or int(other["uid"]) == int(it["uid"]):
			continue
		if Items.is_bag(type):
			if Items.is_bag(other["type"]) and Items.CONTENANTS[other["type"]]["place"] == Items.CONTENANTS[type]["place"]:
				return "Tu as déjà un sac sur le dos." if Items.CONTENANTS[type]["place"] == "dos" else "Tu en portes déjà une à la taille."
		elif other["type"] == type:
			return "Tu en portes déjà."
	return ""


## Vrai si un sac est porté sur le dos.
static func has_backpack(inv: Array) -> bool:
	for it: Dictionary in inv:
		if it["slot"] == "porte" and Items.is_bag(it["type"]) and Items.CONTENANTS[it["type"]]["place"] == "dos":
			return true
	return false


# --- Sac posé : son contenu voyage avec lui ---

## Retire de l'inventaire ce que contient cet objet et le renvoie, prêt à être gardé dans
## l'état de l'objet posé (etat["contenu"]).
static func pack(inv: Array, uid: int) -> Array:
	var out := []
	for it: Dictionary in contents(inv, uid):
		inv.erase(it)
		out.append({"uid": int(it["uid"]), "type": it["type"], "poche": int(it.get("poche", 0)),
			"x": int(it["x"]), "y": int(it["y"]), "rot": bool(it["rot"]), "etat": it.get("etat", {})})
	return out


## Remet dans l'inventaire le contenu d'un sac qu'on vient de reprendre.
static func unpack(inv: Array, uid: int, contenu: Array) -> void:
	for e: Dictionary in contenu:
		if not Items.TYPES.has(e.get("type", "")):
			continue
		inv.append({"uid": int(e["uid"]), "type": e["type"], "slot": "poche", "dans": uid, "poche": int(e.get("poche", 0)),
			"x": int(e.get("x", 0)), "y": int(e.get("y", 0)), "rot": bool(e.get("rot", false)), "etat": e.get("etat", {})})


# --- Le poids ---

## Poids d'un objet de l'inventaire avec tout ce qu'il contient, en kilos.
static func weight_of(inv: Array, it: Dictionary) -> float:
	var kg := Items.weight(it["type"], it.get("etat", {}))
	for dedans: Dictionary in contents(inv, int(it["uid"])):
		kg += Items.weight(dedans["type"], dedans.get("etat", {}))
	return kg


## Poids d'un sac posé, avec le contenu gardé dans son état.
static func weight_packed(type: String, etat: Dictionary) -> float:
	var kg := Items.weight(type, etat)
	for e: Dictionary in etat.get("contenu", []):
		kg += Items.weight(e["type"], e.get("etat", {}))
	return kg


## Tout ce qu'on porte, en kilos.
static func carried_weight(inv: Array) -> float:
	var kg := 0.0
	for it: Dictionary in inv:
		kg += Items.weight(it["type"], it.get("etat", {}))
	return kg


## Le poids tel qu'on le sent : un bon sac à dos soulage, ce qu'on tient à bout de bras pèse
## davantage, un vêtement qu'on porte pèse moitié moins.
static func felt_weight(inv: Array) -> float:
	var kg := 0.0
	for it: Dictionary in inv:
		kg += Items.weight(it["type"], it.get("etat", {})) * _weight_factor(inv, it)
	return kg


static func _weight_factor(inv: Array, it: Dictionary) -> float:
	if MAINS.has(it["slot"]):
		return POIDS_MAIN
	if it["slot"] == "porte":
		if Items.is_bag(it["type"]):
			return 1.0 / float(Items.CONTENANTS[it["type"]]["confort"])
		return POIDS_VETEMENT
	var dans := int(it.get("dans", PANTALON))
	if dans == PANTALON:
		return 1.0
	var c := find(inv, dans)
	if c.is_empty():
		return 1.0
	if MAINS.has(c["slot"]):
		return POIDS_MAIN
	return 1.0 / float(Items.CONTENANTS[c["type"]]["confort"])


# --- Anciennes sauvegardes ---

## Convertit un inventaire d'avant les poches (une seule grille, slot "sac"). Ce qui était en
## main ou porté le reste ; le reste va dans les poches, puis dans une main libre.
## Renvoie {"garde": inventaire converti, "tombe": ce qui ne rentre plus}.
static func migrate(anciens: Array) -> Dictionary:
	var garde := []
	var tombe := []
	var a_ranger := []
	for vieux: Dictionary in anciens:
		if not Items.TYPES.has(vieux.get("type", "")):
			continue
		var it := {"uid": int(vieux["uid"]), "type": vieux["type"], "slot": "poche", "dans": PANTALON, "poche": 0,
			"x": 0, "y": 0, "rot": false, "etat": vieux.get("etat", {})}
		var slot: String = vieux.get("slot", "sac")
		if slot == "main" and held(garde, "main").is_empty():
			it["slot"] = "main"
			garde.append(it)
		elif slot == "porte" and wear_error(garde, it) == "":
			it["slot"] = "porte"
			garde.append(it)
		else:
			a_ranger.append(it)
	for it: Dictionary in a_ranger:
		var spot := find_spot(garde, it["type"])
		if not spot.is_empty():
			it.merge(spot, true)
			garde.append(it)
		elif free_hand(garde, it["type"]) != "":
			it["slot"] = free_hand(garde, it["type"])
			garde.append(it)
		else:
			tombe.append(it)
	return {"garde": garde, "tombe": tombe}
