extends Node
## Le gibier : lapins, chevreuils et sangliers de la campagne. Tout se décide chez l'hôte.
##
## Un animal n'a ni corps physique ni trajets calculés : c'est une fiche (où il est, ce qu'il
## fait, ce qu'il lui reste de sang) que l'hôte fait vivre dix fois par seconde tant qu'un joueur
## est à moins de 260 m, et qu'il laisse dormir sinon.
##
## Ses sens : la vue (moins loin si l'on est accroupi, immobile, sous les arbres ou de nuit, et
## rien dans son dos), l'ouïe (les pas, selon l'allure) et l'odorat, porté par le vent : sous le
## vent du joueur il le sent de loin, au vent il ne sent rien. Un doute le fait guetter, tête
## haute ; une certitude le fait fuir. Le sanglier, de près ou blessé, peut charger.
##
## Blessé, il saigne, ralentit, laisse des gouttes de sang, se couche plus loin et peut en mourir.
## Mort, on le dépèce au couteau, morceau par morceau.
##
## La piste : chaque animal éveillé laisse une empreinte tous les quelques mètres. À son réveil,
## l'hôte lui invente la piste par laquelle il est arrivé là : en traversant un bois on coupe
## donc des pistes plus ou moins fraîches, qui mènent à l'animal.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")

## cible : combien la carte en porte ; vie ; marche et fuite en m/s ; vue, ouie (facteur), nez en
## mètres ; haut, rayon : le corps (pour savoir si un coup porte) ; pas : mètres entre deux
## empreintes ; viande : morceaux qu'on en tire ; large : fuit jusqu'à cette distance.
const ESPECES := {
	"lapin": {"nom": "lapin", "cible": 90, "vie": 14.0, "marche": 0.7, "fuite": 8.5, "vue": 34.0, "ouie": 1.0, "nez": 18.0,
		"haut": 0.14, "rayon": 0.17, "pas": 2.5, "viande": 1, "large": 45.0},
	"chevreuil": {"nom": "chevreuil", "cible": 44, "vie": 60.0, "marche": 0.9, "fuite": 11.0, "vue": 60.0, "ouie": 1.25, "nez": 70.0,
		"haut": 0.68, "rayon": 0.36, "pas": 4.0, "viande": 4, "large": 110.0},
	"sanglier": {"nom": "sanglier", "cible": 30, "vie": 115.0, "marche": 0.8, "fuite": 9.0, "vue": 28.0, "ouie": 0.9, "nez": 90.0,
		"haut": 0.5, "rayon": 0.4, "pas": 3.5, "viande": 6, "large": 90.0},
}
const EVEIL := 260.0        # à moins de ça d'un joueur, l'animal vit
const SOMMEIL := 320.0
const VU := 230.0           # un joueur apprend l'existence d'un animal (ou de sa piste) à moins de ça
const PLUS_VU := 290.0
const PISTE_MAX := 70       # empreintes gardées par animal
const PISTE_VIE := 900.0    # une empreinte s'efface au bout d'un quart d'heure…
const PISTE_PLUIE := 240.0  # … en quatre minutes sous la pluie
const CARCASSE := 0.8       # jours de jeu avant qu'une carcasse ne soit plus bonne à rien
const DEPECER := 3.0        # distance d'où l'on dépèce
const TIR_ENTENDU := 260.0  # un coup de feu fait détaler tout ce qui vit à cette distance

var serveur: Node = null
var animaux: Dictionary = {}   # id -> fiche : {espece, pos, yaw, mode, hp, saigne, ...}
var vus: Dictionary = {}       # joueur (autre que l'hôte) -> {id d'animal: vrai}
var _eveilles: Dictionary = {} # id -> vrai
var _pas := 0.0
var _veille := 0.0
var _tour := 0
var _rng := RandomNumberGenerator.new()


# --- Le vent ---

## Le vent à cet âge du monde : la direction vers laquelle il souffle (x, z), de longueur sa force
## (de 0,25 à 1). Il tourne lentement ; chacun peut le calculer de son côté.
static func vent(age: float) -> Vector2:
	var angle := 1.3 * sin(age / 700.0) + 0.9 * sin(age / 233.0 + 1.0) + 2.0 * sin(age / 1900.0 + 2.0)
	var force := 0.625 + 0.375 * sin(age / 410.0 + 0.5)
	return Vector2(cos(angle), sin(angle)) * force


## Un cap (x, z) en mots : le nord est vers -z, l'est vers +x.
static func cap(dir: Vector2) -> String:
	var noms := ["le nord", "le nord-est", "l'est", "le sud-est", "le sud", "le sud-ouest", "l'ouest", "le nord-ouest"]
	return noms[posmod(roundi(atan2(dir.x, -dir.y) / (PI / 4.0)), 8)]


## L'âge d'une trace, en mots.
static func fraicheur(secondes: float) -> String:
	if secondes < 45.0:
		return "toute fraîche"
	if secondes < 180.0:
		return "fraîche"
	if secondes < 480.0:
		return "de quelques minutes"
	return "ancienne"


# --- Peuplement ---

## Vrai si l'animal peut se tenir là : sur la carte, hors des murs.
static func _libre(x: float, z: float) -> bool:
	return absf(x) < Layout.LONG - 12.0 and absf(z) < Layout.TERRAIN - 8.0 and Layout.batiment_ici(x, z, 1.2).is_empty()


## Vrai si cet endroit convient à l'espèce pour y vivre.
static func _habitat(espece: String, x: float, z: float) -> bool:
	if not _libre(x, z) or Layout.en_ville(x, z):
		return false
	var bois := Layout.boise(x, z)
	match espece:
		"lapin":
			return bois < 0.5 and absf(Layout.ecart_rue(x, z)) > 9.0
		"chevreuil":
			return bois > 0.15 and absf(Layout.ecart_rue(x, z)) > 25.0
	return bois > 0.6 and absf(Layout.ecart_rue(x, z)) > 30.0


func peupler() -> void:
	_rng.seed = 4711
	for espece: String in ESPECES:
		_ajouter(espece, int(ESPECES[espece]["cible"]), [])


## Ajoute jusqu'à "combien" animaux de cette espèce, par petits groupes, loin des points donnés.
func _ajouter(espece: String, combien: int, loin_de: Array) -> void:
	var essais := 0
	while combien > 0 and essais < 4000:
		essais += 1
		var x := _rng.randf_range(-Layout.LONG + 20.0, Layout.LONG - 20.0)
		var z := _rng.randf_range(-Layout.TERRAIN + 12.0, Layout.TERRAIN - 12.0)
		if not _habitat(espece, x, z):
			continue
		var pres := false
		for p: Vector3 in loin_de:
			pres = pres or Vector2(p.x - x, p.z - z).length() < 380.0
		if pres:
			continue
		var groupe := 1
		if espece == "chevreuil":
			groupe = _rng.randi_range(1, 3)
		elif espece == "sanglier":
			groupe = _rng.randi_range(2, 4)
		for i in mini(groupe, combien):
			var ax := x + _rng.randf_range(-7.0, 7.0) * float(i > 0)
			var az := z + _rng.randf_range(-7.0, 7.0) * float(i > 0)
			if _libre(ax, az):
				creer(espece, Vector3(ax, 0, az))
				combien -= 1


func creer(espece: String, pos: Vector3) -> int:
	var id: int = serveur.next_id
	serveur.next_id += 1
	animaux[id] = {"espece": espece, "pos": Vector3(pos.x, 0, pos.z), "yaw": _rng.randf_range(-PI, PI), "mode": "broute",
		"hp": float(ESPECES[espece]["vie"]), "saigne": 0.0}
	return id


## Chaque jour de jeu, le gibier tué est en partie remplacé, loin des joueurs.
func repeupler() -> void:
	var compte := {}
	for id: int in animaux:
		if animaux[id]["mode"] != "mort":
			compte[animaux[id]["espece"]] = int(compte.get(animaux[id]["espece"], 0)) + 1
	_rng.randomize()
	for espece: String in ESPECES:
		var manque := int(ESPECES[espece]["cible"]) - int(compte.get(espece, 0))
		if manque > 0:
			_ajouter(espece, ceili(manque * 0.3), _joueurs())


## Pour la sauvegarde : les fiches, sans leurs pistes ni ce qui ne sert qu'en mouvement.
func sauver() -> Dictionary:
	var out := {}
	for id: int in animaux:
		var a: Dictionary = animaux[id]
		var fiche := {"espece": a["espece"], "pos": a["pos"], "yaw": a["yaw"], "hp": a["hp"], "saigne": a["saigne"],
			"mode": "mort" if a["mode"] == "mort" else "broute"}
		if a["mode"] == "mort":
			fiche["mort_a"] = a["mort_a"]
			fiche["viande"] = a["viande"]
		out[id] = fiche
	return out


func charger(fiches: Variant) -> void:
	animaux.clear()
	if not (fiches is Dictionary):
		peupler()   # une partie d'avant le gibier
		return
	for id: int in fiches:
		if ESPECES.has(fiches[id].get("espece", "")):
			animaux[id] = fiches[id]


# --- La vie ---

func _joueurs() -> Array:
	var out := []
	for peer: int in Net.players:
		if Net.states.has(peer) and Net.states[peer].has("pos"):
			out.append(Net.states[peer]["pos"])
	return out


func _process(delta: float) -> void:
	if serveur == null:
		return
	_veille += delta
	if _veille >= 0.5:
		_veiller()
		_veille = 0.0
	_pas += delta
	if _pas < 0.1:
		return
	var dt := _pas
	_pas = 0.0
	_tour += 1
	for id: int in _eveilles.keys():
		_vivre(id, animaux[id], dt)


## Éveille les animaux proches d'un joueur, endort les autres, annonce à chacun ceux qui l'entourent.
func _veiller() -> void:
	var joueurs := _joueurs()
	var age: float = serveur.age
	for id: int in animaux.keys():
		var a: Dictionary = animaux[id]
		var d := 1e9
		for p: Vector3 in joueurs:
			d = minf(d, Vector2(p.x - a["pos"].x, p.z - a["pos"].z).length())
		if a["mode"] == "mort" and age - float(a["mort_a"]) > CARCASSE * Items.JOUR:
			_retirer(id)
			continue
		if _eveilles.has(id):
			if d > SOMMEIL and not (float(a["saigne"]) > 0.0 and a["mode"] != "mort"):
				_endormir(id)
			else:
				_effacer_piste(id, a, age)
		elif d < EVEIL:
			_eveiller(id, a)
	# Qui voit quoi : l'animal lui-même, ou un bout de sa piste.
	for peer: int in Net.players:
		if peer == 1:
			continue
		if not vus.has(peer):
			vus[peer] = {}
		if not Net.states.has(peer) or not multiplayer.get_peers().has(peer):
			continue
		var chez: Vector3 = Net.states[peer]["pos"]
		var connus: Dictionary = vus[peer]
		for id: int in _eveilles:
			var d := _distance_piste(animaux[id], chez)
			if connus.has(id):
				if d > PLUS_VU:
					connus.erase(id)
					Net._animal_removed.rpc_id(peer, id)
			elif d < VU:
				connus[id] = true
				Net._animal_added.rpc_id(peer, id, _public(animaux[id]))
	for peer: int in vus.keys():
		if not Net.players.has(peer):
			vus.erase(peer)


## Ce qu'un joueur a besoin de savoir d'un animal.
static func _public(a: Dictionary) -> Dictionary:
	return {"espece": a["espece"], "pos": a["pos"], "yaw": a["yaw"], "mode": a["mode"], "piste": a.get("piste", [])}


static func _distance_piste(a: Dictionary, p: Vector3) -> float:
	var d := Vector2(p.x - a["pos"].x, p.z - a["pos"].z).length()
	var piste: Array = a.get("piste", [])
	for i in range(0, piste.size(), 6):
		d = minf(d, Vector2(p.x - float(piste[i][0]), p.z - float(piste[i][1])).length())
	return d


func _eveiller(id: int, a: Dictionary) -> void:
	_eveilles[id] = true
	a["piste"] = []
	a["t"] = _rng.randf_range(2.0, 10.0)
	a["parcouru"] = 0.0
	a["goutte"] = 0.0
	a["sens"] = _rng.randf_range(0.0, 0.3)
	if a["mode"] != "mort":
		a["mode"] = "broute"
		_inventer_piste(a)
	Net.animals[id] = a
	Net.animal_added.emit(id)


func _endormir(id: int) -> void:
	_eveilles.erase(id)
	animaux[id]["piste"] = []
	for peer: int in vus:
		if vus[peer].erase(id) and multiplayer.get_peers().has(peer):
			Net._animal_removed.rpc_id(peer, id)
	Net.animals.erase(id)
	Net.animal_removed.emit(id)


func _retirer(id: int) -> void:
	if _eveilles.has(id):
		_endormir(id)
	animaux.erase(id)


## La piste par laquelle l'animal est arrivé là où on le trouve : on la remonte à l'envers, en
## serpentant, de plus en plus ancienne.
func _inventer_piste(a: Dictionary) -> void:
	var espece: Dictionary = ESPECES[a["espece"]]
	var pas := float(espece["pas"])
	var p := Vector2(a["pos"].x, a["pos"].z)
	var angle := _rng.randf_range(-PI, PI)   # le sens d'où il vient
	var quand: float = serveur.age
	var piste := []
	for i in (16 if a["espece"] == "lapin" else 46):
		angle += _rng.randf_range(-0.45, 0.45)
		var suivant := p + Vector2(cos(angle), sin(angle)) * pas
		if not _libre(suivant.x, suivant.y):
			break
		quand -= pas / float(espece["marche"]) * _rng.randf_range(1.5, 4.5)   # il s'arrête, broute, repart
		var marche := p - suivant   # il allait de "suivant" vers "p"
		if absf(Layout.ecart_rue(suivant.x, suivant.y)) > 4.5:
			piste.push_front([suivant.x, suivant.y, atan2(-marche.x, -marche.y), quand, 0])
		p = suivant
	a["piste"] = piste


## Les empreintes trop vieilles (ou lavées par la pluie) disparaissent, les plus anciennes d'abord.
func _effacer_piste(id: int, a: Dictionary, age: float) -> void:
	var piste: Array = a["piste"]
	var vie := PISTE_PLUIE if serveur.rain else PISTE_VIE
	var n := 0
	while n < piste.size() and (age - float(piste[n][3]) > vie or piste.size() - n > PISTE_MAX):
		n += 1
	if n == 0:
		return
	a["piste"] = piste.slice(n)
	Net.animals[id] = a
	Net.piste_changed.emit()
	for peer: int in vus:
		if vus[peer].has(id) and multiplayer.get_peers().has(peer):
			Net._animal_coupe.rpc_id(peer, id, n)


func _trace(id: int, a: Dictionary, sang: bool) -> void:
	var pos: Vector3 = a["pos"]
	if not sang and absf(Layout.ecart_rue(pos.x, pos.z)) < 4.5:
		return   # le goudron ne garde pas d'empreinte
	var t := [pos.x + (_rng.randf_range(-0.25, 0.25) if sang else 0.0), pos.z + (_rng.randf_range(-0.25, 0.25) if sang else 0.0),
		a["yaw"], serveur.age, 1 if sang else 0]
	(a["piste"] as Array).append(t)
	Net.piste_changed.emit()
	for peer: int in vus:
		if vus[peer].has(id) and multiplayer.get_peers().has(peer):
			Net._animal_trace.rpc_id(peer, id, t)


func _vivre(id: int, a: Dictionary, dt: float) -> void:
	if a["mode"] == "mort":
		return
	var espece: Dictionary = ESPECES[a["espece"]]
	# Le sang qu'il perd.
	if float(a["saigne"]) > 0.0:
		a["hp"] = float(a["hp"]) - float(a["saigne"]) * dt
		if float(a["saigne"]) < 0.25:
			a["saigne"] = maxf(0.0, float(a["saigne"]) - 0.004 * dt)   # une plaie légère se referme
		if float(a["hp"]) <= 0.0:
			_mourir(id, a)
			return
	# Ses sens, trois fois par seconde.
	a["sens"] = float(a["sens"]) - dt
	if float(a["sens"]) <= 0.0:
		a["sens"] = 0.3
		_percevoir(a)
	a["t"] = float(a["t"]) - dt
	var avant: Vector3 = a["pos"]
	var mode: String = a["mode"]
	var forme := clampf(float(a["hp"]) / float(espece["vie"]), 0.35, 1.0)
	match mode:
		"broute":
			if float(a["t"]) <= 0.0:
				_flaner(a)
		"marche":
			if _avancer(a, a["but"], float(espece["marche"]), dt) or float(a["t"]) <= 0.0:
				a["mode"] = "broute"
				a["t"] = _rng.randf_range(4.0, 16.0)
		"guet":
			if float(a["t"]) <= 0.0:
				a["mode"] = "broute"
				a["t"] = _rng.randf_range(3.0, 8.0)
		"couche":
			pass   # il ne se relève que si on l'approche (voir "_percevoir")
		"fuite":
			var peur: Vector3 = a["peur"]
			var loin: Vector3 = a["pos"] - peur
			loin.y = 0
			var d := loin.length()
			if d > float(espece["large"]) and float(a["t"]) <= 0.0:
				# Hors de danger : il s'arrête et écoute. Mal en point, il se couche.
				a["mode"] = "couche" if forme < 0.6 and float(a["saigne"]) > 0.0 else "guet"
				a["t"] = _rng.randf_range(4.0, 9.0)
			else:
				var dir := loin.normalized() if d > 0.1 else Vector3(1, 0, 0)
				dir = dir.rotated(Vector3.UP, float(a.get("biais", 0.0)))
				_avancer(a, a["pos"] + dir * 12.0, float(espece["fuite"]) * forme, dt)
		"charge":
			var cible: int = a["cible"]
			if not Net.states.has(cible) or Net.players.get(cible, {}).get("dead", true) or float(a["t"]) <= 0.0:
				_fuir(a, a["peur"])
			else:
				var but: Vector3 = Net.states[cible]["pos"]
				a["peur"] = but
				_avancer(a, but, 8.0 * forme, dt)
				if Vector2(but.x - a["pos"].x, but.z - a["pos"].z).length() < 1.1:
					serveur.damage_player(cible, 24)
					Net.notify(cible, "Le sanglier te renverse.")
					_fuir(a, but)
	# Ce qu'il laisse derrière lui.
	var fait := (a["pos"] as Vector3).distance_to(avant)
	if fait > 0.0:
		a["parcouru"] = float(a["parcouru"]) + fait
		if float(a["parcouru"]) >= float(espece["pas"]):
			a["parcouru"] = 0.0
			_trace(id, a, false)
		if float(a["saigne"]) > 0.0:
			a["goutte"] = float(a["goutte"]) + fait
			if float(a["goutte"]) >= clampf(2.2 / float(a["saigne"]), 1.2, 9.0):
				a["goutte"] = 0.0
				_trace(id, a, true)
	# On prévient ceux qui le voient : souvent s'il bouge, de loin en loin sinon.
	if fait > 0.0 or mode != a["mode"] or _tour % 10 == id % 10:
		for peer: int in vus:
			if vus[peer].has(id) and multiplayer.get_peers().has(peer):
				Net._animal_state.rpc_id(peer, id, a["pos"], a["yaw"], a["mode"])


func _flaner(a: Dictionary) -> void:
	for essai in 6:
		var angle := _rng.randf_range(-PI, PI)
		var but: Vector3 = a["pos"] + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(6.0, 22.0)
		if _habitat(a["espece"], but.x, but.z):
			a["but"] = but
			a["mode"] = "marche"
			a["t"] = 40.0
			return
	a["t"] = _rng.randf_range(3.0, 8.0)


## Fait un pas vers "but" en contournant les murs. Renvoie vrai une fois arrivé.
func _avancer(a: Dictionary, but: Vector3, vitesse: float, dt: float) -> bool:
	var pos: Vector3 = a["pos"]
	var vers := Vector3(but.x - pos.x, 0, but.z - pos.z)
	if vers.length() < 0.4:
		return true
	var dir := vers.normalized()
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
		var essai := dir.rotated(Vector3.UP, angle)
		var devant := pos + essai * maxf(2.5, vitesse * 0.35)
		if _libre(devant.x, devant.z):
			dir = essai
			if angle != 0.0 and a["mode"] == "fuite":
				a["biais"] = clampf(float(a.get("biais", 0.0)) + angle * 0.5, -1.4, 1.4)
			break
	var voulu := atan2(-dir.x, -dir.z)
	a["yaw"] = lerp_angle(a["yaw"], voulu, minf(1.0, dt * 8.0))
	a["pos"] = pos + dir * minf(vitesse * dt, vers.length())
	return false


func _fuir(a: Dictionary, danger: Vector3) -> void:
	a["mode"] = "fuite"
	a["peur"] = danger
	a["t"] = _rng.randf_range(5.0, 9.0)
	a["biais"] = _rng.randf_range(-0.5, 0.5)


## Ce que l'animal perçoit des joueurs : 0 rien, 1 un doute, 2 une certitude.
## "joueur" : {pos, speed, crouched}. Séparé du reste pour pouvoir être essayé seul.
func perception(a: Dictionary, joueur: Dictionary, age: float, pluie: bool) -> int:
	var espece: Dictionary = ESPECES[a["espece"]]
	var chez: Vector3 = joueur["pos"]
	var vers := Vector3(chez.x - a["pos"].x, 0, chez.z - a["pos"].z)
	var d := vers.length()
	if d > 130.0:
		return 0
	var niveau := 0
	var allure := float(joueur.get("speed", 0.0))
	var accroupi: bool = joueur.get("crouched", false)
	# L'ouïe : les pas portent selon l'allure ; la pluie les couvre.
	var bruit := 0.0
	if allure > 0.3:
		bruit = 5.0 if accroupi else (16.0 if allure < 3.6 else 38.0)
	bruit *= float(espece["ouie"]) * (0.5 if pluie else 1.0)
	if d < bruit:
		niveau = 2 if d < bruit * 0.5 else 1
	# L'odorat : le vent porte l'odeur du joueur vers ceux qui sont sous son vent.
	var souffle := vent(age)
	var nez := 3.5
	if d > 0.1 and Vector2(-vers.x, -vers.z).normalized().dot(souffle.normalized()) > 0.75:
		nez = float(espece["nez"]) * souffle.length() * (0.6 if pluie else 1.0)
	if d < nez:
		niveau = maxi(niveau, 2 if d < nez * 0.5 else 1)
	# La vue : large sur les côtés, aveugle derrière ; la tête dans l'herbe, il voit moins loin.
	var vue := float(espece["vue"])
	vue *= 0.5 if accroupi else 1.0
	vue *= 0.6 if allure < 0.3 else 1.0
	vue *= 0.5 if Layout.nuit(Layout.heure(age)) else 1.0
	vue *= 0.6 if maxf(Layout.boise(chez.x, chez.z), Layout.boise(a["pos"].x, a["pos"].z)) > 0.5 else 1.0
	vue *= 0.65 if a["mode"] == "broute" else 1.0
	if d < vue and niveau < 2:
		var face := Vector3(-sin(a["yaw"]), 0, -cos(a["yaw"]))
		if d < 0.1 or face.dot(vers / d) > -0.87:
			if Net.world == null or Net.world.line_clear(a["pos"] + Vector3(0, float(espece["haut"]) + 0.2, 0), chez + Vector3(0, 1.0 if accroupi else 1.5, 0)):
				niveau = maxi(niveau, 2 if d < vue * 0.5 else 1)
	return niveau


func _percevoir(a: Dictionary) -> void:
	if a["mode"] == "charge":
		return
	var pire := 0
	var qui := -1
	var ou := Vector3.ZERO
	for peer: int in Net.players:
		if not Net.states.has(peer) or not Net.states[peer].has("pos") or Net.players[peer].get("dead", false):
			continue
		var niveau := perception(a, Net.states[peer], serveur.age, serveur.rain)
		if niveau > pire:
			pire = niveau
			qui = peer
			ou = Net.states[peer]["pos"]
	if pire == 0:
		return
	var d := (a["pos"] as Vector3).distance_to(ou)
	match a["mode"]:
		"fuite":
			a["peur"] = ou
			if pire == 2:
				a["t"] = maxf(float(a["t"]), 3.0)
		"couche":
			# À bout de forces, il ne se relève que si on arrive sur lui.
			if d < 14.0:
				_fuir(a, ou)
		"guet":
			# Une certitude, ou un doute qui dure : il part. Sinon il reste aux aguets.
			a["doute"] = float(a.get("doute", 0.0)) + 0.3
			if pire == 2 or float(a["doute"]) > 2.0:
				_decider(a, qui, ou, d)
			else:
				a["t"] = maxf(float(a["t"]), 1.5)
		_:
			if pire == 2:
				_decider(a, qui, ou, d)
			else:
				a["mode"] = "guet"
				a["doute"] = 0.0
				a["t"] = _rng.randf_range(2.5, 4.5)
				a["yaw"] = atan2(-(ou.x - a["pos"].x), -(ou.z - a["pos"].z))


## Fuir, ou pour un sanglier surpris de près (surtout blessé), charger.
func _decider(a: Dictionary, qui: int, ou: Vector3, d: float) -> void:
	if a["espece"] == "sanglier" and d < 9.0 and _rng.randf() < (0.75 if float(a["saigne"]) > 0.0 else 0.3):
		a["mode"] = "charge"
		a["cible"] = qui
		a["peur"] = ou
		a["t"] = 6.0
	else:
		_fuir(a, ou)


## Un coup de feu : tout ce qui vit alentour détale.
func detonation(pos: Vector3) -> void:
	for id: int in _eveilles:
		var a: Dictionary = animaux[id]
		if a["mode"] != "mort" and a["mode"] != "charge" and (a["pos"] as Vector3).distance_to(pos) < TIR_ENTENDU:
			_fuir(a, pos)


# --- La chasse ---

## L'animal que touche un tir parti de "oeil" vers "dir", avant "portee" : [id, distance, vrai
## si la zone vitale (l'avant du corps) est atteinte], ou [] si aucun.
func viser(oeil: Vector3, dir: Vector3, portee: float, gerbe: float) -> Array:
	var out := []
	for id: int in _eveilles:
		var a: Dictionary = animaux[id]
		if a["mode"] == "mort":
			continue
		var espece: Dictionary = ESPECES[a["espece"]]
		var haut := float(espece["haut"]) * (0.5 if a["mode"] == "couche" else 1.0)
		var centre: Vector3 = a["pos"] + Vector3(0, haut, 0)
		var le_long := (centre - oeil).dot(dir)
		if le_long < 0.2 or le_long > portee:
			continue
		var rayon := float(espece["rayon"])
		var ecart := (centre - (oeil + dir * le_long)).length()
		if ecart > rayon * 1.25 + gerbe * le_long:
			continue
		if Net.world != null and not Net.world.line_clear(oeil, centre):
			continue
		var coeur := centre + Vector3(-sin(a["yaw"]), 0, -cos(a["yaw"])) * rayon * 0.9
		var ecart_coeur := (coeur - (oeil + dir * (coeur - oeil).dot(dir))).length()
		portee = le_long
		out = [id, le_long, ecart_coeur < rayon * 0.6 + gerbe * le_long * 0.5]
	return out


## L'animal qu'atteint un coup d'arme blanche : [id, écart à l'axe du regard], ou [].
func a_portee(pieds: Vector3, devant: Vector3, portee: float, ecart_max: float) -> Array:
	var out := []
	for id: int in _eveilles:
		var a: Dictionary = animaux[id]
		if a["mode"] == "mort":
			continue
		var vers := Vector3(a["pos"].x - pieds.x, 0, a["pos"].z - pieds.z)
		var rayon := float(ESPECES[a["espece"]]["rayon"])
		if vers.length() > portee + rayon:
			continue
		var le_long := vers.dot(devant)
		if le_long < 0.0:
			continue
		var ecart := maxf(0.0, (vers - devant * le_long).length() - rayon)
		if ecart < ecart_max:
			ecart_max = ecart
			out = [id, ecart]
	return out


## Un coup porte. "force" : de 0 à 1, ce qu'il reste de la décharge à cette distance.
func toucher(id: int, arme: Dictionary, vital: bool, depuis: Vector3, peer: int, force := 1.0) -> void:
	if not animaux.has(id) or animaux[id]["mode"] == "mort":
		return
	var a: Dictionary = animaux[id]
	var degats := float(arme["degats"]) * force * (2.2 if vital else 1.0)
	var tranche: bool = arme.get("feu", false) or arme.get("pointe", false)
	a["hp"] = float(a["hp"]) - degats
	a["saigne"] = float(a["saigne"]) + degats * (0.012 if tranche else 0.003)
	_trace(id, a, true)
	Net.send_animal_event(id, "touche")
	if float(a["hp"]) <= 0.0:
		_mourir(id, a)
		return
	a["goutte"] = 0.0
	if a["espece"] == "sanglier" and (a["pos"] as Vector3).distance_to(depuis) < 12.0 and _rng.randf() < 0.6 and Net.states.has(peer):
		a["mode"] = "charge"
		a["cible"] = peer
		a["peur"] = depuis
		a["t"] = 6.0
	else:
		_fuir(a, depuis)


func _mourir(id: int, a: Dictionary) -> void:
	a["mode"] = "mort"
	a["hp"] = 0.0
	a["saigne"] = 0.0
	a["mort_a"] = serveur.age
	a["viande"] = int(ESPECES[a["espece"]]["viande"])
	_trace(id, a, true)
	Net.send_animal_event(id, "meurt")


## Dépecer : un morceau de viande par geste, au couteau.
func depecer(peer: int, id: int) -> void:
	if not animaux.has(id) or animaux[id]["mode"] != "mort" or not Net.states.has(peer):
		return
	var a: Dictionary = animaux[id]
	var pdata: Dictionary = serveur._alive(peer)
	if pdata.is_empty() or (a["pos"] as Vector3).distance_to(Net.states[peer]["pos"]) > DEPECER + 1.0:
		return
	var couteau := false
	for it in pdata["items"]:
		couteau = couteau or it["type"] == "couteau"
	if not couteau:
		Net.notify(peer, "Il te faut un couteau pour dépecer.")
		return
	var id_objet: int = serveur.next_id
	serveur.next_id += 1
	var angle := _rng.randf_range(-PI, PI)
	var ou: Vector3 = a["pos"] + Vector3(cos(angle), 0, sin(angle)) * (float(ESPECES[a["espece"]]["rayon"]) + 0.45) + Vector3(0, 0.05, 0)
	# La viande se garde une demi-journée à compter de la mort de la bête.
	serveur._add_world_item(id_objet, "viande_crue", ou, float(a["mort_a"]) + float(Items.TYPES["viande_crue"]["perime"]) * Items.JOUR)
	a["viande"] = int(a["viande"]) - 1
	Net.broadcast_sound("objet", a["pos"] + Vector3(0, 0.3, 0))
	if int(a["viande"]) <= 0:
		Net.notify(peer, "Il ne reste rien à tirer de cette carcasse.")
		_retirer(id)
	else:
		Net.notify(peer, "Tu découpes un morceau de viande.")
