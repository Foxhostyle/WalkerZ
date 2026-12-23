extends RefCounted
## L'éclairage intérieur, côté hôte : quels interrupteurs sont levés, qui les touche. Un joueur
## en a un devant lui ; les habitants allument en rentrant et éteignent en partant ou en se
## couchant ; les commerces suivent leurs horaires. On n'y touche que quand l'envie change :
## une lampe qu'un joueur a éteinte le reste. Les règles sont dans sim/lampes.gd.

const Lampes := preload("res://scripts/sim/lampes.gd")
const Layout := preload("res://scripts/layout.gd")
const Quotidien := preload("res://scripts/sim/quotidien.gd")
const Clock := preload("res://scripts/sim/clock.gd")

const TOUR := 5               # le tour de la vallée se fait en autant de passages (une demi-seconde chacun)
const ATTIRE_TOUS := 600.0     # secondes de jeu entre deux regards des morts vers une pièce éclairée
const ATTIRE := 45.0           # … et d'où ils la voient

var srv: Node
var leves := {}                # numéro de pièce -> vrai : l'interrupteur est levé
var _voulu := {}               # dernière envie connue de ceux qui vivent là
var _gens := {}                # logement -> {vivants, eveilles, pieces}
var _rang := 0
var _attire_t := 0.0


func _init(serveur: Node) -> void:
	srv = serveur


## Les pièces et les places de chaque bâtiment, calculées une fois au chargement : en pleine
## partie, cela se verrait (plusieurs millisecondes par maison).
func _prepare() -> void:
	Lampes.all()
	if srv.pop.actors.is_empty():
		return
	for b: Dictionary in Layout.buildings():
		Quotidien.places(int(b["id"]))


## Une partie neuve : chez les joueurs, la lumière est restée allumée.
func neuf() -> void:
	_prepare()
	leves.clear()
	_voulu = {}
	leves[Layout.PLAYER_HOME * Lampes.PAR_BATIMENT] = true
	tout()


func charge(ids: Array) -> void:
	_prepare()
	leves.clear()
	_voulu = {}
	for id in ids:
		leves[int(id)] = true
	# Ce que chacun voulait se retrouve sans rien changer : seule une nouvelle envie touchera un interrupteur.
	_compte()
	for p: Dictionary in Lampes.all():
		_voulu[int(p["id"])] = _envie(p)


## Tous les bâtiments d'un coup, sans rien annoncer (avant que les joueurs n'arrivent, ou un essai).
func tout() -> void:
	_compte()
	for b: Dictionary in Layout.buildings():
		_passe(b, [], [])


func tick() -> void:
	if _rang == 0:
		_compte()
	var leve := []
	var baisse := []
	var tous := Layout.buildings()
	var i := _rang
	while i < tous.size():
		_passe(tous[i], leve, baisse)
		i += TOUR
	_rang = (_rang + 1) % TOUR
	if not leve.is_empty() or not baisse.is_empty():
		Net.broadcast_lamps(leve, baisse)
	if srv.time - _attire_t > ATTIRE_TOUS or srv.time < _attire_t:
		_attire_t = srv.time
		_appelle()


func _passe(b: Dictionary, leve: Array, baisse: Array) -> void:
	# Sans courant, personne ne touche aux interrupteurs : ils restent où ils étaient.
	if srv.ruins.has(int(b["id"])) or not srv.flags.get("courant", true):
		return
	for p: Dictionary in Lampes.of_building(int(b["id"])):
		var id := int(p["id"])
		var envie := _envie(p)
		if envie < 0 or envie == int(_voulu.get(id, -1)):
			continue
		_voulu[id] = envie
		if (envie == 1) == leves.has(id):
			continue
		if envie == 1:
			leves[id] = true
			leve.append(id)
		else:
			leves.erase(id)
			baisse.append(id)


func _envie(p: Dictionary) -> int:
	return Lampes.wish(p, Clock.hour(srv.time), Clock.daylight(srv.time), _gens.get(int(p["building"]), {}))


## Qui habite où, qui y est en ce moment et dans quelle pièce.
func _compte() -> void:
	_gens = {}
	for id in srv.pop.actors:
		var a: Dictionary = srv.pop.actors[id]
		if a["kind"] != "civil" or a["mode"] == "dead" or int(a.get("home", -1)) < 0:
			continue
		var chez := int(a["home"])
		if not _gens.has(chez):
			_gens[chez] = {"vivants": 0, "eveilles": 0, "pieces": {}}
		var g: Dictionary = _gens[chez]
		g["vivants"] += 1
		if a["mode"] in ["sleep", "terre"] or not Layout.inside(Layout.building(chez), a["pos"]):
			continue
		g["eveilles"] += 1
		g["pieces"][Lampes._room_in(Lampes.of_building(chez), a["pos"])] = true


## Un joueur appuie sur l'interrupteur.
func bascule(id: int) -> void:
	if leves.has(id):
		leves.erase(id)
		Net.broadcast_lamps([], [id])
	else:
		leves[id] = true
		Net.broadcast_lamps([id], [])


func eclaire(pos: Vector3) -> bool:
	return Lampes.light_at(pos, leves, srv.flags, srv.ruins)


## Quand toute la vallée est noire, une fenêtre éclairée se voit de loin : les morts y viennent.
func _appelle() -> void:
	if srv.flags.get("courant", true) or Clock.daylight(srv.time) > 0.15:
		return
	var vus := {}
	for w: int in Lampes.lit_windows(leves, srv.flags, srv.windows, srv.ruins):
		var b := w / Lampes.Windows.PAR_BATIMENT
		if not vus.has(b):
			vus[b] = true
			srv.habitants._attire(Layout.doorstep(Layout.building(b), 0.8), ATTIRE)
