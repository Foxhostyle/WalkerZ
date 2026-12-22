extends RefCounted
## Pousser un meuble, le tirer, en caler une porte ; lancer ce qu'on tient, côté hôte.
## Les règles sont dans sim/physique.gd ; server.gd garde la place des meubles et transmet les demandes.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Traits := preload("res://scripts/traits.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")

var srv: Node                     # l'hôte (server.gd)
var _pousses: Dictionary = {}     # numéro de meuble -> {id réseau -> {t (ms), dir}} : qui le pousse en ce moment
var _racle: Dictionary = {}       # numéro de meuble -> heure (ms) du dernier raclement entendu
var _trop_lourd: Dictionary = {}  # id réseau -> heure (ms) du dernier « trop lourd »
var _lancers: Dictionary = {}   # id réseau -> heure (ms) du dernier lancer
var _vols: Dictionary = {}      # numéro du lancer -> {uid, type, etat, peer, de, touche}
var _vol_suivant := 0


func _init(serveur: Node) -> void:
	srv = serveur


## La force d'un joueur : ses bras (blessés, ils poussent moins) et l'habitude de porter.
func _force(pdata: Dictionary) -> float:
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	return float(bras["coup"]) * (1.0 + 0.25 * Skills.level(srv._skills(pdata), "force")) / Traits.factor(pdata["profil"], "combat")


## Pousser (ou tirer) le meuble qu'on regarde, tant qu'on tient la touche : la demande revient
## plusieurs fois par seconde. L'hôte le déplace dans le sens du regard, à la vitesse que
## permet son poids ; les plus lourds demandent d'être deux à pousser en même temps.
func push_furniture(peer: int, key: int, tirer: bool) -> void:
	var pdata: Dictionary = srv._alive(peer)
	var m := Net.furniture_now(key)
	if pdata.is_empty() or m.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var f: Dictionary = m["f"]
	var b: Dictionary = m["b"]
	if not Physique.movable(f) or f.get("casse", false) or srv.ruins.has(int(b["id"])):
		return
	var state: Dictionary = Net.states[peer]
	var pos: Vector3 = state["pos"]
	if not Layout.inside(b, pos) or Containers.distance(f, pos) > Physique.PORTEE:
		return
	if Grid.both_hands_taken(pdata["items"]):
		Net.notify(peer, "Tes deux mains sont prises.")
		return
	var now := Time.get_ticks_msec()
	var yaw: float = state["yaw"]
	var dir := Vector3(-sin(yaw), 0, -cos(yaw)) * (-1.0 if tirer else 1.0)
	var qui: Dictionary = _pousses.get(key, {})
	var avant := int((qui.get(peer, {}) as Dictionary).get("t", 0))
	qui[peer] = {"t": now, "dir": dir}
	_pousses[key] = qui
	for p in qui.keys():
		if now - int(qui[p]["t"]) > 600:
			qui.erase(p)
	var n := qui.size()
	var kg := Physique.weight(f)
	var force := _force(pdata)
	if n < Physique.pushers_needed(kg, force):
		if now - int(_trop_lourd.get(peer, -9000)) > 4000:
			_trop_lourd[peer] = now
			Net.notify(peer, "C'est trop lourd pour toi seul.")
		return
	var dt := clampf(float(now - avant) / 1000.0, 0.02, 0.3) if avant > 0 and now - avant < 600 else 0.1
	var fait := _move_furniture(key, dir * Physique.push_speed(kg, force, n) * dt / float(n))
	if fait > 0.0 and now - int(_racle.get(key, -9000)) > 600:
		_racle[key] = now
		srv.noise((srv.meubles[key]["pos"] as Vector3), Physique.push_noise(kg) * Traits.factor(pdata["profil"], "bruit"))
		Net.broadcast_world_event("racle", srv.meubles[key]["pos"], {"kg": kg})
		srv._practice(peer, pdata, "force", float(Skills.GAIN["force"]) * 0.2)


## Déplace un meuble de "delta" en glissant contre les murs, les autres meubles et les gens,
## sans sortir de son bâtiment. Ce qui est posé dessus le suit. Renvoie le chemin fait (m).
func _move_furniture(key: int, delta: Vector3) -> float:
	var m := Net.furniture_now(key)
	if m.is_empty():
		return 0.0
	var b: Dictionary = m["b"]
	var f: Dictionary = m["f"]
	var size: Vector3 = f["size"]
	var pos: Vector3 = f["pos"]
	var obstacles := []
	var boites := Layout.building_boxes(b)
	var plan := Layout.furniture(b)
	for i in boites.size() - plan.size():
		obstacles.append(boites[i])
	for i in plan.size():
		var k := Layout.store_key(int(b["id"]), i)
		if k == key:
			continue
		var autre: Dictionary = Net.furniture_now(k)["f"]
		if not autre.get("casse", false):
			obstacles.append([autre["size"], autre["pos"]])
	for p in Net.states:
		if Net.players.has(p) and not Net.players[p]["dead"]:
			var pp: Vector3 = Net.states[p]["pos"]
			obstacles.append([Vector3(0.6, 1.8, 0.6), Vector3(pp.x, pp.y + 0.9, pp.z)])
	for id in srv.pop.actors:
		var a: Dictionary = srv.pop.actors[id]
		var ap: Vector3 = a["pos"]
		if a["mode"] != "dead" and a["kind"] in ["zombie", "civil"] and absf(ap.x - pos.x) < 6.0 and absf(ap.z - pos.z) < 6.0:
			obstacles.append([Vector3(0.6, 1.8, 0.6), Vector3(ap.x, 0.9, ap.z)])
	# Un poêle, une pompe : scellés, ils arrêtent le meuble comme ils arrêtent les pieds.
	for id in srv.items:
		if Provisions.SCELLES.has(srv.items[id]["type"]):
			var ip: Vector3 = srv.items[id]["pos"]
			if absf(ip.x - pos.x) < 6.0 and absf(ip.z - pos.z) < 6.0:
				obstacles.append([Items.TYPES[srv.items[id]["type"]]["taille"], ip])
	var c: Vector3 = b["c"]
	var npos := Physique.slide(size, pos, delta, obstacles, Physique.bounds(c, float(b["w"]), float(b["d"]), Layout.WALL, size))
	var fait := (npos - pos).length()
	if fait < 0.002:
		return 0.0
	var etat: Dictionary = srv.meubles.get(key, {"tenue": Physique.solidity(Physique.weight(f)), "casse": false})
	etat["pos"] = npos
	srv.meubles[key] = etat
	# Ce qui était posé dessus fait le voyage.
	var poses := {}
	var haut := pos.y + size.y / 2.0
	for id in srv.items:
		var ip: Vector3 = srv.items[id]["pos"]
		if absf(ip.x - pos.x) <= size.x / 2.0 and absf(ip.z - pos.z) <= size.z / 2.0 and ip.y >= haut - 0.03 and ip.y < haut + 0.6:
			srv.items[id]["pos"] = ip + (npos - pos)
			poses[id] = srv.items[id]["pos"]
	Net.broadcast_furniture(key, etat, poses)
	return fait


## Le meuble déplacé (et encore entier) qui barre le pas d'un mort allant de "pos" vers "dir", ou -1.
func furniture_ahead(pos: Vector3, dir: Vector3) -> int:
	var q := pos + dir * 0.75
	for key: int in srv.meubles:
		var e: Dictionary = srv.meubles[key]
		if e.get("casse", false):
			continue
		var ep: Vector3 = e["pos"]
		if absf(ep.x - q.x) > 3.0 or absf(ep.z - q.z) > 3.0:
			continue
		var size: Vector3 = Layout.furniture_at(key)["f"]["size"]
		if absf(q.x - ep.x) < size.x / 2.0 + 0.35 and absf(q.z - ep.z) < size.z / 2.0 + 0.35:
			return key
	return -1


## Le meuble déplacé qui occupe l'endroit où l'on prend pied derrière une fenêtre, ou -1.
func furniture_on(pied: Vector3) -> int:
	for key: int in srv.meubles:
		var e: Dictionary = srv.meubles[key]
		if not e.get("casse", false) and Physique.blocks_landing(Layout.furniture_at(key)["f"]["size"], e["pos"], pied):
			return key
	return -1


## Les morts poussent contre un meuble : il recule d'autant moins qu'il est lourd, d'autant
## plus qu'ils sont nombreux. Coincé, il encaisse, et finit par céder. Renvoie vrai s'il cède.
func shove_furniture(key: int, dir: Vector3, n: int) -> bool:
	var m := Net.furniture_now(key)
	if m.is_empty() or not srv.meubles.has(key) or srv.meubles[key].get("casse", false):
		return true
	var kg := Physique.weight(m["f"])
	var voulu := Physique.shove(kg, n)
	var fait := _move_furniture(key, Vector3(dir.x, 0.0, dir.z).normalized() * voulu)
	var etat: Dictionary = srv.meubles[key]
	srv.noise(etat["pos"], Physique.push_noise(kg) + 4.0)
	Net.broadcast_world_event("cogne_meuble", etat["pos"], {"kg": kg})
	if fait >= voulu * 0.3:
		return false
	etat["tenue"] = float(etat["tenue"]) - Physique.shove_damage(n)
	if float(etat["tenue"]) > 0.0:
		return false
	etat["casse"] = true
	for peer in srv._sessions.keys():
		if int(srv._sessions[peer]["key"]) == key:
			srv.close_store(peer)
	Net.broadcast_furniture(key, etat)
	Net.broadcast_world_event("meuble_casse", etat["pos"], {"kg": kg})
	srv._spill_store(key, etat["pos"])
	return true


## Le poids (kg) du meuble qui cale cette porte, ou 0 si rien ne la retient.
func door_blocked(door_id: int) -> float:
	if srv.meubles.is_empty():
		return 0.0
	var porte: Vector3 = srv._door_pos(door_id)
	var best := 0.0
	for key: int in srv.meubles:
		if key / 100 != door_id or srv.meubles[key].get("casse", false):
			continue
		var f: Dictionary = Layout.furniture_at(key)["f"]
		if Physique.blocks_door(f["size"], srv.meubles[key]["pos"], porte, Layout.DOOR_W):
			best = maxf(best, Physique.weight(f))
	return best


## Lancer ce qu'on tient en main, là où l'on regarde. L'hôte fait voler l'objet (moteur
## physique) : là où il touche, il s'entend ; le verre éclate ; un objet lourd blesse un peu.
func throw_item(peer: int, uid: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var inv: Array = pdata["items"]
	var it: Dictionary = srv._find(inv, uid)
	if it.is_empty() or not it["slot"] in Grid.MAINS:
		return
	var etat: Dictionary = it.get("etat", {})
	var kg := Items.weight(it["type"], etat)
	if not Physique.throwable(kg) or not Grid.contents(inv, uid).is_empty():
		srv.drop_item(peer, uid)    # trop lourd, ou un sac plein : on le lâche
		return
	var now := Time.get_ticks_msec()
	if now - int(_lancers.get(peer, -9000)) < int(Physique.LANCER_DELAI * 1000.0):
		return
	_lancers[peer] = now
	var state: Dictionary = Net.states[peer]
	var yaw: float = state["yaw"]
	var v := Physique.throw_velocity(yaw, float(state.get("pitch", 0.0)), Physique.throw_speed(kg, _force(pdata)))
	var de: Vector3 = (state["pos"] as Vector3) + Vector3(0, 0.95 if state.get("crouch", false) else 1.5, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.45
	inv.erase(it)
	srv._changed(peer, pdata)
	Net.broadcast_player_event(peer, "lance")
	_vol_suivant += 1
	var n := _vol_suivant
	_vols[n] = {"uid": uid, "type": it["type"], "etat": etat, "peer": peer, "de": state["pos"], "touche": false, "kg": kg}
	if Net.world == null:
		# Sans monde (tests des règles) : il retombe là où le calcul le dit.
		var portee := Physique.throw_range(v.length(), asin(clampf(v.y / maxf(v.length(), 0.01), -1.0, 1.0)), de.y)
		var sol := de + Vector3(v.x, 0, v.z).normalized() * portee
		throw_hit(n, Vector3(sol.x, 0.0, sol.z), v.length(), null)
		throw_landed(n, Vector3(sol.x, float((Items.TYPES[it["type"]]["taille"] as Vector3).y) / 2.0, sol.z))
		return
	Net.world.launch(n, it["type"], de, v, true)
	Net.broadcast_world_event("lance", de, {"n": n, "type": it["type"], "v": v})


## L'objet lancé touche quelque chose pour la première fois (annoncé par le monde de l'hôte).
func throw_hit(n: int, pos: Vector3, vitesse: float, qui: Node) -> void:
	if not _vols.has(n) or _vols[n]["touche"]:
		return
	var vol: Dictionary = _vols[n]
	vol["touche"] = true
	var type: String = vol["type"]
	var kg := float(vol["kg"])
	var casse := Physique.breaks(type, vitesse)
	srv.noise(pos, Physique.impact_noise(type, kg, vitesse))
	Net.broadcast_world_event("impact", pos, {"type": type, "casse": casse, "metal": Physique.METAL.has(type)})
	var degats := Physique.throw_damage(kg, vitesse)
	if qui != null and degats > 0.0 and qui.has_method("hurt") and not qui.is_dead():
		qui.hurt(degats, vol["de"], 0.3, int(vol["peer"]), "torse")
	if casse:
		_vols.erase(n)
		Net.broadcast_world_event("lance_fin", pos, {"n": n})


## L'objet lancé s'est immobilisé : il redevient un objet posé, là où il est.
func throw_landed(n: int, pos: Vector3) -> void:
	if not _vols.has(n):
		return
	var vol: Dictionary = _vols[n]
	_vols.erase(n)
	if not vol["touche"]:
		srv.noise(pos, Physique.impact_noise(vol["type"], float(vol["kg"]), 3.0))
	Net.broadcast_world_event("lance_fin", pos, {"n": n})
	srv._add_world_item(int(vol["uid"]), vol["type"], pos, vol["etat"])
