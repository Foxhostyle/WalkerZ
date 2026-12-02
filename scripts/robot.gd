extends Node
## Le robot : il permet à un programme (une IA, un script) de jouer à la place d'un joueur.
## On lui donne des ordres en écrivant une ligne dans le fichier "cmd" de son dossier ; il
## répond dans "out" par ce que son personnage voit, entend et ressent. Voir tests/robots/.
##
## La partie avance au tour par tour : le monde est figé tant que tous les robots n'ont pas
## reçu leur ordre, puis il tourne (trois fois plus vite que la normale) jusqu'à ce que tous
## aient fini, douze secondes de jeu au plus par tour. Personne ne meurt pendant qu'un autre réfléchit.
## Les ordres qui ne font que regarder (regarder, sac, aide) répondent tout de suite, monde figé.
##
## Lancement : --robot=DOSSIER (en plus de --host ou --join). L'hôte tient les tours.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Corps := preload("res://scripts/corps.gd")

const TOUR := 12.0           # secondes de jeu par tour, au plus
const VITESSE := 3.0         # le monde tourne à cette vitesse pendant un tour
const PATIENCE := 150.0      # secondes réelles d'attente d'un robot muet avant de jouer sans lui
const AIDE := """ORDRES (un par tour, sauf ceux marqués [gratuit])
  regarder            [gratuit] ce que tu vois, entends, ressens, en détail
  sac                 [gratuit] ton sac, ce que tu tiens, comment tu te sens
  aide                [gratuit] cette liste
  aller X Z [courir|accroupi]   marcher jusqu'à ce point (le trajet contourne les murs)
  attendre S          ne rien faire pendant S secondes (300 au plus)
  dire TEXTE          parler aux autres survivants
  prendre ID          ramasser l'objet ID
  utiliser TYPE       manger, boire, bander, etc. (ex. utiliser conserve)
  equiper TYPE        prendre une arme en main ; equiper rien : mains nues
  jeter TYPE          poser un objet par terre
  ouvrir ID [fort]    ouvrir une porte, doucement ou d'un coup ; fermer ID [fort] de même
  verrouiller ID      verrouiller ou déverrouiller, de l'intérieur
  forcer ID           forcer une porte verrouillée
  casser ID           casser la vitre d'une fenêtre ; enjamber ID : passer par la fenêtre cassée
  arracher ID         arracher une planche d'une fenêtre ; barricader ID : en clouer une
  fouiller ID         fouiller un meuble
  robinet ID          boire au robinet, ou y remplir une bouteille vide
  feu ID bouillir|nourrir       faire bouillir une bouteille d'eau, ou remettre une planche
  dormir [ID]         se coucher (dans le lit ID, sinon par terre) ; lever : se réveiller
  lampe on|off        la lampe torche
  frapper tete|corps|jambes [ID]   attaquer un zombie (le plus proche si pas d'ID) pendant le tour
  fuir                courir à l'opposé du zombie le plus proche
Les ID sont ceux que donne « regarder ». Les distances sont en mètres, les positions en (x, z)."""

var dossier := ""

var _ordre := ""             # l'ordre du tour, en attente ou en cours
var _en_cours := false
var _temps := 0.0            # temps de jeu écoulé dans ce tour
var _fini := true
var _resultat := ""
var _etape := 0
var _minuteur := 0.0
var _trajet := PackedVector3Array()
var _point := 0
var _bloque := 0.0
var _avant := Vector3.ZERO
var _journal: Array[String] = []   # ce qui s'est passé depuis la dernière réponse
var _lecture := 0.0
var _pret_envoye := false

# Chez l'hôte : qui joue, qui a donné son ordre, qui a fini.
var _robots: Dictionary = {}   # id réseau -> {pret, fini}
var _attente := 0.0
var _tour_lance := false


func _ready() -> void:
	name = "Robot"
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dossier)
	for f in ["cmd", "out"]:
		if FileAccess.file_exists(dossier + "/" + f):
			DirAccess.remove_absolute(dossier + "/" + f)
	Net.notice.connect(func(texte: String) -> void: _journal.append("message : " + texte))
	Sons.joue.connect(_entendu)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: _robots.erase(id))
	await Net.started
	await get_tree().create_timer(1.0).timeout
	if Net.server == null:
		_inscrire.rpc_id(1)
	else:
		_inscrire()
	get_tree().paused = true
	_ecrire("PRÊT. Tu es %s. Écris « aide » pour la liste des ordres, « regarder » pour voir autour de toi." % Net.my_name)


func _moi() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("local_player")


# --- Les tours (l'hôte décide) ---

@rpc("any_peer", "call_local", "reliable")
func _inscrire() -> void:
	var id := multiplayer.get_remote_sender_id()
	_robots[id if id != 0 else 1] = {"pret": false, "fini": true}


## Un robot annonce qu'il a reçu son ordre ("pret"), ou qu'il a fini de l'exécuter ("fini").
@rpc("any_peer", "call_local", "reliable")
func _signaler(quoi: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	id = id if id != 0 else 1
	if _robots.has(id):
		_robots[id][quoi] = true


@rpc("authority", "call_local", "reliable")
func _marche(en_marche: bool) -> void:
	get_tree().paused = not en_marche
	Engine.time_scale = VITESSE if en_marche else 1.0
	if en_marche and _ordre != "" and not _en_cours:
		_en_cours = true
		_fini = false
		_temps = 0.0
		_etape = 0
		_minuteur = 0.0
		_resultat = ""
	elif en_marche and _ordre == "":
		# Ce robot n'a rien demandé à temps : il passe son tour.
		_ordre = "attendre %d" % int(TOUR)
		_en_cours = true
		_fini = false
		_temps = 0.0
		_etape = 0


func _arbitrer(delta: float) -> void:
	if Net.server == null or _robots.is_empty():
		return
	var tous_prets := true
	var un_pret := false
	var tous_finis := true
	for id: int in _robots:
		tous_prets = tous_prets and _robots[id]["pret"]
		un_pret = un_pret or _robots[id]["pret"]
		tous_finis = tous_finis and _robots[id]["fini"]
	if not _tour_lance:
		_attente = _attente + delta / Engine.time_scale if un_pret else 0.0
		if tous_prets or _attente > PATIENCE:
			_tour_lance = true
			_attente = 0.0
			for id: int in _robots:
				_robots[id]["pret"] = false
				_robots[id]["fini"] = false
			_marche.rpc(true)
	elif tous_finis:
		_tour_lance = false
		_marche.rpc(false)


# --- Lire les ordres, répondre ---

func _process(delta: float) -> void:
	_arbitrer(delta)
	_lecture += delta / Engine.time_scale
	if _lecture < 0.15:
		return
	_lecture = 0.0
	if _ordre != "" or not FileAccess.file_exists(dossier + "/cmd"):
		return
	var texte := FileAccess.get_file_as_string(dossier + "/cmd").strip_edges()
	DirAccess.remove_absolute(dossier + "/cmd")
	if texte == "":
		return
	var mot := texte.split(" ", false)[0]
	if mot == "regarder":
		_ecrire(_voir(true))
	elif mot == "sac":
		_ecrire(_sac())
	elif mot == "aide":
		_ecrire(AIDE)
	else:
		_ordre = texte
		if Net.server == null:
			_signaler.rpc_id(1, "pret")
		else:
			_signaler("pret")


func _ecrire(texte: String) -> void:
	var f := FileAccess.open(dossier + "/out.tmp", FileAccess.WRITE)
	f.store_string(texte + "\n")
	f.close()
	DirAccess.rename_absolute(dossier + "/out.tmp", dossier + "/out")


func _terminer(resultat: String) -> void:
	_relacher()
	_fini = true
	_en_cours = false
	_ordre = ""
	_ecrire("%s\n%s" % [resultat, _voir(false)])
	if Net.server == null:
		_signaler.rpc_id(1, "fini")
	else:
		_signaler("fini")


func _relacher() -> void:
	for action in ["avancer", "reculer", "courir", "accroupir"]:
		Input.action_release(action)


# --- Exécuter un ordre ---

func _physics_process(delta: float) -> void:
	if get_tree().paused or not _en_cours:
		return
	var moi := _moi()
	if moi == null:
		return
	_temps += delta
	var mots := _ordre.split(" ", false)
	var mort: bool = Net.players.get(Net.my_id(), {}).get("dead", false)
	if mort and mots[0] != "revenir":
		if _temps > 1.0:
			_terminer("Tu es mort. Ordre possible : revenir (tu reviens en nouveau survivant, à l'ouest du village).")
		return
	var duree_max := TOUR
	if mots[0] == "attendre" or mots[0] == "dormir":
		duree_max = clampf(float(mots[1]) if mots.size() > 1 and mots[1].is_valid_float() else TOUR, 1.0, 300.0)
		if mots[0] == "dormir":
			duree_max = 300.0
	match mots[0]:
		"revenir":
			if _etape == 0:
				Net.request_respawn()
				_etape = 1
			elif _temps > 1.0:
				_terminer("Tu reviens, les mains vides.")
		"attendre":
			if _temps >= duree_max:
				_terminer("Tu as attendu %d s." % int(_temps))
		"dire":
			Net.notice.emit("%s dit : %s" % [Net.my_name, _ordre.substr(5)])
			_dire.rpc(Net.my_name, _ordre.substr(5))
			_terminer("Tu l'as dit.")
		"aller":
			if mots.size() < 3:
				_terminer("Il manque la position : aller X Z")
				return
			var but := Vector3(float(mots[1]), 0, float(mots[2]))
			var allure := mots[3] if mots.size() > 3 else ""
			var etat := _marcher(moi, but, delta, allure)
			if etat != "":
				_terminer(etat)
			elif _temps >= duree_max:
				_terminer("Tu n'es pas encore arrivé : il reste %.0f m." % Vector2(but.x - moi.global_position.x, but.z - moi.global_position.z).length())
		"fuir":
			var z := _zombie_proche(moi, 60.0)
			if z == null:
				_terminer("Aucun zombie en vue.")
				return
			var loin := moi.global_position + (moi.global_position - z.global_position).normalized() * 25.0
			_marcher(moi, loin, delta, "courir")
			if _temps >= minf(duree_max, 8.0):
				_terminer("Tu as couru.")
		"frapper":
			_frapper(moi, mots, delta)
			if _temps >= duree_max and _en_cours:
				_terminer("Fin du tour de combat.")
		"lampe":
			Net.request_torch(mots.size() > 1 and mots[1] == "on")
			if _temps > 0.5:
				_terminer("Lampe %s." % ("allumée" if Net.players[Net.my_id()].get("torch", false) else "éteinte"))
		"lever":
			Net.request_sleep(false)
			if _temps > 0.5:
				_terminer("Tu te lèves.")
		"dormir":
			if _etape == 0:
				Net.request_sleep(true, int(mots[1]) if mots.size() > 1 else -1)
				_etape = 1
			elif _temps > 1.0 and not Net.players[Net.my_id()].get("asleep", false):
				_terminer("Tu ne dors plus (%d s de sommeil)." % int(_temps))
			elif _temps >= duree_max:
				_terminer("Tu dors encore.")
		"utiliser", "equiper", "jeter":
			_objet(mots)
		_:
			_agir(moi, mots, delta)
			if _temps >= duree_max and _en_cours:
				_terminer("Tu n'as pas eu le temps de finir.")


@rpc("any_peer", "call_remote", "reliable")
func _dire(qui: String, texte: String) -> void:
	_journal.append("message : %s dit : %s" % [qui, texte])


## Marche vers un point en suivant le trajet qui contourne les murs. Renvoie "" tant que ce
## n'est pas fini, sinon ce qui s'est passé.
func _marcher(moi: CharacterBody3D, but: Vector3, delta: float, allure: String) -> String:
	var ici := moi.global_position
	if Vector2(but.x - ici.x, but.z - ici.z).length() < 0.45:
		_relacher()
		return "Tu es arrivé."
	if _trajet.is_empty() or _etape == 0:
		_etape = 1
		_trajet = NavigationServer3D.map_get_path(moi.get_world_3d().navigation_map, ici, but, true)
		_point = 0
		_bloque = 0.0
		_avant = ici
		if _trajet.is_empty():
			_trajet = PackedVector3Array([but])   # hors du village : tout droit
	while _point < _trajet.size() - 1 and Vector2(_trajet[_point].x - ici.x, _trajet[_point].z - ici.z).length() < 0.4:
		_point += 1
	var cible := _trajet[_point]
	if _point == _trajet.size() - 1 and Vector2(cible.x - ici.x, cible.z - ici.z).length() < 0.45:
		_relacher()
		if Vector2(but.x - ici.x, but.z - ici.z).length() > 1.2:
			return "Tu ne peux pas aller plus près : tu es à %.1f m du but (un mur, un meuble ?)." % Vector2(but.x - ici.x, but.z - ici.z).length()
		return "Tu es arrivé."
	var vers := cible - ici
	moi.rotation.y = lerp_angle(moi.rotation.y, atan2(-vers.x, -vers.z), minf(1.0, 10.0 * delta))
	moi._head.rotation.x = lerpf(moi._head.rotation.x, 0.0, minf(1.0, 6.0 * delta))
	Input.action_press("avancer")
	if allure == "courir":
		Input.action_press("courir")
	elif allure == "accroupi":
		Input.action_press("accroupir")
	# Bloqué ? (une porte fermée sur le trajet, par exemple)
	_minuteur += delta
	if _minuteur >= 1.0:
		_minuteur = 0.0
		if ici.distance_to(_avant) < (0.25 if allure == "accroupi" else 0.5):
			_bloque += 1.0
		else:
			_bloque = 0.0
		_avant = ici
		if _bloque >= 2.0:
			_relacher()
			var porte: int = Net.world.closed_door_near(ici, 1.6)
			if porte >= 0:
				return "Tu es bloqué par la porte %d, fermée." % porte
			return "Tu es bloqué, quelque chose barre le passage."
	return ""


func _zombie_proche(moi: CharacterBody3D, portee: float) -> Node3D:
	var best: Node3D = null
	var dmin := portee
	for z: Node3D in Net.world.zombie_nodes():
		if z.is_dead():
			continue
		var d := z.global_position.distance_to(moi.global_position)
		if d < dmin:
			dmin = d
			best = z
	return best


func _frapper(moi: CharacterBody3D, mots: PackedStringArray, delta: float) -> void:
	var zone := mots[1] if mots.size() > 1 else "tete"
	var cible: Node3D = null
	if mots.size() > 2 and Net.world._zombies.has(int(mots[2])):
		cible = Net.world._zombies[int(mots[2])]
	if cible == null or cible.is_dead():
		cible = _zombie_proche(moi, 45.0)
	if cible == null:
		_terminer("Aucun zombie à portée.")
		return
	if cible.is_dead():
		_terminer("Il est mort.")
		return
	var arme: Dictionary = Items.arme(Net.players[Net.my_id()]["weapon"])
	var vers := cible.global_position - moi.global_position
	var dist := Vector2(vers.x, vers.z).length()
	moi.rotation.y = lerp_angle(moi.rotation.y, atan2(-vers.x, -vers.z), minf(1.0, 12.0 * delta))
	var hauteur := {"tete": 1.62, "corps": 1.1, "jambes": 0.45}.get(zone, 1.62) as float
	hauteur *= float(cible.stature)
	if cible.is_down():
		hauteur = 0.3
	moi._head.rotation.x = atan2(hauteur - 1.6, maxf(dist, 0.3))
	var portee: float = arme["portee"]
	if arme.get("feu", false):
		portee = 12.0   # on tire de près pour être sûr de son coup
	Input.action_release("avancer")
	if dist > portee - 0.35:
		Input.action_press("avancer")
	elif _temps > 0.3:
		moi._try_attack()


## Les ordres qui portent sur un objet du sac.
func _objet(mots: PackedStringArray) -> void:
	if _etape == 0:
		_etape = 1
		var type := mots[1] if mots.size() > 1 else ""
		if mots[0] == "equiper" and type == "rien":
			for it in Net.inventory:
				if it["slot"] == "main":
					var libre: Dictionary = preload("res://scripts/grid.gd").find_spot(Net.inventory, it["type"])
					if libre.is_empty():
						_terminer("Pas de place dans le sac.")
						return
					Net.request_move(int(it["uid"]), "sac", libre["x"], libre["y"], libre["rot"])
			return
		var objet := {}
		for it in Net.inventory:
			if it["type"] == type and (objet.is_empty() or it["slot"] == "sac"):
				objet = it
		if objet.is_empty():
			_terminer("Tu n'as pas ça : %s. (Écris le type exact, comme dans « sac ».)" % type)
			return
		match mots[0]:
			"utiliser":
				Net.request_use(int(objet["uid"]))
			"jeter":
				Net.request_drop(int(objet["uid"]))
			"equiper":
				for it in Net.inventory:
					if it["slot"] == "main" and int(it["uid"]) != int(objet["uid"]):
						var libre: Dictionary = preload("res://scripts/grid.gd").find_spot(Net.inventory, it["type"])
						if not libre.is_empty():
							Net.request_move(int(it["uid"]), "sac", libre["x"], libre["y"], libre["rot"])
				_minuteur = -0.4   # le temps de ranger l'autre
				set_meta("a_equiper", int(objet["uid"]))
	elif _etape == 1 and _temps > 0.5:
		if has_meta("a_equiper"):
			Net.request_move(int(get_meta("a_equiper")), "main", 0, 0, false)
			remove_meta("a_equiper")
			_etape = 2
			return
		_terminer("Fait.")
	elif _etape == 2 and _temps > 1.0:
		_terminer("Tu tiens : %s." % (Net.players[Net.my_id()]["weapon"] if Net.players[Net.my_id()]["weapon"] != "" else "rien"))


## Les ordres qui portent sur quelque chose du monde : on s'en approche, puis on agit.
func _agir(moi: CharacterBody3D, mots: PackedStringArray, delta: float) -> void:
	if mots.size() < 2 or not mots[1].is_valid_int():
		_terminer("Ordre inconnu ou incomplet : « %s ». Écris « aide »." % _ordre)
		return
	var id := int(mots[1])
	var verbe := mots[0]
	var ou := Vector3.ZERO      # où se tenir
	var geste := 0.0            # durée du geste, une fois sur place
	if verbe in ["ouvrir", "fermer", "verrouiller", "forcer", "casser", "enjamber", "arracher", "barricader"]:
		var spec: Dictionary = Net.world.opening_spec(id)
		if spec.is_empty():
			_terminer("Il n'y a pas d'ouverture %d." % id)
			return
		var centre := Layout.centre_ouverture(spec)
		var cote := 1.0 if (moi.global_position - centre).dot(Layout.dehors(spec)) >= 0.0 else -1.0
		ou = centre + Layout.dehors(spec) * cote * 1.0
		geste = Items.duree_geste({"forcer": "forcer", "arracher": "arracher", "barricader": "barricader"}.get(verbe, ""), Net.players[Net.my_id()]["weapon"], Net.inventory)
	elif verbe == "prendre":
		if not Net.world_items.has(id):
			if _etape >= 3:
				_terminer("Pris.")
			else:
				_terminer("Il n'y a pas d'objet %d (quelqu'un l'a peut-être pris)." % id)
			return
		ou = Net.world_items[id]["pos"]
	elif verbe in ["fouiller", "robinet", "dormir"]:
		var meuble := {}
		for m: Dictionary in Layout.meubles(id / 20):
			if int(m["id"]) == id:
				meuble = m
		if meuble.is_empty():
			_terminer("Il n'y a pas de meuble %d." % id)
			return
		var repere: Transform3D = meuble["monde"]
		var devant := 1.0 if (repere.affine_inverse() * moi.global_position).z >= 0.0 else -1.0
		ou = repere * Vector3(0, 0, devant * (float(meuble["taille"].z) / 2.0 + 0.7))
		geste = 2.0 if verbe == "fouiller" else 0.0
	elif verbe == "feu":
		if not Net.fires.has(id):
			_terminer("Il n'y a pas de feu %d." % id)
			return
		ou = Net.fires[id]["pos"] + (moi.global_position - (Net.fires[id]["pos"] as Vector3)).normalized() * 1.2
		geste = 4.0 if mots.size() > 2 and mots[2] == "bouillir" else 0.0
	else:
		_terminer("Ordre inconnu : « %s ». Écris « aide »." % _ordre)
		return
	if _etape < 2:
		var d := Vector2(ou.x - moi.global_position.x, ou.z - moi.global_position.z).length()
		if d > (2.0 if verbe == "prendre" else 0.9):
			var etat := _marcher(moi, ou, delta, "")
			if etat != "" and etat != "Tu es arrivé." and Vector2(ou.x - moi.global_position.x, ou.z - moi.global_position.z).length() > 2.6:
				_terminer("Tu n'arrives pas jusque-là. " + etat)
			return
		_relacher()
		_etape = 2
		_minuteur = 0.0
		return
	_minuteur += delta
	if _minuteur < geste:
		return
	if _etape == 2:
		_etape = 3
		_minuteur = geste
		match verbe:
			"ouvrir", "fermer":
				var ouverte: bool = Net.openings[id].get("ouverte", false)
				if ouverte == (verbe == "ouvrir"):
					_terminer("Elle est déjà %s." % ("ouverte" if ouverte else "fermée"))
					return
				Net.request_opening(id, "basculer")
				if mots.size() > 2 and mots[2] == "fort":
					Net.request_opening(id, "basculer")
			"verrouiller", "forcer", "casser", "arracher", "barricader":
				Net.request_opening(id, verbe)
			"enjamber":
				var etat: Dictionary = Net.openings[id]
				if etat.get("vitre", true) or int(etat.get("planches", 0)) > 0:
					_terminer("On ne passe pas : la vitre est entière ou il y a des planches.")
					return
				moi._vault(id, Net.world.opening_spec(id))
			"prendre":
				Net.request_pickup(id)
			"fouiller":
				Net.request_search(id)
			"robinet":
				Net.request_tap(id)
			"feu":
				Net.request_fire(id, mots[2] if mots.size() > 2 else "nourrir")
		return
	if _minuteur >= geste + (2.2 if verbe in ["ouvrir", "fermer", "enjamber"] else 0.7):
		_terminer("Fait.")


# --- Ce que le personnage perçoit ---

func _entendu(ev: String, position: Variant) -> void:
	var moi := _moi()
	if position == null or moi == null or ev.begins_with("pas_"):
		return
	var d := (position as Vector3).distance_to(moi.global_position)
	if d > 45.0 or d < 1.5:
		return
	var ligne := "bruit : %s à %.0f m, vers (%.0f, %.0f)" % [ev.replace("_", " "), d, position.x, position.z]
	if _journal.is_empty() or _journal[_journal.size() - 1] != ligne:
		_journal.append(ligne)


func _sac() -> String:
	var lignes: Array[String] = []
	var en_main := "rien"
	var contenu: Array[String] = []
	for it in Net.inventory:
		var nom: String = it["type"]
		var details: Array[String] = []
		if Items.avarie(it, Net.age):
			details.append("avarié")
		if Items.usure(it) != "" and Items.usure(it) != "bon état":
			details.append(Items.usure(it))
		if Items.is_gun(it["type"]):
			details.append("%d coup(s)" % int(it.get("etat", 0.0)))
		if it["type"] == "lampe" and float(it.get("etat", 900.0)) < 180.0:
			details.append("piles faibles")
		if not details.is_empty():
			nom += " (%s)" % ", ".join(details)
		if it["slot"] == "main":
			en_main = nom
		else:
			contenu.append(nom)
	lignes.append("EN MAIN : %s" % en_main)
	lignes.append("SAC (%.1f kg) : %s" % [Items.poids(Net.inventory), ", ".join(contenu) if not contenu.is_empty() else "vide"])
	lignes.append("COMMENT TU TE SENS : %s" % " ".join(Corps.ressenti(Net.body)))
	if Net.health < 35:
		lignes.append("Tu tiens à peine debout.")
	elif Net.health < 70:
		lignes.append("Tu as mal partout.")
	return "\n".join(lignes)


## Ce que le personnage voit et entend. "tout" : avec les objets, les meubles et les ouvertures.
func _voir(tout: bool) -> String:
	var moi := _moi()
	if moi == null or Net.world == null:
		return "(la partie n'est pas encore lancée)"
	var ici := moi.global_position
	var oeil := ici + Vector3(0, 1.6, 0)
	var h := Layout.heure(Net.age)
	var nuit := Layout.nuit(h)
	var lampe: bool = Net.players[Net.my_id()].get("torch", false)
	var portee := 45.0 if not nuit else (22.0 if lampe else 9.0)
	var l: Array[String] = []
	var bat := Layout.batiment_ici(ici.x, ici.z)
	var lieu := "dehors"
	if not bat.is_empty():
		var local := Layout.repere_bat(bat["index"]).affine_inverse() * ici
		var devant := Layout.profondeur_devant(bat)
		var piece := ""
		if devant > 0.0:
			piece = ", pièce de devant" if local.z > float(bat["d"]) / 2.0 - devant else ", pièce du fond"
		lieu = "dans le bâtiment %d (%s%s)" % [bat["index"], bat["genre"], piece]
	l.append("%s — %02d h %02d%s%s — tu es en (%.1f, %.1f), %s" % [Net.my_name, int(h), int(fposmod(h, 1.0) * 60.0), ", nuit" if nuit else "", ", il pleut" if Net.rain else "", ici.x, ici.z, lieu])
	var etat: Array[String] = []
	if Net.players[Net.my_id()].get("dead", false):
		etat.append("TU ES MORT")
	if Net.players[Net.my_id()].get("asleep", false):
		etat.append("tu dors")
	etat.append("souffle %s" % ("coupé" if moi.winded else ("court" if moi.breath < 40.0 else "bon")))
	var ressenti := Corps.ressenti(Net.body)
	etat.append(" ".join(ressenti))
	l.append("État : " + " ; ".join(etat))
	for ligne in _journal:
		l.append("  " + ligne)
	_journal.clear()
	# Les zombies et les autres survivants en vue.
	var vus := 0
	for id: int in Net.world._zombies:
		var z: Node3D = Net.world._zombies[id]
		var d := z.global_position.distance_to(ici)
		if d > portee or not Net.world.line_clear(oeil, z.global_position + Vector3(0, 1.3, 0)):
			continue
		if z.is_dead():
			if tout and d < 12.0:
				l.append("  cadavre de zombie en (%.0f, %.0f)" % [z.global_position.x, z.global_position.z])
			continue
		vus += 1
		var traits: Array[String] = []
		traits.append({"idle": "immobile", "walk": "erre", "chase": "TE POURSUIT ou poursuit quelqu'un", "attack": "FRAPPE", "stagger": "sonné", "down": "à terre"}.get(z.mode, z.mode))
		if z._perso.casque:
			traits.append("casqué")
		if z.genre == "claqueur":
			traits.append("tête couverte d'excroissances (claqueur)")
		if z.stature > 1.1:
			traits.append("énorme")
		if z._perso.tete_stade > 0:
			traits.append("crâne %s" % ["", "entamé", "enfoncé", "défoncé"][z._perso.tete_stade])
		var face := (-z.global_transform.basis.z).dot((ici - z.global_position).normalized())
		traits.append("te fait face" if face > 0.5 else ("te tourne le dos" if face < -0.5 else "de profil"))
		l.append("  ZOMBIE %d à %.1f m en (%.1f, %.1f) : %s" % [id, d, z.global_position.x, z.global_position.z, ", ".join(traits)])
	if vus == 0:
		l.append("  Aucun zombie en vue." + (" (Il fait nuit : tu ne vois qu'à %d m.)" % int(portee) if nuit else ""))
	for id: int in Net.players:
		if id == Net.my_id() or not Net.states.has(id):
			continue
		var p: Vector3 = Net.states[id]["pos"]
		if p.distance_to(ici) <= portee * 1.3 and Net.world.line_clear(oeil, p + Vector3(0, 1.5, 0)):
			var info: Dictionary = Net.players[id]
			var quoi: String = "mort" if info["dead"] else ("endormi" if info.get("asleep", false) else ("tient " + info["weapon"] if info["weapon"] != "" else "mains nues"))
			l.append("  SURVIVANT %s à %.0f m en (%.1f, %.1f), %s%s" % [info["name"], p.distance_to(ici), p.x, p.z, quoi, ", lampe allumée" if info.get("torch", false) else ""])
	if not tout:
		return "\n".join(l)
	# Les objets, les meubles, les ouvertures, les feux tout près.
	for id: int in Net.world_items:
		var p: Vector3 = Net.world_items[id]["pos"]
		if p.distance_to(ici) <= 9.0 and Net.world.line_clear(oeil, p + Vector3(0, 0.15, 0)):
			l.append("  objet %d : %s en (%.1f, %.1f), à %.1f m" % [id, Net.world_items[id]["type"], p.x, p.z, p.distance_to(ici)])
	for b: Dictionary in Layout.batiments():
		var c: Vector3 = b["c"]
		if c.distance_to(ici) > 26.0:
			continue
		l.append("  BÂTIMENT %d (%s) centré en (%.0f, %.0f)" % [b["index"], b["genre"], c.x, c.z])
		for o: Dictionary in Layout.ouvertures(b["index"]):
			var centre := Layout.centre_ouverture(o)
			if centre.distance_to(ici + Vector3(0, 1.0, 0)) > 14.0:
				continue
			var s: Dictionary = Net.openings[int(o["id"])]
			var desc := ""
			if o["type"] == "porte":
				desc = "porte %s" % ("intérieure " if o["mur"] == "cloison" else ("de derrière " if o["mur"] == "fond" else ""))
				desc += "DÉFONCÉE" if int(s["pv"]) <= 0 else ("ouverte" if s["ouverte"] else "fermée")
			else:
				desc = "fenêtre%s, %s" % [" (vitrine)" if float(o["u1"]) - float(o["u0"]) > 1.5 else "", "vitre intacte" if s["vitre"] else "vitre cassée"]
				if int(s["planches"]) > 0:
					desc += ", %d planche(s)" % int(s["planches"])
			l.append("    ouverture %d : %s en (%.1f, %.1f), à %.1f m" % [o["id"], desc, centre.x, centre.z, Vector2(centre.x - ici.x, centre.z - ici.z).length()])
		if bat.is_empty() or int(bat["index"]) != int(b["index"]):
			continue
		for m: Dictionary in Layout.meubles(b["index"]):
			var pm: Vector3 = (m["monde"] as Transform3D).origin
			var note := ""
			if m["butin"] != "":
				note = " — déjà fouillé" if Net.containers.get(int(m["id"]), false) else " — à fouiller"
			elif m["genre"] == "evier":
				note = " — robinet"
			elif m["genre"] == "lit":
				note = " — on peut y dormir"
			l.append("    meuble %d : %s en (%.1f, %.1f)%s" % [m["id"], m["genre"], pm.x, pm.z, note])
	for id: int in Net.fires:
		var pf: Vector3 = Net.fires[id]["pos"]
		if pf.distance_to(ici) < 30.0:
			l.append("  feu %d en (%.1f, %.1f), à %.1f m, encore %d s" % [id, pf.x, pf.z, pf.distance_to(ici), int(Net.fires[id]["reste"])])
	return "\n".join(l)
