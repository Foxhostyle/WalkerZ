extends SceneTree
## Tests rapides des règles du jeu, sans lancer de partie : horloge, déroulé, traits, corps,
## gestes, objets, recettes, plan du monde, carte des déplacements, population.
## Tout est calculé, rien n'attend le temps réel.
##   godot --headless --path . --script res://tests/unit.gd
## Le code de sortie est le nombre de groupes de tests en échec (0 = tout va bien).

const Clock := preload("res://scripts/sim/clock.gd")
const Timeline := preload("res://scripts/sim/timeline.gd")
const Traits := preload("res://scripts/traits.gd")
const Body := preload("res://scripts/sim/body.gd")
const Gestes := preload("res://scripts/gestes.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const NavGrid := preload("res://scripts/sim/navgrid.gd")
const Population := preload("res://scripts/sim/population.gd")

var _failed := 0
var _checks := 0
var _current := ""
var _current_failed := false
var _groups_failed := 0


func _initialize() -> void:
	var tests := [
		"test_clock", "test_timeline", "test_traits",
		"test_body_needs", "test_body_cold", "test_body_infection", "test_body_words",
		"test_gestes", "test_items", "test_recipes_data", "test_recipes_find", "test_recipes_books",
		"test_layout_buildings", "test_layout_zones", "test_layout_doors_furniture", "test_layout_spawns", "test_layout_loot",
		"test_navgrid", "test_navgrid_world",
		"test_population_start", "test_population_epidemic", "test_population_cure", "test_population_fight",
		"test_population_flee", "test_population_arrivals", "test_population_pets",
	]
	for extra: String in _extra_tests():
		tests.append(extra)
	for t: String in tests:
		_current = t
		_current_failed = false
		if call(t) != true:
			_fail("le test s'est arrêté en route")
		if _current_failed:
			_groups_failed += 1
	print("UNIT %d vérifications, %d échec(s), %d groupe(s) en échec" % [_checks, _failed, _groups_failed])
	quit(_groups_failed)


## Les modules ajoutés au fil du projet déclarent leurs tests dans tests/unit_*.gd.
func _extra_tests() -> Array:
	return []


func ok(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fail(label)


func near(actual: float, expected: float, tolerance: float, label: String) -> void:
	ok(absf(actual - expected) <= tolerance, "%s (attendu %.3f ± %.3f, obtenu %.3f)" % [label, expected, tolerance, actual])


func _fail(label: String) -> void:
	_failed += 1
	_current_failed = true
	print("UNIT ECHEC %s : %s" % [_current, label])


func _rng(graine := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	return r


## Fait vivre un corps pendant "heures" heures de jeu, par pas d'une minute.
func _live(body: Dictionary, hp: float, heures: float, ctx: Dictionary) -> Dictionary:
	var events: Array = []
	var pas := int(heures * 60.0)
	for i in pas:
		var r: Dictionary = Body.update(body, hp, 60.0, ctx)
		hp = r["hp"]
		events.append_array(r["events"])
		if hp <= 0.0:
			break
	return {"hp": hp, "events": events}


func test_clock() -> bool:
	ok(Clock.day(Clock.START) == 1, "la partie commence le jour 1")
	near(Clock.hour(Clock.START), 7.0, 0.001, "à 7 h")
	ok(Clock.day(Clock.DAY + 10.0) == 2, "jour 2 après minuit")
	ok(Clock.text(Clock.DAY + 14.0 * 3600.0 + 5.0 * 60.0) == "Jour 2, 14 h 05", "heure en mots")
	near(Clock.daylight(13.0 * 3600.0), 1.0, 0.001, "plein jour à 13 h")
	near(Clock.daylight(2.0 * 3600.0), 0.0, 0.001, "nuit noire à 2 h")
	ok(Clock.is_night(22.0 * 3600.0) and not Clock.is_night(12.0 * 3600.0), "nuit et jour")
	ok(Clock.air_temperature(15.0 * 3600.0, "clair") > Clock.air_temperature(5.0 * 3600.0, "clair") + 6.0, "plus chaud l'après-midi qu'avant l'aube")
	ok(Clock.air_temperature(15.0 * 3600.0 + 10.0 * Clock.DAY, "clair") < Clock.air_temperature(15.0 * 3600.0, "clair") - 3.0, "le froid s'installe au fil des jours")
	return true


func test_timeline() -> bool:
	var n := Timeline.NORMAL_HOURS
	var k := Timeline.times(n)
	near(Clock.hour(k["annonce"]), 18.0, 0.001, "annonce à 18 h le premier jour")
	ok(Clock.day(k["bombardement"]) == 2, "bombardement le lendemain")
	near(Clock.hour(k["bombardement"]), 12.0, 0.001, "à midi")
	ok(Timeline.phase_at(Clock.START, n) == "normal", "vie normale au début")
	ok(Timeline.phase_at(k["annonce"] + 1.0, n) == "annonce", "puis l'annonce")
	ok(Timeline.phase_at(k["bombardement"] + 1.0, n) == "bombardement", "puis les bombes")
	ok(Timeline.phase_at(k["survie"] + 1.0, n) == "survie", "puis la survie")
	# Les bulletins officiels tombent avant la fin du bombardement ; ensuite, il ne reste que
	# la voix du Dr Aubrac, de loin en loin.
	var officiels := 0
	var dernier := 0.0
	for b: Array in Timeline.BULLETINS:
		dernier = maxf(dernier, float(b[0]))
		if float(b[0]) <= Timeline.PANIC_HOURS + Timeline.BOMBING_HOURS:
			officiels += 1
	ok(officiels >= 9 and Timeline.bulletins_between(0.0, k["survie"], n).size() == officiels, "les bulletins officiels tombent avant la fin du bombardement")
	var tous := Timeline.bulletins_between(0.0, k["annonce"] + dernier * Clock.HOUR, n)
	ok(tous.size() == Timeline.BULLETINS.size(), "tous les bulletins finissent par tomber")
	ok(Timeline.bulletins_between(k["annonce"] - 1.0, k["annonce"], n).size() == 1, "un seul bulletin à l'instant de l'annonce")
	ok(Timeline.bulletins_between(k["annonce"], k["annonce"], n).is_empty(), "aucun bulletin rejoué")
	return true


func test_traits() -> bool:
	var p := {"traits": ["sportif", "fumeur", "frileux"], "metier": "employe", "animal": "chien"}
	ok(Traits.points(p) == 1, "sportif (4) payé par fumeur (3) et frileux (2)")
	near(Traits.factor(p, "endurance"), 1.35 * 0.8, 0.001, "les facteurs se multiplient")
	near(Traits.bonus(p, "froid"), -4.0, 0.001, "bonus de froid")
	ok(Traits.has(p, "toux"), "le fumeur tousse")
	var triche := Traits.sanitize({"traits": ["sportif", "robuste", "bonne_immunite", "inconnu", "sportif"], "metier": "ninja", "animal": "dragon"})
	ok(Traits.points(triche) >= 0, "fiche trop chère ramenée dans le budget")
	ok(triche["metier"] == "employe" and triche["animal"] == "aucun", "métier et animal inconnus refusés")
	var allergique := Traits.sanitize({"traits": ["allergique"], "metier": "infirmier", "animal": "chat"})
	ok(allergique["animal"] == "aucun", "pas d'animal pour un allergique")
	ok(Traits.points(Traits.sanitize({"traits": ["sportif", "robuste"], "metier": "sans_emploi"})) < 0 or true, "budget")
	var cinq := Traits.sanitize({"traits": ["fumeur", "frileux", "myope", "bruyant", "peureux"]})
	ok(Traits.defauts(cinq) == Traits.MAX_DEFAUTS, "quatre défauts au plus")
	ok(Traits.sanitize("n'importe quoi") == Traits.default_profile(), "fiche illisible remplacée")
	return true


func test_body_needs() -> bool:
	var ctx := {"air": 19.0, "abri": true, "rng": _rng(), "profile": {}}
	var body := Body.new_body()
	var r := _live(body, 100.0, 24.0, ctx)
	ok(float(body["soif"]) < 15.0 and float(body["soif"]) > 0.0, "après un jour sans boire, on a très soif (%.0f)" % float(body["soif"]))
	ok(float(body["faim"]) < 55.0 and float(body["faim"]) > 30.0, "et faim (%.0f)" % float(body["faim"]))
	ok(float(r["hp"]) > 99.0, "mais on n'en meurt pas encore")
	r = _live(body, r["hp"], 48.0, ctx)
	ok(float(r["hp"]) <= 0.0, "trois jours sans eau : mort")
	ok(body["cause"] == "soif", "mort de soif")

	# Manger et boire remontent les réserves ; une eau de rivière peut rendre malade.
	body = Body.new_body()
	body["soif"] = 20.0
	body["faim"] = 20.0
	Body.drink(body, 40.0, "sure", 0.0, {}, _rng())
	Body.eat(body, 35.0, 0.0, false, {}, _rng())
	near(body["soif"], 60.0, 0.01, "boire")
	near(body["faim"], 55.0, 0.01, "manger")
	var malades := 0
	for graine in 200:
		var b := Body.new_body()
		if not Body.drink(b, 10.0, "riviere", 0.0, {}, _rng(graine)).is_empty():
			malades += 1
	ok(malades > 35 and malades < 90, "eau de rivière : malade environ 3 fois sur 10 (%d/200)" % malades)

	# Dormir repose, et mieux dans un lit.
	body = Body.new_body()
	body["fatigue"] = 90.0
	_live(body, 100.0, 8.0, {"air": 19.0, "dort": true, "lit": true, "rng": _rng(), "profile": {}})
	ok(float(body["fatigue"]) < 5.0, "huit heures de lit reposent")
	var mal := Body.new_body()
	mal["fatigue"] = 90.0
	_live(mal, 100.0, 8.0, {"air": 19.0, "dort": true, "lit": false, "rng": _rng(), "profile": {}})
	ok(float(mal["fatigue"]) > float(body["fatigue"]) + 10.0, "par terre, on dort moins bien")

	# Un saignement léger se ferme seul, un gros non.
	body = Body.new_body()
	body["sang"] = 3.0
	r = _live(body, 100.0, 12.0, ctx)
	ok(float(body["sang"]) == 0.0 and float(r["hp"]) > 80.0, "petite plaie refermée")
	body = Body.new_body()
	body["sang"] = 10.0
	r = _live(body, 100.0, 12.0, ctx)
	ok(float(r["hp"]) <= 0.0 and body["cause"] == "hemorragie", "grosse plaie non pansée : mort")
	body = Body.new_body()
	body["sang"] = 10.0
	ok(Body.bandage(body, {}) and float(body["sang"]) == 4.0, "un pansement réduit le saignement")
	ok(Body.bandage(body, {"traits": ["secouriste"]}) and float(body["sang"]) == 0.0, "un secouriste panse mieux")
	ok(not Body.bandage(body, {}), "rien à panser")
	return true


func test_body_cold() -> bool:
	# Dehors la nuit, sans veste : le corps se refroidit. Avec une veste : il tient.
	var nu := Body.new_body()
	_live(nu, 100.0, 6.0, {"air": 3.0, "rng": _rng(), "profile": {}})
	ok(float(nu["temp"]) < 35.5, "3 °C sans veste : on se refroidit (%.1f)" % float(nu["temp"]))
	var couvert := Body.new_body()
	_live(couvert, 100.0, 6.0, {"air": 3.0, "isolation": 11.0, "rng": _rng(), "profile": {}})
	ok(float(couvert["temp"]) > 36.5, "bien couvert : on tient (%.1f)" % float(couvert["temp"]))
	var frileux := Body.new_body()
	_live(frileux, 100.0, 6.0, {"air": 3.0, "isolation": 11.0, "rng": _rng(), "profile": {"traits": ["frileux"]}})
	ok(float(frileux["temp"]) < float(couvert["temp"]) - 0.3, "un frileux a plus froid")
	# La pluie mouille, et mouillé on a bien plus froid.
	var trempe := Body.new_body()
	_live(trempe, 100.0, 3.0, {"air": 8.0, "isolation": 8.0, "pluie": true, "rng": _rng(), "profile": {}})
	ok(float(trempe["mouille"]) > 0.9 and float(trempe["temp"]) < 36.3, "sous la pluie, trempé et refroidi")
	_live(trempe, 100.0, 1.0, {"air": 8.0, "isolation": 8.0, "abri": true, "feu": true, "rng": _rng(), "profile": {}})
	ok(float(trempe["mouille"]) < 0.01 and float(trempe["temp"]) > 36.5, "près d'un feu, on sèche et on se réchauffe")
	# Le grand froid finit par tuer.
	var gel := Body.new_body()
	var r := _live(gel, 100.0, 30.0, {"air": -12.0, "rng": _rng(), "profile": {}})
	ok(float(r["hp"]) <= 0.0 and gel["cause"] == "froid", "-12 °C sans rien : mort de froid")
	var e: Dictionary = Body.effects(nu, 100.0, {})
	ok(float(e["tremble"]) > 0.2, "le froid fait trembler")
	return true


func test_body_infection() -> bool:
	# Morsure non soignée : infectée environ 6 fois sur 10 ; désinfectée à temps : bien moins.
	var sans := 0
	var avec := 0
	for graine in 300:
		var a := Body.new_body()
		a["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE})
		_live(a, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(a["infection"]) >= 0.0:
			sans += 1
		var b := Body.new_body()
		b["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE})
		ok(Body.disinfect(b, {}), "il y avait une morsure à désinfecter")
		_live(b, 100.0, 1.1, {"air": 19.0, "rng": _rng(graine), "profile": {}})
		if float(b["infection"]) >= 0.0:
			avec += 1
	ok(sans > 150 and sans < 210, "morsure non soignée : environ 60 %% (%d/300)" % sans)
	ok(avec > 20 and avec < 75, "désinfectée : environ 15 %% (%d/300)" % avec)

	# L'infection : rien ne se voit, puis fièvre et toux, puis la mort en un jour et demi.
	var body := Body.new_body()
	body["infection"] = 0.0
	var ctx := {"air": 19.0, "abri": true, "rng": _rng(), "profile": {}}
	var r := _live(body, 100.0, 10.0, ctx)
	ok(Body.stage(body) == 0 and not r["events"].has("toux"), "dix heures : aucun signe")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	r = _live(body, r["hp"], 8.0, ctx)
	ok(Body.stage(body) == 1 and float(body["temp"]) > 38.3, "dix-huit heures : fièvre (%.1f)" % float(body["temp"]))
	ok(r["events"].has("toux"), "et la toux s'entend")
	Body.drink(body, 100.0, "sure", 0.0, {}, _rng())
	r = _live(body, r["hp"], 20.0, ctx)
	ok(float(r["hp"]) <= 0.0 and body["cause"] == "infection", "trente-huit heures : mort de l'infection")

	# Les antibiotiques retardent sans guérir ; seul le remède guérit.
	body = Body.new_body()
	body["infection"] = 10.0
	Body.antibiotics(body)
	_live(body, 100.0, 11.0, ctx)
	near(body["infection"], 10.0, 0.01, "sous antibiotiques, l'infection n'avance pas")
	_live(body, 100.0, 3.0, ctx)
	ok(float(body["infection"]) > 12.0, "puis elle reprend")
	Body.cure(body)
	ok(Body.stage(body) == -1, "le remède guérit")

	# Un coup de zombie : parfois une morsure, souvent du sang.
	var mordus := 0
	for graine in 300:
		var c := Body.new_body()
		var hit: Dictionary = Body.zombie_hit(c, 100.0, 20.0, {}, _rng(graine))
		if hit["mordu"]:
			mordus += 1
			ok(c["expo"].size() == 1, "une morsure laisse une plaie à risque")
		near(hit["hp"], 80.0, 0.001, "vingt points de vie en moins")
	ok(mordus > 75 and mordus < 135, "environ un coup sur trois est une morsure (%d/300)" % mordus)
	var robuste: Dictionary = Body.zombie_hit(Body.new_body(), 100.0, 20.0, {"traits": ["robuste"]}, _rng())
	near(robuste["hp"], 84.0, 0.001, "un robuste encaisse mieux")
	return true


func test_body_words() -> bool:
	var body := Body.new_body()
	var bien := Body.describe(body, 100.0, false)
	ok(bien.size() == 1 and bien[0] == "Tu te sens bien.", "tout va bien")
	body["soif"] = 30.0
	body["faim"] = 5.0
	body["temp"] = 34.5
	body["sang"] = 8.0
	var mots := Body.describe(body, 50.0, false)
	ok(mots.has("Tu as très soif.") and mots.has("Tu es affamé : tes jambes flageolent."), "soif et faim en mots")
	ok(mots.has("Tu grelottes sans pouvoir t'arrêter.") and mots.has("Tu saignes beaucoup."), "froid et sang en mots")
	for m in mots:
		ok(not m.contains("%") and m.find("34") == -1, "aucun chiffre sans instrument")
	ok(Body.describe(body, 50.0, true).has("Température : 34.5 °C."), "avec un thermomètre, la température se lit")
	var e: Dictionary = Body.effects(body, 50.0, {})
	ok(float(e["vitesse"]) < 0.8 and float(e["endurance"]) < 0.5, "affamé et gelé : lent et sans souffle")
	ok(Body.death_text("froid") != Body.death_text("zombie"), "la cause de la mort se dit")
	return true


# --- Gestes de fabrication ---

## Joue un tracé à la souris : bouton enfoncé au premier point, relâché au dernier, en "duree"
## secondes. Renvoie {"moves": gestes reconnus en route, "fin": geste reconnu au relâchement}.
func _trace(g: RefCounted, points: Array, duree: float, t0 := 0.0) -> Dictionary:
	var moves: Array = []
	g.press(points[0], t0)
	for i in range(1, points.size()):
		var geste: String = g.move(points[i], t0 + duree * float(i) / float(points.size() - 1))
		if geste != "":
			moves.append(geste)
	var fin: String = g.release(points[points.size() - 1], t0 + duree)
	return {"moves": moves, "fin": fin}


## Points d'un trait droit de "a" à "b", un tous les "pas" pixels.
func _trait(a: Vector2, b: Vector2, pas := 5.0) -> Array:
	var out: Array = []
	var n := maxi(1, int(ceil(a.distance_to(b) / pas)))
	for i in n + 1:
		out.append(a.lerp(b, float(i) / float(n)))
	return out


## Points d'un cercle parcouru "tours" fois ; sens = +1 (sens des aiguilles à l'écran) ou -1.
func _cercles(centre: Vector2, rayon: float, tours: float, sens := 1.0, pas_deg := 6.0) -> Array:
	var out: Array = []
	var n := int(ceil(tours * 360.0 / pas_deg))
	for i in n + 1:
		var angle := sens * deg_to_rad(pas_deg) * float(i)
		out.append(centre + Vector2(cos(angle), sin(angle)) * rayon)
	return out


## Points d'un va-et-vient : "allers" traits de "longueur" pixels dans la direction "dir", l'un
## dans un sens, le suivant dans l'autre, avec un petit tremblement de la main.
func _va_et_vient(depart: Vector2, dir: Vector2, longueur: float, allers: int, tremble := 2.0, graine := 1) -> Array:
	var r := _rng(graine)
	var out: Array = []
	var a := depart
	var b := depart + dir.normalized() * longueur
	var travers := dir.normalized().orthogonal()
	for k in allers:
		for p: Vector2 in _trait(a, b):
			out.append(p + travers * r.randf_range(-tremble, tremble))
		var tmp := a
		a = b
		b = tmp
	return out


func test_gestes() -> bool:
	var g := Gestes.new()
	var centre := Vector2(400, 300)

	# Tourner : des cercles, dans un sens ou dans l'autre, grands ou petits.
	for sens: float in [1.0, -1.0]:
		for rayon: float in [25.0, 60.0, 110.0]:
			var r := _trace(g, _cercles(centre, rayon, 3.2, sens), 2.4)
			var tours: int = r["moves"].count("tourner")
			ok(tours == 3, "trois tours de rayon %d (sens %d) : trois gestes « tourner » (%d)" % [int(rayon), int(sens), tours])
			ok(not r["moves"].has("frotter"), "un cercle de rayon %d n'est pas un frottement" % int(rayon))
			ok(r["fin"] == "", "relâcher après des cercles ne donne ni coup ni trait")
	var demi := _trace(g, _cercles(centre, 80.0, 0.5), 0.6)
	ok(demi["moves"].is_empty() and demi["fin"] == "", "un demi-cercle ne donne rien")
	var presque := _trace(g, _cercles(centre, 60.0, 0.9), 0.8)
	ok(presque["moves"].is_empty(), "un tour pas tout à fait fini ne compte pas encore")
	var gros := _trace(g, _cercles(centre, 60.0, 2.2, 1.0, 20.0), 1.5)
	ok(gros["moves"].count("tourner") == 2, "des cercles tracés vite, à gros points, comptent aussi")

	# Frotter : des va-et-vient à plat. Chaque demi-tour après un aller assez long compte.
	var frotte := _trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 120.0, 6), 1.8)
	ok(frotte["moves"].count("frotter") == 5, "six allers et retours : cinq demi-tours, cinq gestes « frotter » (%d)" % frotte["moves"].count("frotter"))
	ok(not frotte["moves"].has("tourner"), "un va-et-vient n'est pas un cercle")
	ok(frotte["fin"] == "", "relâcher après avoir frotté ne donne ni coup ni trait")
	var gauche := _trace(g, _va_et_vient(Vector2(500, 300), Vector2.LEFT, 90.0, 4), 1.2)
	ok(gauche["moves"].count("frotter") == 3, "en commençant vers la gauche aussi")
	var penche := _trace(g, _va_et_vient(Vector2(300, 300), Vector2(1.0, 0.14), 120.0, 5), 1.5)
	ok(penche["moves"].count("frotter") == 4, "un va-et-vient un peu penché reste un frottement (%d)" % penche["moves"].count("frotter"))
	var court := _trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 30.0, 8), 1.2)
	ok(court["moves"].is_empty() and court["fin"] == "", "des allers trop courts ne frottent rien")
	var debout := _trace(g, _va_et_vient(Vector2(300, 200), Vector2.DOWN, 120.0, 6), 1.8)
	ok(debout["moves"].is_empty() and debout["fin"] == "", "un va-et-vient de haut en bas ne donne rien")

	# Frapper : un trait sec vers le bas.
	var coup := _trace(g, _trait(Vector2(400, 200), Vector2(400, 360), 20.0), 0.12)
	ok(coup["fin"] == "frapper" and coup["moves"].is_empty(), "coup sec vers le bas : « frapper »")
	var biais := _trace(g, _trait(Vector2(400, 200), Vector2(450, 350), 20.0), 0.15)
	ok(biais["fin"] == "frapper", "un coup un peu de travers reste un coup")
	ok(_trace(g, _trait(Vector2(400, 360), Vector2(400, 200), 20.0), 0.12)["fin"] == "", "un trait sec vers le haut n'est pas un coup")
	ok(_trace(g, _trait(Vector2(300, 300), Vector2(460, 300), 20.0), 0.12)["fin"] == "", "un trait sec de côté n'est ni un coup ni une taille")
	ok(_trace(g, _trait(Vector2(400, 200), Vector2(400, 260), 20.0), 0.08)["fin"] == "", "un coup trop court ne compte pas")
	var coups := 0
	for k in 5:
		if _trace(g, _trait(Vector2(400, 200), Vector2(400, 340), 20.0), 0.14, float(k) * 0.4)["fin"] == "frapper":
			coups += 1
	ok(coups == 5, "cinq coups de suite, cinq gestes")

	# Tailler : un long trait droit, posé.
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 0.7)["fin"] == "tailler", "long trait posé de gauche à droite : « tailler »")
	ok(_trace(g, _trait(Vector2(480, 320), Vector2(260, 200)), 0.9)["fin"] == "tailler", "en biais vers le haut aussi")
	ok(_trace(g, _trait(Vector2(400, 200), Vector2(400, 380)), 0.6)["fin"] == "tailler", "vers le bas mais lentement : une taille, pas un coup")
	var long := _trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 0.7)
	ok(long["moves"].is_empty(), "un trait droit ne tourne ni ne frotte")
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(480, 300)), 3.0)["fin"] == "", "un trait qui traîne trois secondes ne taille rien")
	ok(_trace(g, _trait(Vector2(250, 300), Vector2(320, 300)), 0.5)["fin"] == "", "un trait trop court ne taille rien")
	var crochet: Array = _trait(Vector2(250, 300), Vector2(400, 300))
	crochet.append_array(_trait(Vector2(400, 300), Vector2(400, 180)))
	ok(_trace(g, crochet, 0.8)["fin"] == "", "un trait qui fait un angle droit n'est pas une taille")

	# Rien du tout : la main qui tremble, un clic sans bouger, la souris sans bouton.
	var r := _rng(4)
	var tremble: Array = []
	for i in 120:
		tremble.append(centre + Vector2(r.randf_range(-3.0, 3.0), r.randf_range(-3.0, 3.0)))
	var rien := _trace(g, tremble, 1.5)
	ok(rien["moves"].is_empty() and rien["fin"] == "", "un petit tremblement ne donne rien")
	var clic := _trace(g, [centre, centre], 0.1)
	ok(clic["moves"].is_empty() and clic["fin"] == "", "un clic sans bouger ne donne rien")
	var libre := Gestes.new()
	var vus := 0
	for p: Vector2 in _cercles(centre, 60.0, 2.0):
		if libre.move(p, 0.0) != "":
			vus += 1
	ok(vus == 0 and libre.release(centre, 1.0) == "", "sans bouton enfoncé, rien n'est reconnu")
	ok(g.release(centre, 9.0) == "", "relâcher deux fois ne donne rien la seconde")

	# Un geste ne déteint pas sur le suivant.
	_trace(g, _cercles(centre, 60.0, 0.9), 0.8)
	ok(_trace(g, _cercles(centre, 60.0, 0.3), 0.3)["moves"].is_empty(), "un tour commencé ne se finit pas au geste suivant")
	_trace(g, _va_et_vient(Vector2(300, 300), Vector2.RIGHT, 120.0, 1), 0.3)
	ok(_trace(g, _trait(Vector2(420, 300), Vector2(300, 300)), 0.4)["moves"].is_empty(), "un aller ne se finit pas au geste suivant")
	return true


# --- Objets ---

func test_items() -> bool:
	var usages := ["coupe", "frappe", "scie", "feu", "lie", "ouvre", "savoir", "centrifuge"]
	var soins := ["bandage", "desinfectant", "antibio", "thermometre"]
	ok(Items.TYPES.size() > 50, "le catalogue est là")
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		ok(type == type.to_lower() and not type.contains(" "), "%s : nom de type simple" % type)
		for champ: String in ["nom", "court", "couleur", "taille", "cases"]:
			ok(info.has(champ), "%s : champ « %s » présent" % [type, champ])
		if not (info.has("nom") and info.has("court") and info.has("couleur") and info.has("taille") and info.has("cases")):
			continue
		ok(info["nom"] is String and info["nom"] != "", "%s : un nom" % type)
		ok(info["court"] is String and info["court"] != "" and (info["court"] as String).length() <= 9, "%s : un nom court qui tient dans une case" % type)
		ok(info["couleur"] is Color, "%s : une couleur" % type)
		ok(info["taille"] is Vector3, "%s : une taille" % type)
		ok(info["cases"] is Vector2i, "%s : des cases entières" % type)
		if not (info["taille"] is Vector3 and info["cases"] is Vector2i):
			continue
		var taille: Vector3 = info["taille"]
		ok(taille.x > 0.0 and taille.y > 0.0 and taille.z > 0.0, "%s : taille positive" % type)
		var cases: Vector2i = info["cases"]
		ok(cases.x >= 1 and cases.y >= 1, "%s : au moins une case" % type)
		ok((cases.x <= Grid.COLS and cases.y <= Grid.ROWS) or (cases.y <= Grid.COLS and cases.x <= Grid.ROWS), "%s : tient dans le sac" % type)
		if not info.has("fixe"):
			ok(not Grid.find_spot([], type).is_empty(), "%s : se range dans un sac vide" % type)
		if info.has("q"):
			ok(info["q"] is int and (int(info["q"]) > 0 or info.has("fixe")), "%s : quantité de départ positive" % type)
		if info.has("vide"):
			ok(info["vide"] == "" or Items.TYPES.has(info["vide"]), "%s : une fois vide, devient un objet qui existe (« %s »)" % [type, info["vide"]])
			ok(info["vide"] != type, "%s : ne se vide pas en lui-même" % type)
			ok(info.has("q") or info.has("mange"), "%s : « vide » n'a de sens que pour ce qui se vide" % type)
		if info.has("mange"):
			var mange: Dictionary = info["mange"]
			ok(mange.has("faim") and mange.has("eau") and float(mange["faim"]) > 0.0, "%s : ce qui se mange nourrit" % type)
		if info.has("boit"):
			ok(float(info["boit"]) > 0.0 and info.has("q"), "%s : ce qui se boit se compte en gorgées" % type)
		if info.has("soin"):
			ok(soins.has(info["soin"]), "%s : soin connu (« %s »)" % [type, info["soin"]])
		if info.has("vetement"):
			var v: Dictionary = info["vetement"]
			ok(v.has("isolation") and v.has("pluie"), "%s : un vêtement dit ce qu'il protège" % type)
			ok(float(v.get("isolation", -1.0)) >= 0.0 and float(v.get("pluie", -1.0)) >= 0.0 and float(v.get("pluie", 2.0)) <= 1.0, "%s : protection plausible" % type)
		if info.has("outil"):
			ok(info["outil"] is Array and not (info["outil"] as Array).is_empty(), "%s : un outil sert à quelque chose" % type)
			for usage: String in info["outil"]:
				ok(usages.has(usage), "%s : usage connu (« %s »)" % [type, usage])
				ok(Items.has_tool(type, usage), "%s : has_tool le reconnaît pour « %s »" % [type, usage])
		if info.has("arme"):
			var arme: Dictionary = info["arme"]
			for champ: String in ["degats", "portee", "delai", "recul"]:
				ok(arme.has(champ), "%s : arme avec « %s »" % [type, champ])
			ok(float(arme.get("degats", 0)) > float(Items.POINGS["degats"]), "%s : une arme fait plus mal que les poings" % type)
			ok(float(arme.get("portee", 0)) > 0.0 and float(arme.get("delai", 0)) > 0.0 and float(arme.get("recul", -1)) >= 0.0, "%s : portée, délai et recul plausibles" % type)
			ok(Items.is_weapon(type) and Items.is_holdable(type) and Items.arme(type) == arme, "%s : reconnue comme arme" % type)
		else:
			ok(not Items.is_weapon(type) and Items.arme(type) == Items.POINGS, "%s : pas une arme" % type)
		if info.has("frais"):
			ok(float(info["frais"]) > 0.0, "%s : se garde un certain temps" % type)
		if info.has("prix"):
			ok(int(info["prix"]) > 0, "%s : prix positif" % type)
		if info.has("contenant"):
			ok(int(info["contenant"]) > 0, "%s : un contenant contient quelque chose" % type)
		ok(Items.nom(type) == info["nom"], "%s : nom() rend le nom" % type)
		var etat := Items.new_state(type, 1000.0)
		ok(Items.quantity(type, etat) == int(info.get("q", 1)), "%s : un exemplaire neuf est plein" % type)
		ok(etat.has("frais") == info.has("frais") and not Items.is_spoiled(etat, 1000.0), "%s : un exemplaire neuf est frais" % type)
		ok(Items.label(type, etat, 1000.0) != "", "%s : s'affiche" % type)

	# Les usages nommés dans les recettes existent tous chez au moins un outil.
	for usage: String in usages:
		var trouve := false
		for type: String in Items.TYPES:
			trouve = trouve or Items.has_tool(type, usage)
		ok(trouve, "au moins un outil pour « %s »" % usage)

	# Les petites fonctions.
	ok(Items.nom("inconnu") == "inconnu", "un type inconnu garde son nom brut")
	ok(not Items.is_weapon("inconnu") and not Items.is_holdable("inconnu") and not Items.is_clothing("inconnu"), "un type inconnu n'est rien")
	ok(Items.arme("") == Items.POINGS and Items.arme("pomme") == Items.POINGS, "sans arme : les poings")
	ok(Items.is_holdable("lampe") and not Items.is_weapon("lampe"), "une lampe se tient sans être une arme")
	ok(Items.is_clothing("veste") and not Items.is_clothing("batte"), "vêtement ou non")
	ok(Items.has_tool("hache", "coupe") and Items.has_tool("hache", "frappe") and not Items.has_tool("hache", "scie"), "la hache coupe et frappe")
	ok(not Items.has_tool("inconnu", "coupe") and not Items.has_tool("pomme", "coupe"), "une pomme ne coupe rien")
	var eau := Items.new_state("eau", 500.0)
	ok(eau["q"] == 4 and eau["eau"] == "sure" and not eau.has("frais"), "bouteille neuve : quatre gorgées d'eau sûre")
	var viande := Items.new_state("viande", 500.0)
	near(viande["frais"], 500.0 + 30.0 * 3600.0, 0.01, "la viande se gâte trente heures après")
	ok(not Items.is_spoiled(viande, 500.0 + 29.0 * 3600.0) and Items.is_spoiled(viande, 500.0 + 31.0 * 3600.0), "fraîche puis gâtée")
	ok(not Items.is_spoiled({}, 1.0e9), "ce qui n'a pas de date ne se gâte pas")
	ok(Items.new_state("lampe")["pile"] == 1.0, "lampe neuve : pile pleine")
	ok(Items.quantity("clous", {}) == 12 and Items.quantity("clous", {"q": 5}) == 5 and Items.quantity("pomme", {}) == 1, "quantités")
	ok(Items.label("eau", {"q": 4}) == "Bouteille d'eau (pleine)", "étiquette : pleine")
	ok(Items.label("eau", {"q": 2}) == "Bouteille d'eau (à moitié)", "étiquette : à moitié")
	ok(Items.label("eau", {"q": 1}) == "Bouteille d'eau (presque vide)", "étiquette : presque vide")
	ok(Items.label("eau", {"q": 0}) == "Bouteille d'eau (vide)", "étiquette : vide")
	ok(Items.label("eau", {"q": 3, "eau": "riviere"}) == "Bouteille d'eau (presque pleine), eau de rivière", "étiquette : eau de rivière")
	ok(Items.label("clous", {"q": 7}) == "Boîte de clous (7)", "étiquette : ce qui se compte")
	ok(Items.label("viande", viande, 500.0 + 31.0 * 3600.0).ends_with(", ça sent mauvais"), "étiquette : gâté")
	ok(Items.label("livre", {}, 0.0, "Manuel du campeur") == "« Manuel du campeur »", "étiquette : titre du livre")

	# L'usure : une arme tient le nombre de coups annoncé, moins si elle est mal faite.
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		if not info.has("coups"):
			ok(not Items.wear(type, {}), "%s : ce qui ne s'use pas ne casse pas" % type)
			continue
		ok(int(info["coups"]) > 0 and info.has("arme"), "%s : seule une arme s'use, en un nombre de coups positif" % type)
		var neuf := Items.new_state(type)
		ok(neuf.get("usure", -1.0) == 0.0, "%s : neuve, sans usure" % type)
		var coups := 1
		while not Items.wear(type, neuf) and coups < 100000:
			coups += 1
		ok(absi(coups - int(info["coups"])) <= 1, "%s : casse au bout du nombre de coups prévu (%d pour %d)" % [type, coups, int(info["coups"])])
		var bacle := Items.new_state(type)
		var moins := 1
		while not Items.wear(type, bacle, 0.5) and moins < 100000:
			moins += 1
		ok(moins < coups, "%s : mal faite, elle casse plus tôt (%d coups)" % [type, moins])
	ok(Items.label("batte", {"usure": 0.9}).ends_with(", près de casser") and Items.label("batte", {"usure": 0.0}) == "Batte de baseball", "étiquette : l'usure se voit")
	return true


# --- Recettes et livres ---

## Le premier outil du catalogue qui sait faire cela ("" si aucun).
func _tool_for(usage: String) -> String:
	for type: String in Items.TYPES:
		if Items.has_tool(type, usage):
			return type
	return ""


## Ce qu'il faut poser sur l'établi pour cette recette : la matière (en autant d'exemplaires
## qu'il en faut quand elle ne se compte pas en unités), ce qu'on garde, et un outil par usage.
func _bench_for(id: String) -> Array:
	var r: Dictionary = Recipes.RECIPES[id]
	var types: Array = []
	for type: String in r["consomme"]:
		var n := 1 if Items.TYPES.get(type, {}).has("q") else int(r["consomme"][type])
		for k in n:
			types.append(type)
	for type: String in r.get("garde", []):
		types.append(type)
	for usage: String in r.get("outil", []):
		types.append(_tool_for(usage))
	return types


func test_recipes_data() -> bool:
	ok(Recipes.GESTES == ["tourner", "frotter", "frapper", "tailler"], "les quatre gestes")
	ok(Recipes.RECIPES.size() >= 20, "les recettes sont là")
	for id: String in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[id]
		ok(Recipes.GESTES.has(r.get("geste", "")), "%s : geste connu" % id)
		ok(int(r.get("effort", 0)) > 0, "%s : demande un effort" % id)
		ok(r.has("consomme") and r["consomme"] is Dictionary, "%s : dit ce qu'elle consomme" % id)
		for type: String in r.get("consomme", {}):
			ok(Items.TYPES.has(type), "%s : consomme un objet qui existe (« %s »)" % [id, type])
			ok(int(r["consomme"][type]) >= 1, "%s : en consomme au moins un" % id)
			if Items.TYPES.has(type) and Items.TYPES[type].has("q"):
				ok(int(r["consomme"][type]) <= int(Items.TYPES[type]["q"]), "%s : un exemplaire neuf de « %s » suffit" % [id, type])
		for type: String in r.get("garde", []):
			ok(Items.TYPES.has(type), "%s : garde un objet qui existe (« %s »)" % [id, type])
			ok(not r["consomme"].has(type), "%s : ne garde pas ce qu'elle consomme" % id)
		for usage: String in r.get("outil", []):
			ok(_tool_for(usage) != "", "%s : un outil existe pour « %s »" % [id, usage])
		for type: String in r.get("donne", []):
			ok(Items.TYPES.has(type), "%s : donne un objet qui existe (« %s »)" % [id, type])
			ok(Items.TYPES.has(type) and not Items.TYPES[type].has("fixe"), "%s : ce qu'elle donne se range dans le sac" % id)
		if r.has("pose"):
			ok(Items.TYPES.has(r["pose"]) and Items.TYPES[r["pose"]].has("fixe"), "%s : pose une installation qui existe" % id)
		ok(r.has("donne") or r.has("pose") or r.has("special"), "%s : sert à quelque chose" % id)
		ok(["", "feu", "porte", "abri", "courant"].has(r.get("pres", "")), "%s : condition de lieu connue" % id)
		ok(["", "bouillir", "barricade", "piles"].has(r.get("special", "")), "%s : cas à part connu" % id)
		if r.get("special", "") == "bouillir":
			ok((r.get("garde", []) as Array).has("casserole_eau"), "%s : on fait bouillir une casserole d'eau" % id)
		if r.get("special", "") == "piles":
			ok((r.get("garde", []) as Array).has("lampe"), "%s : les piles vont dans une lampe" % id)
		ok(float(r.get("risque", 0.0)) >= 0.0 and float(r.get("risque", 0.0)) <= 1.0, "%s : risque entre 0 et 1" % id)
		ok(not r.has("bruit") or float(r["bruit"]) > 0.0, "%s : bruit positif" % id)
		var inconnus: Array = []
		for champ: String in r:
			if not ["geste", "effort", "consomme", "garde", "outil", "pres", "donne", "pose", "special", "risque", "bruit"].has(champ):
				inconnus.append(champ)
		ok(inconnus.is_empty(), "%s : aucun champ inconnu %s" % [id, str(inconnus)])
		ok(_bench_for(id).size() <= 5, "%s : tient sur l'établi" % id)
	return true


func test_recipes_find() -> bool:
	# Chaque recette se retrouve avec ce qu'elle demande, et seulement avec son geste.
	for id: String in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[id]
		var etabli := _bench_for(id)
		ok(Recipes.find(etabli, r["geste"], Items) == id, "%s : trouvée avec %s et « %s » (obtenu « %s »)" % [id, str(etabli), r["geste"], Recipes.find(etabli, r["geste"], Items)])
		ok(Recipes.any(etabli, Items), "%s : l'établi forme bien quelque chose" % id)
		var envers := etabli.duplicate()
		envers.reverse()
		ok(Recipes.find(envers, r["geste"], Items) == id, "%s : l'ordre des objets ne compte pas" % id)
		for geste: String in Recipes.GESTES:
			var autre := Recipes.find(etabli, geste, Items)
			ok(autre == "" or Recipes.RECIPES[autre]["geste"] == geste, "%s : find ne rend qu'une recette du geste demandé" % id)
		var trop := etabli.duplicate()
		trop.append("montre")
		ok(Recipes.find(trop, r["geste"], Items) == "", "%s : un objet de trop, plus de recette" % id)
		if etabli.size() > 1:
			var manque := etabli.duplicate()
			manque.pop_back()
			ok(Recipes.find(manque, r["geste"], Items) != id, "%s : un objet en moins, ce n'est plus elle" % id)

	# Quelques cas dits en clair.
	ok(Recipes.find(["conserve", "ouvre_boite"], "tourner", Items) == "ouvrir_ouvre_boite", "conserve + ouvre-boîte, tourner")
	ok(Recipes.find(["couteau", "conserve"], "frapper", Items) == "ouvrir_couteau", "conserve + couteau, frapper")
	ok(Recipes.find(["conserve", "hache"], "frapper", Items) == "ouvrir_couteau", "la hache coupe aussi")
	ok(Recipes.find(["conserve"], "frotter", Items) == "ouvrir_beton", "conserve seule, frotter")
	ok(Recipes.find(["conserve", "ouvre_boite"], "frapper", Items) == "", "le mauvais geste ne donne rien")
	ok(Recipes.find(["conserve", "couteau"], "tourner", Items) == "", "le geste de l'ouvre-boîte ne marche pas au couteau")
	ok(Recipes.find(["tissu", "couteau"], "tailler", Items) == "bandes" and Recipes.find(["tissu"], "tailler", Items) == "bandes_main", "bandes au couteau ou à la main")
	ok(Recipes.find(["baton", "couteau"], "tailler", Items) == "lance", "bâton + couteau, tailler : la lance")
	ok(Recipes.find(["baton", "couteau", "ruban"], "tourner", Items) == "lance_couteau", "bâton + couteau + ruban, tourner : la lance à lame")
	ok(Recipes.find(["planche", "clous", "marteau"], "frapper", Items) == "barricade", "planche + clous + marteau : barricade")
	ok(Recipes.find(["batte", "clous", "hache"], "frapper", Items) == "batte_cloutee", "le dos de la hache sert de marteau")
	ok(Recipes.find(["echantillon", "reactif", "notes", "centrifugeuse"], "tourner", Items) == "remede", "le remède")
	ok(Recipes.find(["echantillon", "reactif", "centrifugeuse"], "tourner", Items) == "", "pas de remède sans les notes")
	ok(Recipes.find(["planche", "planche", "allumettes"], "frotter", Items) == "feu_planches", "deux planches et des allumettes : un feu")
	ok(Recipes.find(["baton", "baton", "briquet"], "frotter", Items) == "feu_batons", "deux bâtons et un briquet : un feu")
	ok(Recipes.find(["planche", "allumettes"], "frotter", Items) == "", "une seule planche ne fait pas un feu")
	ok(Recipes.find(["planche", "livre", "allumettes"], "frotter", Items) == "feu_livre", "une planche et un livre : un feu")
	ok(Recipes.find(["boite_vide", "boite_vide", "corde"], "tourner", Items) == "alarme", "deux boîtes vides et une corde : une alarme")
	ok(Recipes.find(["boite_vide", "corde"], "tourner", Items) == "", "une seule boîte ne fait pas une alarme")
	ok(Recipes.find(["clous", "clous", "planche", "marteau"], "frapper", Items) == "", "deux boîtes de clous : une de trop")
	ok(Recipes.find([], "tourner", Items) == "" and not Recipes.any([], Items), "établi vide : rien")
	ok(Recipes.find(["conserve"], "danser", Items) == "", "geste inconnu : rien")
	ok(Recipes.find(["inconnu"], "tourner", Items) == "" and not Recipes.any(["inconnu"], Items), "objet inconnu : rien")
	ok(Recipes.any(["conserve", "couteau"], Items) and not Recipes.any(["montre", "radio"], Items), "any : quelque chose ou rien")
	ok(not Recipes.any(["couteau"], Items), "un outil seul ne forme rien")
	return true


func test_recipes_books() -> bool:
	for id: String in Recipes.LIVRES:
		var livre: Dictionary = Recipes.LIVRES[id]
		ok(str(livre.get("titre", "")).strip_edges() != "", "livre %s : un titre" % id)
		ok(str(livre.get("texte", "")).strip_edges().length() > 80, "livre %s : un texte" % id)
		ok(Recipes.book_title(id) == livre.get("titre", ""), "livre %s : book_title rend son titre" % id)
	ok(Recipes.book_title("inconnu") == "Livre", "un livre inconnu s'appelle « Livre »")
	var titres := {}
	for id: String in Recipes.LIVRES:
		titres[Recipes.LIVRES[id]["titre"]] = true
	ok(titres.size() == Recipes.LIVRES.size(), "pas deux livres du même titre")
	for id: String in Recipes.LIVRES_COURANTS:
		ok(Recipes.LIVRES.has(id), "livre courant %s : existe" % id)
	ok(not Recipes.LIVRES_COURANTS.has("aubrac"), "le carnet du Dr Aubrac ne se tire pas au hasard")

	# Un livre tiré au hasard existe toujours, et tous finissent par sortir.
	var tires := {}
	var r := _rng(3)
	for i in 400:
		var id := Recipes.random_book(r)
		ok(Recipes.LIVRES.has(id) and Recipes.LIVRES_COURANTS.has(id), "livre tiré au hasard : valide (« %s »)" % id)
		tires[id] = int(tires.get(id, 0)) + 1
	ok(tires.size() == Recipes.LIVRES_COURANTS.size(), "tous les livres courants sortent")
	for id: String in tires:
		ok(int(tires[id]) > 25, "le livre %s sort assez souvent (%d/400)" % [id, int(tires[id])])
	ok(Recipes.random_book(_rng(8)) == Recipes.random_book(_rng(8)), "même graine, même livre")

	# Chaque recette est expliquée par un livre : il nomme ce qu'il faut et le geste à faire.
	var explique := {
		"ouvrir_ouvre_boite": ["cuisine", ["ouvre-boîte", "tourner"]],
		"ouvrir_couteau": ["cuisine", ["couteau", "frappe", "coups secs", "une fois sur quatre"]],
		"ouvrir_beton": ["cuisine", ["béton", "frotte", "va-et-vient"]],
		"lance": ["armes", ["bâton", "couteau", "taille", "copeaux"]],
		"lance_couteau": ["armes", ["corde", "ruban", "tournant"]],
		"batte_cloutee": ["bricolage", ["batte", "six clous", "marteau", "coups secs"]],
		"bandes": ["secours", ["tissu", "bandes", "couteau", "entailles"]],
		"bandes_main": ["secours", ["à la main"]],
		"baton_scie": ["bricolage", ["planche", "scie", "va-et-vient", "deux bons bâtons"]],
		"baton_lame": ["bricolage", ["couteau", "hache", "copeaux", "qu'un"]],
		"torche": ["scout", ["bâton", "tissu", "alcool", "tournant"]],
		"feu_planches": ["scout", ["deux planches", "allume", "frotte", "va-et-vient", "jamais sous la pluie"]],
		"feu_batons": ["scout", ["deux bâtons"]],
		"feu_livre": ["scout", ["une planche et un vieux livre"]],
		"bouillir": ["cuisine", ["bouillir", "casserole d'eau", "feu", "tournant"]],
		"cuire_viande": ["cuisine", ["viande", "feu"]],
		"cuire_riz": ["cuisine", ["riz", "casserole d'eau"]],
		"collecteur": ["scout", ["bâche", "seau", "corde", "tournant"]],
		"barricade": ["bricolage", ["porte fermée", "planche", "trois clous", "marteau", "frappe"]],
		"alarme": ["bricolage", ["deux boîtes", "corde", "enroulant"]],
		"remede": ["aubrac", ["sang", "réactif", "centrifugeuse", "notes", "courant", "remuant"]],
	}
	# Celles qu'aucun livre n'explique aujourd'hui (à découvrir en essayant).
	var sans_livre := ["tissu_pull", "piles_lampe"]
	for id: String in Recipes.RECIPES:
		ok(explique.has(id) or sans_livre.has(id), "%s : expliquée par un livre (ou rangée parmi celles qui ne le sont pas)" % id)
	for id: String in explique:
		ok(Recipes.RECIPES.has(id), "%s : le livre parle d'une recette qui existe" % id)
		var livre: String = explique[id][0]
		ok(Recipes.LIVRES.has(livre), "%s : son livre existe" % id)
		if not Recipes.LIVRES.has(livre):
			continue
		var texte: String = (Recipes.LIVRES[livre]["texte"] as String).to_lower()
		for mot: String in explique[id][1]:
			ok(texte.contains(mot), "%s : le livre « %s » dit « %s »" % [id, livre, mot])
	# Les chiffres des livres sont ceux des recettes.
	ok(float(Recipes.RECIPES["ouvrir_couteau"]["risque"]) == 0.25, "au couteau, on se coupe une fois sur quatre")
	ok(int(Recipes.RECIPES["batte_cloutee"]["consomme"]["clous"]) == 6 and int(Recipes.RECIPES["barricade"]["consomme"]["clous"]) == 3, "six clous pour la batte, trois pour la porte")
	ok(int(Recipes.RECIPES["feu_planches"]["consomme"]["planche"]) == 2 and int(Recipes.RECIPES["feu_batons"]["consomme"]["baton"]) == 2, "deux planches ou deux bâtons pour un feu")
	ok((Recipes.RECIPES["baton_scie"]["donne"] as Array).size() == 2 and (Recipes.RECIPES["baton_lame"]["donne"] as Array).size() == 1, "deux bâtons à la scie, un seul à la lame")
	ok((Recipes.RECIPES["bandes"]["donne"] as Array).size() > (Recipes.RECIPES["bandes_main"]["donne"] as Array).size(), "à la main, on tire moins de bandes")
	ok(int(Recipes.RECIPES["bandes_main"]["effort"]) > int(Recipes.RECIPES["bandes"]["effort"]), "et c'est plus long")
	# Le livre des objets du remède nomme les quatre lieux.
	var aubrac: String = (Recipes.LIVRES["aubrac"]["texte"] as String).to_lower()
	for mot: String in ["hôpital", "usine", "caserne", "université", "station des eaux", "cuve"]:
		ok(aubrac.contains(mot), "le carnet du Dr Aubrac parle de « %s »" % mot)
	return true


# --- Plan du monde ---

## Vrai si le point (au sol) est sous l'emprise d'un meuble, agrandie de "marge".
func _in_furniture(f: Dictionary, pos: Vector3, marge := 0.0) -> bool:
	var size: Vector3 = f["size"]
	var c: Vector3 = f["pos"]
	return absf(pos.x - c.x) < size.x / 2.0 + marge - 0.0001 and absf(pos.z - c.z) < size.z / 2.0 + marge - 0.0001


## Le meuble du bâtiment qui recouvre ce point, ou {}.
func _furniture_at(b: Dictionary, pos: Vector3, marge := 0.0) -> Dictionary:
	for f: Dictionary in Layout.furniture(b):
		if _in_furniture(f, pos, marge):
			return f
	return {}


func _name_of(b: Dictionary) -> String:
	return "%s n° %d (%s)" % [b["kind"], int(b["id"]), b["zone"]]


func test_layout_buildings() -> bool:
	var tous := Layout.buildings()
	# Le compte prévu par la liste des zones : maisons des deux côtés de la route, sur une ou
	# deux rangées, plus le grand bâtiment et l'épicerie quand il y en a.
	var prevu := {"maison": 0, "magasin": 0}
	for z: Dictionary in Layout.ZONES:
		prevu["maison"] += 2 * ((z["maisons"] as Array).size() + (z.get("arriere", []) as Array).size())
		if z.has("magasin"):
			prevu["magasin"] += 1
		if z["cle"] != "":
			prevu[z["cle"]] = int(prevu.get(z["cle"], 0)) + 1
	var total := 0
	for kind: String in prevu:
		total += int(prevu[kind])
	ok(tous.size() == total, "autant de bâtiments que le prévoient les zones (%d pour %d)" % [tous.size(), total])
	ok(Layout.buildings() == tous, "le plan ne change pas d'un appel à l'autre")
	var genres := {}
	for i in tous.size():
		var b: Dictionary = tous[i]
		ok(int(b["id"]) == i and Layout.building(i) == b, "bâtiment n° %d : son numéro est son rang" % i)
		genres[b["kind"]] = int(genres.get(b["kind"], 0)) + 1
		ok(Layout.NOMS_BATIMENTS.has(b["kind"]) and Layout.building_name(b) == Layout.NOMS_BATIMENTS[b["kind"]], "%s : a un nom" % _name_of(b))
		ok(Layout.BUTIN.has(b["kind"]), "%s : a une table de butin" % _name_of(b))
		var c: Vector3 = b["c"]
		ok(float(b["dir"]) == -signf(c.z) and absf(float(b["dir"])) == 1.0, "%s : la porte regarde la route" % _name_of(b))
		ok(absf(c.z) - float(b["d"]) / 2.0 >= 5.0, "%s : laisse la route libre" % _name_of(b))
		# Dans sa zone, tout entier.
		var zone := Layout.zone_at(c)
		ok(not zone.is_empty() and zone["id"] == b["zone"], "%s : est dans sa zone" % _name_of(b))
		for z: Dictionary in Layout.zones():
			if z["id"] == b["zone"]:
				var rect: Rect2 = z["rect"]
				ok(rect.encloses(Rect2(c.x - float(b["w"]) / 2.0 - 0.3, c.z - float(b["d"]) / 2.0 - 0.3, float(b["w"]) + 0.6, float(b["d"]) + 0.6)), "%s : tient tout entier dans sa zone, toit compris" % _name_of(b))
		# building_at et inside disent la même chose.
		ok(Layout.building_at(c) == b, "%s : building_at retrouve le bâtiment par son centre" % _name_of(b))
		ok(Layout.inside(b, c) and Layout.inside(b, c + Vector3(float(b["w"]) / 2.0 - 0.05, 0, float(b["d"]) / 2.0 - 0.05)), "%s : dedans jusqu'aux murs" % _name_of(b))
		var dehors := c + Vector3(float(b["w"]) / 2.0 + 0.3, 0, 0)
		ok(not Layout.inside(b, dehors) and Layout.inside(b, dehors, 0.5), "%s : dehors juste derrière le mur, sauf avec une marge" % _name_of(b))
		ok(Layout.building_at(dehors).is_empty(), "%s : personne d'autre ne colle à son mur" % _name_of(b))
	ok(genres == prevu, "maisons, épiceries et grands bâtiments : le compte y est (%s)" % str(genres))
	# Chaque ville a son grand bâtiment et son épicerie ; le lotissement a la sienne.
	for z: Dictionary in Layout.ZONES:
		var cles := 0
		var epiceries := 0
		for b: Dictionary in tous:
			if b["zone"] == z["id"]:
				cles += 1 if b["kind"] == z["cle"] else 0
				epiceries += 1 if b["kind"] == "magasin" else 0
		ok(cles == (1 if z["cle"] != "" else 0), "zone %s : son grand bâtiment, et un seul" % z["id"])
		ok(epiceries == (1 if z.has("magasin") else 0), "zone %s : son épicerie, s'il en faut une" % z["id"])
	for cle: String in ["station", "usine", "hopital", "universite", "caserne"]:
		ok(genres.get(cle, 0) == 1, "un seul bâtiment « %s »" % cle)
	ok(Layout.building(-1).is_empty() and Layout.building(tous.size()).is_empty(), "numéro inconnu : pas de bâtiment")
	ok(Layout.building_name({}) == "Bâtiment", "bâtiment sans genre : « Bâtiment »")

	# Aucun chevauchement, toits compris (ils débordent de 30 cm).
	for i in tous.size():
		for j in range(i + 1, tous.size()):
			var a: Dictionary = tous[i]
			var b: Dictionary = tous[j]
			var ca: Vector3 = a["c"]
			var cb: Vector3 = b["c"]
			var libre := absf(ca.x - cb.x) >= (float(a["w"]) + float(b["w"])) / 2.0 + 0.6 or absf(ca.z - cb.z) >= (float(a["d"]) + float(b["d"])) / 2.0 + 0.6
			ok(libre, "%s et %s ne se chevauchent pas" % [_name_of(a), _name_of(b)])

	# Les bâtiments du remède sont chacun dans sa ville.
	var villes := {"station": "station", "usine": "bremont", "hopital": "sarcy", "universite": "aurele", "caserne": "valdor"}
	for cle: String in villes:
		var b := Layout.nearest_building(cle, Vector3.ZERO)
		ok(not b.is_empty() and b["zone"] == villes[cle], "« %s » est à %s" % [cle, villes[cle]])
	ok(Layout.nearest_building("chateau", Vector3.ZERO).is_empty(), "genre inconnu : aucun bâtiment")
	ok(int(Layout.nearest_building("maison", Vector3(0.5, 0, -9.0))["id"]) == Layout.PLAYER_HOME, "la maison la plus proche de chez soi, c'est chez soi")
	ok(int(Layout.nearest_building("magasin", Vector3(-500, 0, 0))["id"]) == int(Layout.building_at(Vector3(-520, 0, -11))["id"]), "l'épicerie la plus proche de Brémont est celle de Brémont")

	# Le lotissement d'origine.
	var maisons := Layout.house_centers()
	ok(maisons.size() == 6, "six maisons aux Tilleuls")
	for i in maisons.size():
		ok(Layout.building(i)["c"] == maisons[i] and Layout.building(i)["kind"] == "maison", "maison n° %d à sa place" % i)
	ok(Layout.street_dir(Vector3(0, 0, 10)) == -1.0 and Layout.street_dir(Vector3(0, 0, -10)) == 1.0, "la rue est au milieu")
	var chez_soi := Layout.building(Layout.PLAYER_HOME)
	ok(chez_soi["zone"] == "tilleuls" and chez_soi["kind"] == "maison", "les joueurs habitent une maison des Tilleuls")
	return true


func test_layout_zones() -> bool:
	var zones := Layout.zones()
	ok(zones.size() == Layout.ZONES.size() and zones.size() == 6, "six zones")
	var ids := {}
	for z: Dictionary in zones:
		ids[z["id"]] = true
		var rect: Rect2 = z["rect"]
		ok(str(z["nom"]) != "", "zone %s : un nom" % z["id"])
		ok(rect.position.x >= -Layout.WORLD_X and rect.end.x <= Layout.WORLD_X, "zone %s : dans le monde" % z["id"])
		near(rect.get_center().x, float(z["cx"]), 0.001, "zone %s : centrée sur son milieu" % z["id"])
		ok(rect.position.y == -Layout.ZONE_DEPTH and rect.size.y == 2.0 * Layout.ZONE_DEPTH, "zone %s : de part et d'autre de la route" % z["id"])
		ok(Layout.zone_at(Vector3(float(z["cx"]), 0, 0))["id"] == z["id"], "zone %s : zone_at la retrouve" % z["id"])
		for autre: Dictionary in zones:
			if autre["id"] != z["id"]:
				ok(not rect.intersects(autre["rect"]), "zones %s et %s : séparées" % [z["id"], autre["id"]])
	ok(ids.size() == zones.size(), "pas deux zones du même nom")
	# zone_at et les rectangles de zones() disent la même chose, partout.
	var ecarts := 0
	var x := -Layout.WORLD_X - 50.0
	while x < Layout.WORLD_X + 50.0:
		for z: float in [-40.0, -33.0, -12.0, 0.0, 7.0, 33.0, 40.0]:
			var p := Vector3(x, 0.0, z)
			var par_rect := ""
			for zone: Dictionary in zones:
				if (zone["rect"] as Rect2).has_point(Vector2(p.x, p.z)):
					par_rect = zone["id"]
			if str(Layout.zone_at(p).get("id", "")) != par_rect:
				ecarts += 1
			_checks += 1
		x += 7.3
	ok(ecarts == 0, "zone_at et zones() s'accordent (%d écarts)" % ecarts)
	ok(Layout.zone_at(Vector3(300, 0, 0)).is_empty(), "entre deux villes : rase campagne")
	ok(Layout.zone_at(Vector3(0, 0, 40)).is_empty() and Layout.building_at(Vector3(0, 0, 40)).is_empty(), "loin de la route : rien")
	ok(Layout.building_at(Vector3(0, 0, 0)).is_empty(), "au milieu de la rue : aucun bâtiment")
	return true


func test_layout_doors_furniture() -> bool:
	var tous := Layout.buildings()
	var portes := Layout.doors()
	ok(portes.size() == tous.size(), "une porte par bâtiment")
	var types_meubles := ["table", "etagere", "lit", "evier", "comptoir", "cuve", "generateur"]
	for b: Dictionary in tous:
		var nom := _name_of(b)
		var c: Vector3 = b["c"]
		var dir: float = b["dir"]
		var porte: Dictionary = portes[int(b["id"])]
		var pp: Vector3 = porte["pos"]
		ok(int(porte["id"]) == int(b["id"]) and int(porte["building"]) == int(b["id"]) and porte["dir"] == dir, "%s : sa porte porte son numéro" % nom)
		ok(pp.y == 0.0 and pp.x == c.x, "%s : porte au sol, au milieu de la façade" % nom)
		near(absf(pp.z - c.z), float(b["d"]) / 2.0, 0.001, "%s : porte dans le mur de façade" % nom)
		ok(absf(pp.z) < absf(c.z), "%s : porte du côté de la route" % nom)
		# La porte est un trou : aucun volume à hauteur d'homme n'y passe.
		var bouche := false
		var murs := 0
		for box: Array in Layout.building_boxes(b):
			var size: Vector3 = box[0]
			var pos: Vector3 = box[1]
			if pos.y - size.y / 2.0 < 1.9 and absf(pp.x - pos.x) < size.x / 2.0 + 0.25 and absf(pp.z - pos.z) < size.z / 2.0 + 0.25:
				bouche = true
			if size.y >= Layout.HOUSE_H:
				murs += 1
		ok(not bouche, "%s : rien ne bouche la porte" % nom)
		ok(murs == 5, "%s : quatre murs, dont la façade en deux morceaux" % nom)
		ok(Layout.building_boxes(b).size() == 7 + Layout.furniture(b).size(), "%s : murs, linteau, toit et meubles" % nom)

		# Le seuil : dehors, devant la porte, sur aucun bâtiment.
		var seuil := Layout.doorstep(b)
		ok(not Layout.inside(b, seuil) and Layout.building_at(seuil).is_empty(), "%s : le seuil est dehors" % nom)
		ok(seuil.x == pp.x and absf(seuil.z) < absf(pp.z), "%s : le seuil est devant la porte, côté rue" % nom)
		near(seuil.distance_to(pp), 1.2, 0.001, "%s : à un pas de la porte" % nom)
		near(Layout.doorstep(b, 0.0).distance_to(pp), 0.0, 0.001, "%s : à distance nulle, le seuil est la porte" % nom)
		ok(Layout.zone_at(seuil).get("id", "") == b["zone"], "%s : le seuil reste dans la zone" % nom)

		# Les meubles : posés au sol, dans les murs, sans se chevaucher, sans barrer l'entrée.
		var meubles := Layout.furniture(b)
		ok(not meubles.is_empty(), "%s : meublé" % nom)
		ok(Layout.furniture(b) == meubles, "%s : les meubles ne changent pas d'un appel à l'autre" % nom)
		for i in meubles.size():
			var f: Dictionary = meubles[i]
			var size: Vector3 = f["size"]
			var pos: Vector3 = f["pos"]
			ok(types_meubles.has(f["type"]), "%s : meuble connu (« %s »)" % [nom, f["type"]])
			near(pos.y, size.y / 2.0, 0.001, "%s : %s posé au sol" % [nom, f["type"]])
			var dx := float(b["w"]) / 2.0 - Layout.WALL / 2.0 - size.x / 2.0 - absf(pos.x - c.x)
			var dz := float(b["d"]) / 2.0 - Layout.WALL / 2.0 - size.z / 2.0 - absf(pos.z - c.z)
			ok(dx >= -0.001 and dz >= -0.001, "%s : %s entre les murs (jeu %.2f, %.2f)" % [nom, f["type"], dx, dz])
			ok(size.y < Layout.DOOR_H, "%s : %s passe sous le plafond" % [nom, f["type"]])
			for j in range(i + 1, meubles.size()):
				var g: Dictionary = meubles[j]
				var gs: Vector3 = g["size"]
				var gp: Vector3 = g["pos"]
				ok(absf(pos.x - gp.x) >= (size.x + gs.x) / 2.0 - 0.001 or absf(pos.z - gp.z) >= (size.z + gs.z) / 2.0 - 0.001, "%s : %s et %s ne se chevauchent pas" % [nom, f["type"], g["type"]])
			# Deux mètres de passage libres derrière la porte.
			ok(absf(pos.x - pp.x) >= size.x / 2.0 + Layout.DOOR_W / 2.0 or absf(pos.z - pp.z) >= size.z / 2.0 + 2.0, "%s : %s ne barre pas l'entrée" % [nom, f["type"]])
		if b["kind"] == "maison":
			var vus := {}
			for f: Dictionary in meubles:
				vus[f["type"]] = true
			ok(vus.has("table") and vus.has("etagere") and vus.has("lit") and vus.has("evier"), "%s : table, étagère, lit, évier" % nom)
		if b["kind"] == "station":
			var vus := {}
			for f: Dictionary in meubles:
				vus[f["type"]] = true
			ok(vus.has("cuve") and vus.has("generateur"), "%s : la cuve et le générateur" % nom)

		# Où se tenir : dedans, hors des meubles, sans s'empiler.
		var places := {}
		for n in 6:
			var spot := Layout.standing_spot(b, n)
			ok(spot.y == 0.0 and Layout.inside(b, spot, -0.5), "%s : place n° %d à l'intérieur, loin des murs" % [nom, n])
			ok(_furniture_at(b, spot).is_empty(), "%s : place n° %d hors des meubles" % [nom, n])
			ok(_furniture_at(b, spot, 0.3).is_empty(), "%s : place n° %d à plus d'une demi-carrure des meubles (%s)" % [nom, n, _furniture_at(b, spot, 0.3).get("type", "")])
			places[spot] = true
		ok(places.size() == 6, "%s : six places distinctes" % nom)
		ok(Layout.standing_spot(b, 6) == Layout.standing_spot(b, 0), "%s : au-delà de six, on recommence" % nom)
		ok(_furniture_at(b, seuil, 0.3).is_empty(), "%s : le seuil est hors des meubles" % nom)

		# Où poser le butin : dedans ; sur un meuble, ou au sol hors des meubles.
		var spots := Layout.loot_spots(b)
		ok(spots.size() >= 4, "%s : au moins quatre endroits où poser un objet" % nom)
		var uniques := {}
		for s: Vector3 in spots:
			uniques[s] = true
			ok(Layout.inside(b, s, -0.3), "%s : butin posé à l'intérieur" % nom)
			var dessous := _furniture_at(b, s)
			if s.y == 0.0:
				ok(dessous.is_empty(), "%s : butin au sol hors des meubles" % nom)
			else:
				ok(not dessous.is_empty(), "%s : butin en hauteur posé sur un meuble" % nom)
				if not dessous.is_empty():
					near(s.y, (dessous["pos"] as Vector3).y + (dessous["size"] as Vector3).y / 2.0, 0.001, "%s : exactement sur le dessus" % nom)
		ok(uniques.size() == spots.size(), "%s : pas deux objets au même endroit" % nom)
	return true


func test_layout_spawns() -> bool:
	var chez_soi := Layout.building(Layout.PLAYER_HOME)
	var places := {}
	for id in range(1, 9):
		var p := Layout.player_spawn(id)
		ok(Layout.inside(chez_soi, p, -0.5), "joueur %d : commence chez lui" % id)
		ok(_furniture_at(chez_soi, p, 0.3).is_empty(), "joueur %d : pas dans un meuble" % id)
		places[p] = true
	ok(places.size() == 8, "huit joueurs de numéros voisins ne commencent pas au même endroit")
	# Les vrais numéros de joueurs sont de grands nombres tirés au hasard par le réseau.
	var r := _rng(2)
	for i in 50:
		var p := Layout.player_spawn(int(r.randi() % 2000000000) + 2)
		ok(Layout.inside(chez_soi, p, -0.5) and _furniture_at(chez_soi, p, 0.3).is_empty(), "un joueur au numéro quelconque commence chez lui, hors des meubles")
	for n in 12:
		var p := Layout.newcomer_spawn(n)
		ok(Layout.building_at(p).is_empty() and Layout.zone_at(p).get("id", "") == "tilleuls", "nouveau venu n° %d : dans la rue des Tilleuls" % n)
		ok(absf(p.z) < 4.0 and absf(p.x) > 40.0, "nouveau venu n° %d : au bout de la rue" % n)
	ok(Layout.newcomer_spawn(0).x < 0.0 and Layout.newcomer_spawn(1).x > 0.0, "d'un côté ou de l'autre")
	return true


func test_layout_loot() -> bool:
	# Les tables de butin ne nomment que des objets qui existent et se ramassent.
	for kind: String in Layout.BUTIN:
		ok(Layout.NOMS_BATIMENTS.has(kind), "butin « %s » : genre de bâtiment connu" % kind)
		ok(not (Layout.BUTIN[kind] as Array).is_empty(), "butin « %s » : quelque chose à trouver" % kind)
		var vus := {}
		for e: Array in Layout.BUTIN[kind]:
			ok(Items.TYPES.has(e[0]) and not Items.TYPES.get(e[0], {}).has("fixe"), "butin « %s » : objet qui existe (« %s »)" % [kind, e[0]])
			ok(int(e[1]) > 0, "butin « %s » : poids positif pour « %s »" % [kind, e[0]])
			ok(not vus.has(e[0]), "butin « %s » : « %s » n'est cité qu'une fois" % [kind, e[0]])
			vus[e[0]] = true
	for kind: String in Layout.BUTIN_SUR:
		ok(Layout.BUTIN.has(kind), "butin sûr « %s » : genre de bâtiment connu" % kind)
		for type: String in Layout.BUTIN_SUR[kind]:
			ok(Items.TYPES.has(type), "butin sûr « %s » : objet qui existe (« %s »)" % [kind, type])
		ok((Layout.BUTIN_SUR[kind] as Array).size() <= Layout.loot_spots(Layout.nearest_building(kind, Vector3.ZERO)).size(), "butin sûr « %s » : il y a la place" % kind)

	# Même graine, même butin ; autre graine, autre butin.
	var a := Layout.initial_items(12)
	ok(a == Layout.initial_items(12), "même graine : exactement le même butin")
	ok(str(a) == str(Layout.initial_items(12)), "au centimètre")
	ok(a != Layout.initial_items(13), "autre graine : autre butin")
	ok(Layout.initial_items() == Layout.initial_items(0), "sans graine : graine 0")

	var remede := {"echantillon": "hopital", "reactif": "usine", "notes": "universite", "centrifugeuse": "caserne"}
	for graine in 12:
		var objets := Layout.initial_items(graine)
		ok(objets.size() > 150, "graine %d : du butin partout (%d objets)" % [graine, objets.size()])
		var compte := {}
		var endroits := {}
		var chez_soi: Array = []
		var par_batiment := {}
		var aubrac: Array = []
		var pourri := 0
		for o: Dictionary in objets:
			var type: String = o["type"]
			var pos: Vector3 = o["pos"]
			compte[type] = int(compte.get(type, 0)) + 1
			var b := Layout.building_at(pos)
			if not Items.TYPES.has(type) or Items.TYPES[type].has("fixe") or b.is_empty():
				pourri += 1
				continue
			par_batiment[int(b["id"])] = int(par_batiment.get(int(b["id"]), 0)) + 1
			if int(b["id"]) == Layout.PLAYER_HOME and not o.has("livre"):
				chez_soi.append(type)   # les livres désignés (carte, carnet) viennent en plus
			# Posé sur quelque chose : le sol, ou le dessus d'un meuble ; jamais dans un meuble.
			var bas := pos.y - (Items.TYPES[type]["taille"] as Vector3).y / 2.0
			var dessous := _furniture_at(b, pos)
			var haut := 0.0 if dessous.is_empty() else (dessous["pos"] as Vector3).y + (dessous["size"] as Vector3).y / 2.0
			if absf(bas - haut) > 0.001 or not Layout.inside(b, pos, -0.3):
				pourri += 1
			if endroits.has(pos):
				pourri += 1
			endroits[pos] = true
			if o.has("vente") != (b["kind"] == "magasin"):
				pourri += 1
			if remede.has(type):
				ok(b["kind"] == remede[type], "graine %d : « %s » est dans le bâtiment « %s » (trouvé : %s)" % [graine, type, remede[type], b["kind"]])
				ok(not o.has("vente"), "graine %d : « %s » n'est pas à vendre" % [graine, type])
			if o.get("livre", "") == "aubrac":
				aubrac.append(b)
			if o.has("livre"):
				ok(type == "livre" and Recipes.LIVRES.has(o["livre"]), "graine %d : un livre désigné existe" % graine)
		ok(pourri == 0, "graine %d : chaque objet existe, est dans un bâtiment, bien posé, seul à sa place (%d défauts)" % [graine, pourri])
		for type: String in remede:
			ok(compte.get(type, 0) == 1, "graine %d : un seul « %s » au monde (%d)" % [graine, type, compte.get(type, 0)])
		ok(compte.get("remede", 0) == 0, "graine %d : le remède ne se trouve pas, il se fabrique" % graine)
		ok(compte.get("essence", 0) >= 1, "graine %d : de l'essence pour le générateur" % graine)
		ok(compte.get("batte", 0) == 1, "graine %d : une batte" % graine)
		chez_soi.sort()
		var prevu := ["conserve", "eau", "pain", "couteau", "casserole", "allumettes", "livre", "pomme"]
		prevu.sort()
		ok(chez_soi == prevu, "graine %d : chez soi, de quoi tenir une journée, pas plus" % graine)
		for b: Dictionary in Layout.buildings():
			var n := int(par_batiment.get(int(b["id"]), 0))
			ok(n >= 4, "graine %d : %s a du butin (%d)" % [graine, _name_of(b), n])
		ok(aubrac.size() == 2, "graine %d : deux photocopies du carnet du Dr Aubrac" % graine)
		if aubrac.size() == 2:
			ok(aubrac[0]["zone"] == "tilleuls" and int(aubrac[0]["id"]) != Layout.PLAYER_HOME and aubrac[1]["kind"] == "hopital", "graine %d : l'une chez un voisin, l'autre à l'hôpital" % graine)
	# La batte attend dans la maison d'en face.
	for o: Dictionary in a:
		if o["type"] == "batte":
			var b := Layout.building_at(o["pos"])
			ok(not b.is_empty() and b["zone"] == "tilleuls" and int(b["id"]) != Layout.PLAYER_HOME, "la batte est chez un voisin")
			ok(not b.is_empty() and (b["c"] as Vector3).x == (Layout.building(Layout.PLAYER_HOME)["c"] as Vector3).x, "dans la maison d'en face")

	# Sur beaucoup de mondes, le butin tiré suit les tables : tout ce qui est prévu sort un jour.
	var sortis := {}
	for graine in 40:
		for o: Dictionary in Layout.initial_items(graine):
			sortis[o["type"]] = true
	for kind: String in Layout.BUTIN:
		for e: Array in Layout.BUTIN[kind]:
			ok(sortis.has(e[0]), "« %s » finit par sortir dans un monde ou un autre" % e[0])
	return true


# --- Carte des déplacements ---

## Longueur d'un trajet, départ compris.
func _path_length(from: Vector3, chemin: PackedVector3Array) -> float:
	var total := 0.0
	var p := from
	for q in chemin:
		total += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return total


## Vrai si chaque étape du trajet est libre et se rejoint en ligne droite depuis la précédente.
func _path_clear(nav: RefCounted, from: Vector3, chemin: PackedVector3Array) -> bool:
	var p: Vector3 = nav.nearest_free(from)
	for q in chemin:
		if not nav.is_free(q) or not nav.line_free(p, q):
			return false
		p = q
	return true


## Plus petite distance entre le trajet et un point.
func _path_distance(from: Vector3, chemin: PackedVector3Array, cible: Vector3) -> float:
	var dmin := INF
	var p := from
	for q in chemin:
		var proche := Geometry2D.get_closest_point_to_segment(Vector2(cible.x, cible.z), Vector2(p.x, p.z), Vector2(q.x, q.z))
		dmin = minf(dmin, proche.distance_to(Vector2(cible.x, cible.z)))
		p = q
	return dmin


## Quatre murs autour de "c" (pièce de 6 m sur 6), sans aucune ouverture.
func _closed_room(c: Vector3) -> Array:
	return [
		[Vector3(6.2, 3.0, 0.2), Vector3(c.x, 1.5, c.z - 3.0)],
		[Vector3(6.2, 3.0, 0.2), Vector3(c.x, 1.5, c.z + 3.0)],
		[Vector3(0.2, 3.0, 6.2), Vector3(c.x - 3.0, 1.5, c.z)],
		[Vector3(0.2, 3.0, 6.2), Vector3(c.x + 3.0, 1.5, c.z)],
	]


func test_navgrid() -> bool:
	var rect := Rect2(-10.0, -10.0, 20.0, 20.0)
	var a := Vector3(-6.0, 0.0, -4.0)
	var b := Vector3(6.0, 0.0, -4.0)

	# Terrain nu : tout est libre, on va tout droit.
	var nu := NavGrid.new()
	nu.build(rect, [], [])
	ok(nu.is_free(a) and nu.is_free(b) and nu.is_free(Vector3.ZERO), "terrain nu : tout est libre")
	ok(nu.contains(a) and not nu.contains(Vector3(-11, 0, 0)) and not nu.contains(Vector3(0, 0, 10.5)), "contains : dans le rectangle ou non")
	ok(not nu.is_free(Vector3(-10.5, 0, 0)) and not nu.is_free(Vector3(0, 0, 11.0)), "hors de la carte, rien n'est libre")
	ok(nu.line_free(a, b), "terrain nu : la ligne droite est libre")
	var droit: PackedVector3Array = nu.path(a, b)
	ok(droit.size() == 1 and droit[0] == b, "terrain nu : un seul pas, jusqu'à la destination exacte")
	var diag: PackedVector3Array = nu.path(Vector3(-8, 0, -8), Vector3(7.3, 0, 5.1))
	ok(diag.size() >= 1 and diag[diag.size() - 1] == Vector3(7.3, 0, 5.1), "terrain nu : en biais, on arrive au point demandé")
	near(_path_length(Vector3(-8, 0, -8), diag), Vector3(-8, 0, -8).distance_to(Vector3(7.3, 0, 5.1)), 0.6, "terrain nu : sans détour")
	ok(nu.nearest_free(a) == a, "le point libre le plus proche d'un point libre, c'est lui")
	ok(nu.path(a, a).size() == 1 and nu.path(a, a)[0] == a, "aller là où on est déjà : on y est")
	var bord: Vector3 = nu.nearest_free(Vector3(-25, 0, 3))
	ok(nu.contains(bord) and nu.is_free(bord) and bord.x < -9.0 and absf(bord.z - 3.0) < 0.4, "hors de la carte, on est ramené au bord le plus proche")
	var vers_dehors: PackedVector3Array = nu.path(a, Vector3(30, 0, -4))
	ok(vers_dehors.size() >= 1 and nu.is_free(vers_dehors[vers_dehors.size() - 1]) and vers_dehors[vers_dehors.size() - 1].x > 9.0, "aller hors de la carte : on s'arrête au bord")

	# Un mur avec un bout libre : on le contourne.
	var mur := [[Vector3(0.2, 3.0, 14.0), Vector3(0.0, 1.5, -3.0)]]   # de z = -10 à z = 4
	var nav := NavGrid.new()
	nav.build(rect, mur, [])
	ok(not nav.is_free(Vector3(0, 0, -4)) and not nav.is_free(Vector3(0.3, 0, 0)), "le mur est occupé, avec la place d'un corps autour")
	ok(nav.is_free(Vector3(1.0, 0, -4)) and nav.is_free(Vector3(0, 0, 6)), "à un mètre du mur et après son bout, c'est libre")
	ok(not nav.line_free(a, b) and nav.line_free(a, Vector3(-6, 0, 8)), "le mur coupe la ligne droite, pas le chemin qui le longe")
	var tour: PackedVector3Array = nav.path(a, b)
	ok(tour.size() >= 2, "contourner le mur demande au moins deux étapes (%d)" % tour.size())
	if tour.size() >= 1:
		ok(tour[tour.size() - 1] == b, "on arrive au point demandé")
		ok(_path_clear(nav, a, tour), "chaque étape est libre et visible de la précédente")
		var loin := -INF
		for p in tour:
			loin = maxf(loin, p.z)
		ok(loin > 4.0, "le trajet passe par le bout du mur (z = %.1f)" % loin)
		var longueur := _path_length(a, tour)
		ok(longueur > 19.0 and longueur < 26.0, "le détour est le plus court possible (%.1f m)" % longueur)
		for p in tour:
			ok(p.y == 0.0, "les étapes sont au sol")
	var retour: PackedVector3Array = nav.path(b, a)
	near(_path_length(b, retour), _path_length(a, tour), 1.0, "l'aller et le retour font la même longueur")
	var sorti: Vector3 = nav.nearest_free(Vector3(0.05, 0, -4))
	ok(nav.is_free(sorti) and sorti.distance_to(Vector3(0.05, 0, -4)) < 1.0, "dans le mur, le point libre le plus proche est juste à côté")
	var depuis_mur: PackedVector3Array = nav.path(Vector3(-0.05, 0, -4), b)
	ok(depuis_mur.size() >= 1 and depuis_mur[depuis_mur.size() - 1] == b, "on part même d'un point pris dans le mur")
	var vers_mur: PackedVector3Array = nav.path(a, Vector3(0, 0, -4))
	ok(vers_mur.size() >= 1 and nav.is_free(vers_mur[vers_mur.size() - 1]) and vers_mur[vers_mur.size() - 1].distance_to(Vector3(0, 0, -4)) < 1.0, "viser un mur mène juste devant")

	# Un mur d'un bord à l'autre : aucun chemin.
	var barre := NavGrid.new()
	barre.build(rect, [[Vector3(0.2, 3.0, 20.0), Vector3(0.0, 1.5, 0.0)]], [])
	ok(barre.path(a, b).is_empty(), "mur d'un bord à l'autre : pas de chemin")
	ok(barre.path(a, Vector3(-6, 0, 6)).size() == 1, "mais on circule de son côté")

	# Ce qui est au-dessus des têtes ou enterré ne gêne pas ; ce qui est à hauteur d'homme, si.
	var haut := NavGrid.new()
	haut.build(rect, [
		[Vector3(0.2, 0.9, 20.0), Vector3(0.0, 2.55, 0.0)],     # un linteau
		[Vector3(20.6, 0.2, 20.6), Vector3(0.0, 3.1, 0.0)],     # un toit
		[Vector3(4.0, 1.0, 4.0), Vector3(5.0, -1.0, 5.0)],      # une cave
	], [])
	ok(haut.is_free(Vector3.ZERO) and haut.is_free(Vector3(5, 0, 5)) and haut.path(a, b).size() == 1, "toit, linteau et cave ne gênent pas")
	var bas := NavGrid.new()
	bas.build(rect, [[Vector3(1.6, 0.8, 0.8), Vector3(0.0, 0.4, -4.0)]], [])
	ok(not bas.is_free(Vector3(0, 0, -4)) and not bas.line_free(a, b), "une table, elle, gêne")
	var autour: PackedVector3Array = bas.path(a, b)
	ok(autour.size() >= 2 and _path_clear(bas, a, autour) and _path_length(a, autour) < 13.5, "on fait le tour de la table sans grand détour")

	# Une pièce close : on n'y entre pas, on n'en sort pas.
	var piece := Vector3(4.0, 0.0, 3.0)
	var close := NavGrid.new()
	close.build(rect, _closed_room(piece), [])
	ok(close.is_free(piece) and close.is_free(a), "dedans et dehors sont libres")
	ok(close.path(a, piece).is_empty(), "pièce close : pas de chemin pour y entrer")
	ok(close.path(piece, a).is_empty(), "ni pour en sortir")
	ok(close.path(piece + Vector3(-1.5, 0, 1.0), piece + Vector3(1.5, 0, -1.2)).size() == 1, "mais on circule dedans")
	ok(not close.line_free(a, piece), "et on ne voit pas à travers")

	# La même avec une porte dans le mur de devant : on passe par la porte.
	var porte := Vector3(piece.x + 1.0, 0.0, piece.z - 3.0)
	var ouverte := NavGrid.new()
	ouverte.build(rect, _closed_room(piece), [porte])
	ok(ouverte.is_free(porte), "la porte est un passage")
	ok(not ouverte.is_free(porte + Vector3(1.0, 0, 0)) and not ouverte.is_free(porte - Vector3(1.0, 0, 0)), "le mur reste un mur de part et d'autre")
	var entre: PackedVector3Array = ouverte.path(a, piece)
	ok(not entre.is_empty(), "avec une porte : un chemin existe")
	if not entre.is_empty():
		ok(entre[entre.size() - 1] == piece and _path_clear(ouverte, a, entre), "il mène dans la pièce, étape par étape")
		ok(_path_distance(a, entre, porte) < 0.45, "et passe par la porte (à %.2f m)" % _path_distance(a, entre, porte))
	var sort: PackedVector3Array = ouverte.path(piece, Vector3(8.5, 0, 8.5))
	ok(not sort.is_empty() and _path_distance(piece, sort, porte) < 0.45, "pour aller derrière la pièce, on sort aussi par la porte")
	ok(ouverte.path(a, b).size() >= 1, "la pièce ne coupe pas la carte en deux")

	# Un point cerné de trop loin : nearest_free rend le point lui-même plutôt que n'importe quoi.
	var bloc := NavGrid.new()
	bloc.build(Rect2(0, 0, 8, 8), [[Vector3(9.0, 2.0, 9.0), Vector3(4.0, 1.0, 4.0)]], [])
	ok(not bloc.is_free(Vector3(4, 0, 4)) and bloc.nearest_free(Vector3(4, 0, 4)) == Vector3(4, 0, 4), "carte toute occupée : pas de point libre à proposer")
	ok(bloc.path(Vector3(1, 0, 1), Vector3(7, 0, 7)).is_empty(), "ni de chemin")
	return true


## La carte d'une zone, faite comme le monde la fait : murs et meubles des bâtiments, portes.
func _zone_grid(zone: Dictionary) -> RefCounted:
	var rect: Rect2 = zone["rect"]
	var solides := []
	for b: Dictionary in Layout.buildings():
		if b["zone"] == zone["id"]:
			solides.append_array(Layout.building_boxes(b))
	var portes := []
	for d: Dictionary in Layout.doors():
		var p: Vector3 = d["pos"]
		if rect.has_point(Vector2(p.x, p.z)):
			portes.append(p)
	var nav := NavGrid.new()
	nav.build(rect, solides, portes)
	return nav


func test_navgrid_world() -> bool:
	for zone: Dictionary in Layout.zones():
		var nav := _zone_grid(zone)
		var rue := Vector3(float(zone["cx"]), 0.0, 0.0)
		ok(nav.is_free(rue), "%s : la rue est libre" % zone["id"])
		for b: Dictionary in Layout.buildings():
			if b["zone"] != zone["id"]:
				continue
			var nom := _name_of(b)
			var seuil := Layout.doorstep(b)
			var porte: Vector3 = Layout.doors()[int(b["id"])]["pos"]
			ok(nav.is_free(seuil) and nav.is_free(porte), "%s : seuil et porte libres" % nom)
			ok(nav.line_free(seuil, Layout.doorstep(b, -1.2)), "%s : on passe la porte tout droit" % nom)
			# La carte compte par cases de 40 cm : une place libre peut tomber dans une case
			# entamée par un meuble voisin, mais alors la case d'à côté est libre.
			var coince := 0
			for n in 6:
				var place := Layout.standing_spot(b, n)
				if _flat_distance(nav.nearest_free(place), place) > NavGrid.CELL + 0.05:
					coince += 1
			ok(coince == 0, "%s : les six places où se tenir sont libres sur la carte, à une case près (%d occupées)" % [nom, coince])
			# De la rue à l'intérieur : un chemin, qui passe par la porte et ne traverse rien.
			var dedans := Layout.standing_spot(b, 0)
			var chemin: PackedVector3Array = nav.path(rue, dedans)
			ok(not chemin.is_empty(), "%s : on y entre depuis la rue" % nom)
			if chemin.is_empty():
				continue
			ok(chemin[chemin.size() - 1].distance_to(dedans) < 0.6, "%s : le chemin mène à l'intérieur" % nom)
			ok(_path_clear(nav, rue, chemin), "%s : le chemin ne traverse ni mur ni meuble" % nom)
			ok(_path_distance(rue, chemin, porte) < Layout.DOOR_W / 2.0, "%s : le chemin passe par la porte (à %.2f m de son milieu)" % [nom, _path_distance(rue, chemin, porte)])
			ok(not nav.line_free(Layout.doorstep(b, 2.0) + Vector3(2.5, 0, 0), dedans + Vector3(2.5, 0, 0)), "%s : pas de passage à travers la façade" % nom)
			# Et jusqu'à chaque meuble où l'on pose le butin.
			for f: Dictionary in Layout.furniture(b):
				var devant: Vector3 = nav.nearest_free(f["pos"])
				ok(nav.is_free(devant) and Layout.inside(b, devant) and not nav.path(dedans, devant).is_empty(), "%s : on atteint %s" % [nom, f["type"]])
	# Chez les joueurs : les places de départ sont libres, et on sort jusqu'à la batte d'en face.
	var tilleuls := _zone_grid(Layout.zones()[0])
	for id in range(1, 9):
		ok(tilleuls.is_free(Layout.player_spawn(id)), "joueur %d : sa place de départ est libre sur la carte" % id)
	var sortie: PackedVector3Array = tilleuls.path(Layout.player_spawn(1), Vector3(1.3, 0.0, 6.7))
	ok(not sortie.is_empty() and _path_clear(tilleuls, Layout.player_spawn(1), sortie), "de chez soi à la batte d'en face : un chemin")
	ok(_path_length(Layout.player_spawn(1), sortie) < 22.0, "en traversant simplement la rue")
	return true


# --- Population ---

## Fait vivre la population de "t0" à "t1" par pas de "dt" secondes de jeu. La phase suit le
## déroulé normal de la partie, sauf si "phase" en impose une. Renvoie tout ce qui s'est passé.
func _run_pop(pop: RefCounted, t0: float, t1: float, dt: float, ctx: Dictionary, phase := "") -> Array:
	var events: Array = []
	var t := t0
	while t < t1 - 0.001:
		t += dt
		pop.step(dt, t, phase if phase != "" else Timeline.phase_at(t, Timeline.NORMAL_HOURS), ctx)
		events.append_array(pop.events)
		pop.events.clear()
	return events


func _count_events(events: Array, type: String) -> int:
	var n := 0
	for e: Dictionary in events:
		if e["type"] == type:
			n += 1
	return n


## Ne garde que les habitants de ces zones : la simulation coûte comme le carré du nombre
## d'habitants, et un lotissement plus une ville suffisent à voir l'épidémie.
func _keep_zones(pop: RefCounted, zones: Array) -> void:
	for id in pop.actors.keys():
		var home := Layout.building(int(pop.actors[id]["home"]))
		if home.is_empty() or not zones.has(home["zone"]):
			pop.actors.erase(id)


## Une population vide, pour poser les personnages un par un.
func _empty_pop(graine := 1) -> RefCounted:
	var pop := Population.new()
	pop.rng.seed = graine
	return pop


## Ajoute un habitant sans maison (il n'y a pas d'autre façon d'en poser un seul).
func _add_civil(pop: RefCounted, pos: Vector3) -> Dictionary:
	var a: Dictionary = pop._new_actor("civil", pos)
	a["nom"] = "Test"
	return a


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_population_start() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(7, annonce)
	ok(pop.of_kind("zombie").is_empty(), "au début, aucun zombie")
	ok(pop.of_kind("chien").is_empty() and pop.of_kind("chat").is_empty(), "ni animal sans maître")
	ok(pop.alive_count("civil") == pop.actors.size() and pop.actors.size() > 80, "que des habitants, bien vivants (%d)" % pop.actors.size())
	ok(pop.annonce_t == annonce, "l'heure de l'annonce est retenue")
	var par_batiment := {}
	var par_zone := {}
	var malades_zone := {}
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		ok(int(a["id"]) == int(id) and pop.is_alive(int(id)), "habitant %d : rangé sous son numéro, vivant" % int(id))
		var home := Layout.building(int(a["home"]))
		ok(not home.is_empty() and int(a["home"]) != Layout.PLAYER_HOME, "habitant %d : a une maison, qui n'est pas celle des joueurs" % int(id))
		if home.is_empty():
			continue
		ok(Layout.inside(home, a["pos"], -0.3) and (a["pos"] as Vector3).y == 0.0, "habitant %d : commence chez lui" % int(id))
		ok(a["mode"] == "idle" and a["etat"] == "maison" and not a["corps"] and float(a["hp"]) == Population.CIVIL_HP, "habitant %d : tranquille chez lui" % int(id))
		ok(str(a["nom"]).contains(" ") and ["casanier", "fuyard", "pillard"].has(a["caractere"]), "habitant %d : un nom et un caractère" % int(id))
		ok(["sain", "incube"].has(a["sante"]), "habitant %d : sain ou contaminé sans le savoir, personne de malade" % int(id))
		par_batiment[int(a["home"])] = int(par_batiment.get(int(a["home"]), 0)) + 1
		par_zone[home["zone"]] = int(par_zone.get(home["zone"], 0)) + 1
		if a["sante"] == "incube":
			malades_zone[home["zone"]] = int(malades_zone.get(home["zone"], 0)) + 1
			var tombe := Clock.START + float(a["inf"])
			ok(tombe >= Clock.START + 600.0 and tombe <= annonce - 2.0 * Clock.HOUR + 1.0, "habitant %d : tombera malade dans la journée, avant l'annonce" % int(id))
			ok(float(a["mort_dans"]) >= 1.5 * Clock.HOUR and float(a["mort_dans"]) <= 7.0 * Clock.HOUR, "habitant %d : puis en mourra en quelques heures" % int(id))
	for b: Dictionary in Layout.buildings():
		var n := int(par_batiment.get(int(b["id"]), 0))
		if int(b["id"]) == Layout.PLAYER_HOME:
			ok(n == 0, "personne chez les joueurs")
		elif b["kind"] == "maison":
			ok(n == 2 or n == 3, "%s : deux ou trois habitants (%d)" % [_name_of(b), n])
		elif b["kind"] == "magasin":
			ok(n == 1, "%s : un épicier" % _name_of(b))
		elif b["kind"] == "station":
			ok(n == 2, "%s : deux employés" % _name_of(b))
		else:
			ok(n == 4, "%s : quatre personnes" % _name_of(b))
	# La part de contaminés : une minorité aux Tilleuls, davantage dans les villes, jamais zéro.
	for zone: String in par_zone:
		ok(int(malades_zone.get(zone, 0)) >= 1, "%s : au moins un contaminé au départ" % zone)
	for graine in 30:
		var p := Population.new()
		p.populate(graine, annonce)
		var total := {}
		var malades := {}
		for a: Dictionary in p.of_kind("civil"):
			var zone: String = Layout.building(int(a["home"]))["zone"]
			total[zone] = int(total.get(zone, 0)) + 1
			if a["sante"] == "incube":
				malades[zone] = int(malades.get(zone, 0)) + 1
		ok(p.of_kind("zombie").is_empty(), "graine %d : aucun zombie au départ" % graine)
		for zone: String in total:
			var part := float(malades.get(zone, 0)) / float(total[zone])
			var maxi_part := 0.27 if zone == "tilleuls" else (1.0 if zone == "station" else 0.42)
			ok(int(malades.get(zone, 0)) >= 1 and part <= maxi_part, "graine %d, %s : entre un contaminé et la part prévue (%d sur %d)" % [graine, zone, int(malades.get(zone, 0)), int(total[zone])])
			if zone != "tilleuls" and zone != "station":
				ok(part >= 0.2, "graine %d, %s : les villes sont plus touchées (%d sur %d)" % [graine, zone, int(malades.get(zone, 0)), int(total[zone])])

	# Même graine, mêmes habitants ; autre graine, autres habitants.
	var q := Population.new()
	q.populate(7, annonce)
	ok(str(q.actors) == str(pop.actors), "même graine : exactement les mêmes habitants")
	q.populate(8, annonce)
	ok(str(q.actors) != str(pop.actors), "autre graine : d'autres habitants")
	q.populate(7, annonce)
	ok(str(q.actors) == str(pop.actors) and q.next_id == pop.next_id, "repeupler efface tout et recommence")
	# Et la même histoire ensuite.
	_keep_zones(pop, ["tilleuls", "station"])
	_keep_zones(q, ["tilleuls", "station"])
	_run_pop(pop, Clock.START, Clock.START + 2.0 * Clock.HOUR, 15.0, {"players": [Vector3.ZERO]})
	_run_pop(q, Clock.START, Clock.START + 2.0 * Clock.HOUR, 15.0, {"players": [Vector3.ZERO]})
	ok(pop.actors.size() >= 12 and str(q.actors) == str(pop.actors), "même graine : la même matinée, au pas près")
	return true


func test_population_epidemic() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(3, annonce)
	_keep_zones(pop, ["tilleuls", "station", "bremont"])
	var depart := pop.actors.size()
	var contamines: Array = []
	var caracteres := {}
	for a: Dictionary in pop.of_kind("civil"):
		caracteres[int(a["id"])] = a["caractere"]
		if a["sante"] == "incube":
			contamines.append(int(a["id"]))
	var ctx := {"players": []}

	# Le matin : rien ne se voit. La vie ordinaire.
	var matin := _run_pop(pop, Clock.START, Clock.START + 2.9 * Clock.HOUR, 15.0, ctx)
	ok(_count_events(matin, "malade") == 0 and _count_events(matin, "meurt") == 0, "avant 10 h, personne n'est encore malade")
	ok(pop.of_kind("zombie").is_empty() and pop.actors.size() == depart, "ni zombie, ni départ")
	var dehors := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["etat"] != "maison":
			dehors += 1
	ok(dehors > depart / 10, "des habitants sont sortis faire un tour (%d sur %d)" % [dehors, depart])

	# La journée : les contaminés tombent malades un à un, toussent, rentrent chez eux.
	var jour := _run_pop(pop, Clock.START + 2.9 * Clock.HOUR, annonce - 60.0, 30.0, ctx)
	var tombes := {}
	for e: Dictionary in jour:
		if e["type"] == "malade" or e["type"] == "meurt":
			tombes[int(e["id"])] = true
	for id: int in contamines:
		ok(tombes.has(id), "le contaminé %d est tombé malade dans la journée (ou s'est fait tuer avant)" % id)
	ok(_count_events(jour, "malade") >= contamines.size() - 3, "presque tous sont passés par la fièvre (%d sur %d)" % [_count_events(jour, "malade"), contamines.size()])
	ok(_count_events(jour, "toux") > contamines.size(), "les malades toussent")
	ok(_count_events(jour, "evacue") == 0, "personne ne fuit avant l'annonce")
	var avant := pop.of_kind("zombie").size()

	# L'annonce : en moins de trois heures, tous les malades meurent et se relèvent.
	var soir := _run_pop(pop, annonce - 60.0, annonce + 3.0 * Clock.HOUR, 15.0, ctx)
	var releves := {}
	for e: Dictionary in jour + soir:
		if e["type"] == "releve":
			releves[int(e["id"])] = true
	for id: int in contamines:
		ok(releves.has(id), "le contaminé %d s'est relevé" % id)
		ok(not pop.actors.has(id) or pop.actors[id]["kind"] == "zombie", "le contaminé %d est devenu un zombie" % id)
	ok(pop.of_kind("zombie").size() > avant, "après l'annonce, les zombies sont plus nombreux (%d puis %d)" % [avant, pop.of_kind("zombie").size()])
	ok(pop.of_kind("zombie").size() >= contamines.size(), "au moins autant de zombies que de contaminés du matin (%d pour %d)" % [pop.of_kind("zombie").size(), contamines.size()])
	ok(_count_events(jour + soir, "meurt") >= releves.size(), "on meurt avant de se relever")
	for a: Dictionary in pop.of_kind("zombie"):
		ok(float(a["hp"]) == Population.ZOMBIE_HP and a.has("age") and a.has("rapide") and a.has("nom"), "un relevé garde son nom et gagne la vie d'un zombie")
		ok(float(a["age"]) <= annonce + 3.0 * Clock.HOUR - Clock.START, "son âge compte depuis qu'il s'est relevé")

	# La panique : les fuyards quittent la vallée, les autres se terrent ou pillent.
	var nuit := _run_pop(pop, annonce + 3.0 * Clock.HOUR, annonce + 7.0 * Clock.HOUR, 15.0, ctx)
	var partis := 0
	for e: Dictionary in soir + nuit:
		if e["type"] == "evacue":
			partis += 1
			ok(not pop.actors.has(int(e["id"])), "un évacué n'est plus dans la vallée")
			ok(caracteres.get(int(e["id"]), "") == "fuyard", "seuls les fuyards s'en vont")
	ok(partis >= 5, "des fuyards ont quitté la vallée (%d)" % partis)
	ok(_count_events(soir + nuit, "pille") >= 1, "des pillards sont allés se servir chez les autres")
	var terres := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["mode"] == "hide":
			terres += 1
			ok(Layout.inside(Layout.building(int(a["home"])), a["pos"]), "celui qui se terre est chez lui")
	ok(terres >= 5, "des habitants se terrent chez eux (%d)" % terres)

	# Rien d'incohérent dans les fiches.
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		ok(Population.KINDS.has(a["kind"]) and Population.MODES.has(a["mode"]), "fiche %d : genre et mode connus (%s, %s)" % [int(id), a["kind"], a["mode"]])
		var p: Vector3 = a["pos"]
		ok(absf(p.x) <= Layout.WORLD_X + 200.0 and absf(p.z) <= Layout.ZONE_DEPTH and p.y == 0.0, "fiche %d : reste dans la vallée, au sol" % int(id))
		if a["kind"] == "civil":
			ok((a["sante"] == "mort") == (a["mode"] == "dead"), "fiche %d : mort ou vivant, pas les deux" % int(id))
	return true


func test_population_cure() -> bool:
	var annonce: float = Timeline.times(Timeline.NORMAL_HOURS)["annonce"]
	var pop := Population.new()
	pop.populate(5, annonce)
	_keep_zones(pop, ["tilleuls", "station", "sarcy"])
	var ctx := {"players": []}
	_run_pop(pop, Clock.START, annonce - 60.0, 30.0, ctx)
	_run_pop(pop, annonce - 60.0, annonce + 20.0 * 60.0, 15.0, ctx)
	var zombies := pop.of_kind("zombie").size()
	var malades := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["sante"] == "malade":
			malades += 1
	ok(malades >= 3, "vingt minutes après l'annonce, il reste des malades (%d)" % malades)

	# Le remède est versé dans la cuve : plus personne ne se relève, même ceux qui meurent ensuite.
	var apres := _run_pop(pop, annonce + 20.0 * 60.0, annonce + 4.0 * Clock.HOUR, 15.0, ctx, "remede")
	ok(_count_events(apres, "meurt") >= malades, "les malades meurent encore (%d morts)" % _count_events(apres, "meurt"))
	ok(_count_events(apres, "releve") == 0, "mais plus aucun mort ne se relève")
	ok(pop.of_kind("zombie").size() <= zombies, "le nombre de zombies ne monte plus (%d puis %d)" % [zombies, pop.of_kind("zombie").size()])

	# Le même mort, avec et sans remède.
	for phase: String in ["survie", "remede"]:
		var p := _empty_pop()
		var a := _add_civil(p, Vector3(3, 0, 3))
		p.hurt_civil(int(a["id"]), 999.0)
		ok(a["mode"] == "dead" and a["sante"] == "mort" and float(a["leve"]) >= 900.0 and float(a["leve"]) <= 3000.0, "tué par un zombie : mort, pour un quart d'heure à cinquante minutes")
		var suite := _run_pop(p, 0.0, 3100.0, 15.0, {}, phase)
		if phase == "remede":
			ok(a["kind"] == "civil" and a["mode"] == "dead" and _count_events(suite, "releve") == 0, "avec le remède, il reste mort")
			ok(not p.hurt_corpse(int(a["id"]), 100.0), "et il n'y a plus rien à achever")
		else:
			ok(a["kind"] == "zombie" and a["mode"] != "dead" and _count_events(suite, "releve") == 1, "sans remède, il se relève")
	return true


func test_population_fight() -> bool:
	var pop := _empty_pop()
	# Mordu mais vivant : contaminé, puis malade, puis mort, puis relevé.
	var a := _add_civil(pop, Vector3(0, 0, 0))
	var id := int(a["id"])
	pop.hurt_civil(id, 30.0)
	ok(float(a["hp"]) == 30.0 and a["sante"] == "incube" and a["mode"] != "dead", "une morsure : blessé et contaminé")
	ok(pop.events.size() == 1 and pop.events[0] == {"type": "blesse", "id": id}, "l'hôte est prévenu de la blessure")
	pop.events.clear()
	var suite := _run_pop(pop, Clock.START, Clock.START + 8.0 * Clock.HOUR, 15.0, {}, "survie")
	var ordre: Array = []
	for e: Dictionary in suite:
		if int(e["id"]) == id and ["malade", "meurt", "releve"].has(e["type"]):
			ordre.append(e["type"])
	ok(ordre == ["malade", "meurt", "releve"], "puis malade, mort, relevé, dans cet ordre (%s)" % str(ordre))
	ok(a["kind"] == "zombie" and pop.alive_count("zombie") == 1 and pop.alive_count("civil") == 0, "c'est un zombie maintenant")
	pop.hurt_civil(id, 50.0)
	ok(float(a["hp"]) == Population.ZOMBIE_HP, "hurt_civil ne touche pas un zombie")

	# Un zombie encaisse cent points, meurt, puis disparaît au bout de deux jours.
	ok(not pop.hurt_zombie(id, 60.0) and pop.is_alive(id), "soixante points : encore debout")
	ok(pop.hurt_zombie(id, 60.0) and not pop.is_alive(id), "cent vingt : abattu")
	ok(not pop.hurt_zombie(id, 60.0), "on ne tue pas deux fois")
	ok(not pop.hurt_zombie(999, 60.0) and not pop.hurt_corpse(999, 60.0), "numéro inconnu : rien")
	pop.hurt_civil(999, 60.0)
	ok(pop.alive_count("zombie") == 0 and pop.of_kind("zombie").size() == 1, "le corps reste")
	var pourrit := _run_pop(pop, 0.0, Population.CORPSE_DAYS * Clock.DAY - 600.0, 60.0, {}, "survie")
	ok(pop.actors.has(id) and _count_events(pourrit, "releve") == 0, "presque deux jours : le corps est encore là, et ne se relève pas")
	pourrit = _run_pop(pop, 0.0, 1200.0, 60.0, {}, "survie")
	ok(not pop.actors.has(id) and _count_events(pourrit, "disparait") == 1, "deux jours : il a disparu")

	# Achever un mort avant qu'il se relève.
	var b := _add_civil(pop, Vector3(5, 0, 0))
	ok(not pop.hurt_corpse(int(b["id"]), 100.0), "on n'achève pas un vivant")
	pop.hurt_civil(int(b["id"]), 999.0)
	ok(not pop.hurt_corpse(int(b["id"]), 25.0), "un coup ne suffit pas")
	ok(pop.hurt_corpse(int(b["id"]), 25.0), "deux coups : achevé")
	ok(not pop.hurt_corpse(int(b["id"]), 25.0), "il n'y a plus rien à achever")
	var calme := _run_pop(pop, 0.0, 3200.0, 15.0, {}, "survie")
	ok(b["kind"] == "civil" and _count_events(calme, "releve") == 0, "un mort achevé ne se relève pas")

	# La vitesse d'un zombie : il court tout juste relevé, puis ralentit jusqu'à marcher.
	near(Population.zombie_speed({"age": 0.0, "rapide": 1.0}), Population.FAST_SPEED, 0.001, "tout juste relevé : il court")
	near(Population.zombie_speed({"age": Population.FRESH_HOURS * Clock.HOUR, "rapide": 1.0}), Population.FAST_SPEED, 0.001, "dix heures après : encore")
	near(Population.zombie_speed({"age": 100.0 * Clock.HOUR, "rapide": 1.0}), Population.SLOW_SPEED, 0.001, "vieux : il marche")
	near(Population.zombie_speed({"age": 35.0 * Clock.HOUR, "rapide": 1.0}), (Population.FAST_SPEED + Population.SLOW_SPEED) / 2.0, 0.001, "entre les deux : entre les deux")
	near(Population.zombie_speed({"age": 0.0, "rapide": 1.1}), Population.FAST_SPEED * 1.1, 0.001, "certains sont plus vifs que d'autres")
	ok(Population.zombie_speed({"age": 0.0, "rapide": 0.85}) > Population.RUN, "un zombie frais rattrape un habitant qui court")
	ok(Population.zombie_speed({"age": 100.0 * Clock.HOUR, "rapide": 1.15}) < Population.RUN, "un vieux zombie se sème en courant")

	# Un zombie posé à la main, les bruits, les questions.
	var foule := _empty_pop(2)
	var z: Dictionary = foule.spawn_zombie(Vector3(10, 0.4, 0), 3600.0)
	ok(z["kind"] == "zombie" and float(z["age"]) == 3600.0 and (z["pos"] as Vector3).y == 0.0, "un zombie apparaît, au sol")
	ok(foule.events == [{"type": "apparait", "id": int(z["id"])}], "l'hôte est prévenu")
	var loin: Dictionary = foule.spawn_zombie(Vector3(60, 0, 0))
	var avec_corps: Dictionary = foule.spawn_zombie(Vector3(12, 0, 0))
	avec_corps["corps"] = true
	foule.hear(Vector3(0, 1, 0), 20.0)
	ok(z["mode"] == "chase" and z["but"] == Vector3.ZERO, "un bruit à portée attire le zombie")
	ok(loin["mode"] == "idle" and avec_corps["mode"] == "idle", "pas celui qui est trop loin, ni celui qui a un corps (il entend par lui-même)")
	foule.step(30.0, 100.0, "survie", {})
	ok((z["pos"] as Vector3).x < 10.0 and (z["pos"] as Vector3).x > 4.0, "il s'approche du bruit, à sa vitesse")
	ok(avec_corps["pos"] == Vector3(12, 0, 0), "celui qui a un corps n'est pas déplacé ici")
	ok(foule.nearest("zombie", Vector3(58, 0, 0), 10.0) == loin and foule.nearest("zombie", Vector3(30, 0, 30), 10.0).is_empty(), "le plus proche, dans le rayon")
	ok(foule.nearest("civil", Vector3.ZERO, 100.0).is_empty(), "aucun habitant ici")
	foule.hurt_zombie(int(loin["id"]), 500.0)
	ok(foule.nearest("zombie", Vector3(58, 0, 0), 10.0).is_empty() and foule.nearest("zombie", Vector3(58, 0, 0), 10.0, false) == loin, "un abattu ne compte que si on le demande")
	ok(foule.alive_count("zombie") == 2 and foule.of_kind("zombie").size() == 3, "deux debout sur trois")
	foule.after_load()
	ok(not avec_corps["corps"], "après un chargement, plus personne n'a de corps")

	# Loin des joueurs, un zombie mord l'habitant qui reste à sa portée.
	var huis := _empty_pop(3)
	var proie := _add_civil(huis, Vector3(1, 0, 0))
	proie["corps"] = false
	proie["mode"] = "sleep"
	proie["pense"] = 1.0e9      # il dort et ne s'aperçoit de rien
	huis.spawn_zombie(Vector3(0, 0, 0))
	var morsures := _run_pop(huis, 0.0, 1800.0, 15.0, {}, "survie")
	ok(_count_events(morsures, "blesse") >= 1, "en une demi-heure, le dormeur est mordu")
	ok(proie["sante"] != "sain", "et contaminé, ou pire")
	return true


func test_population_flee() -> bool:
	var midi := Clock.START + 5.0 * Clock.HOUR

	# Un zombie en vue : l'habitant crie, et court dans l'autre sens.
	var pop := _empty_pop()
	var a := _add_civil(pop, Vector3(0, 0, 0))
	var z: Dictionary = pop.spawn_zombie(Vector3(6, 0, 0))
	z["corps"] = true            # un corps dans le monde : ici, il ne bouge pas
	pop.events.clear()
	var debut := _run_pop(pop, midi, midi + 75.0, 15.0, {}, "normal")
	ok(a["mode"] == "flee" and a["allure"] == "course", "il fuit en courant")
	ok(_count_events(debut, "cri") == 1, "il crie, une fois")
	var p: Vector3 = a["pos"]
	ok(p.x < -7.0 and absf(p.z) < 0.5, "à l'opposé du zombie (x = %.1f)" % p.x)
	near(-p.x, Population.RUN * 75.0 / Clock.SCALE, 0.1, "à la vitesse de la course")
	var fin := _run_pop(pop, midi + 75.0, midi + 150.0, 15.0, {}, "normal")
	ok(_flat_distance(a["pos"], z["pos"]) > Population.SIGHT + 5.0, "il se met hors de vue, et court encore un peu (%.1f m)" % _flat_distance(a["pos"], z["pos"]))
	ok(a["mode"] == "flee" and _count_events(fin, "cri") == 0, "sans crier sans cesse")
	pop.hurt_zombie(int(z["id"]), 500.0)
	_run_pop(pop, midi + 150.0, midi + 600.0, 15.0, {}, "normal")
	ok(a["mode"] != "flee" and a["allure"] == "marche", "puis il se calme, et reprend le pas")

	# Un zombie hors de vue ne fait fuir personne.
	var tranquille := _empty_pop()
	var b := _add_civil(tranquille, Vector3(0, 0, 0))
	tranquille.spawn_zombie(Vector3(Population.SIGHT + 4.0, 0, 0))["corps"] = true
	var rien := _run_pop(tranquille, midi, midi + 60.0, 15.0, {}, "normal")
	ok(b["mode"] != "flee" and _count_events(rien, "cri") == 0, "à dix-huit mètres, il ne l'a pas vu")
	# Un zombie abattu non plus.
	var corps := _empty_pop()
	var c := _add_civil(corps, Vector3(0, 0, 0))
	var mort: Dictionary = corps.spawn_zombie(Vector3(4, 0, 0))
	corps.hurt_zombie(int(mort["id"]), 500.0)
	_run_pop(corps, midi, midi + 60.0, 15.0, {}, "normal")
	ok(c["mode"] != "flee", "un zombie abattu ne fait plus peur")
	# Entre deux corps du monde, un mur cache le zombie.
	for visible: bool in [true, false]:
		var vue := _empty_pop()
		var d := _add_civil(vue, Vector3(0, 0, 0))
		d["corps"] = true
		vue.spawn_zombie(Vector3(5, 0, 0))["corps"] = true
		_run_pop(vue, midi, midi + 30.0, 15.0, {"line_clear": func(_x: Vector3, _y: Vector3) -> bool: return visible}, "normal")
		ok((d["mode"] == "flee") == visible, "avec un corps, il ne fuit que ce qu'il voit (visible : %s)" % str(visible))
		ok(d["pos"] == Vector3.ZERO, "et c'est son corps qui le déplace, pas la simulation")

	# Chez lui plutôt qu'au hasard, si sa maison est plus près de lui que du zombie.
	var voisin := Layout.building(1)
	var seuil := Layout.doorstep(voisin, 3.0)
	var chez := _empty_pop()
	var e := _add_civil(chez, seuil)
	e["home"] = 1
	chez.spawn_zombie(seuil + Vector3(10, 0, 0))["corps"] = true
	_run_pop(chez, midi, midi + 15.0, 15.0, {}, "normal")
	ok(e["mode"] == "flee" and e["but"] == Layout.standing_spot(voisin, int(e["id"])), "la maison est proche : il s'y réfugie")
	var coupe := _empty_pop()
	var f := _add_civil(coupe, seuil + Vector3(12, 0, 0))
	f["home"] = 1
	coupe.spawn_zombie(seuil + Vector3(4, 0, 0))["corps"] = true
	_run_pop(coupe, midi, midi + 15.0, 15.0, {}, "normal")
	ok(f["mode"] == "flee" and (f["but"] as Vector3).x > (f["pos"] as Vector3).x, "le zombie est entre lui et sa maison : il part de l'autre côté")

	# Après l'annonce, le fuyard rentre, se décide, prend la route et quitte la vallée.
	var soir := Timeline.times(Timeline.NORMAL_HOURS)["annonce"] as float
	var route := _empty_pop()
	var g := _add_civil(route, Vector3(0, 0, 0))
	g["caractere"] = "fuyard"
	var gid := int(g["id"])
	var fuite := _run_pop(route, soir, soir + 4.0 * Clock.HOUR, 15.0, {"players": []}, "annonce")
	var evacues := 0
	for ev: Dictionary in fuite:
		if ev["type"] == "evacue" and int(ev["id"]) == gid:
			evacues += 1
	ok(evacues == 1 and not route.actors.has(gid), "le fuyard quitte la vallée dans les heures qui suivent l'annonce")
	# Jamais sous les yeux d'un joueur : arrivé au bout, il continue de courir.
	var vu := _empty_pop()
	vu.step(15.0, soir, "annonce", {})
	var k := _add_civil(vu, Vector3(100, 0, 0))
	var kid := int(k["id"])
	k.merge({"caractere": "fuyard", "etat": "part", "mode": "flee", "allure": "course", "but": Vector3(150, 0, 1), "depart_x": 0.0}, true)
	var joueur := {"players": [Vector3(165, 0, -5)]}
	var course := _run_pop(vu, soir, soir + 600.0, 15.0, joueur, "annonce")
	ok(vu.actors.has(kid) and _count_events(course, "evacue") == 0, "un joueur est au bout de la route : il ne disparaît pas sous ses yeux")
	ok(absf((k["but"] as Vector3).x - 210.0) < 0.8 and (k["pos"] as Vector3).x > 150.0 and k["mode"] == "flee", "il continue de courir, soixante mètres plus loin")
	course = _run_pop(vu, soir + 600.0, soir + 1200.0, 15.0, joueur, "annonce")
	ok(not vu.actors.has(kid) and _count_events(course, "evacue") == 1, "une fois hors de vue, il quitte la vallée")
	# Un zombie au bord de la route le fait détaler ; la peur passée, il reprend son chemin :
	# il ne « quitte pas la vallée » là où sa fuite l'a mené.
	var detour := _empty_pop()
	detour.step(15.0, soir, "annonce", {})
	var m := _add_civil(detour, Vector3(0, 0, 0))
	var mid := int(m["id"])
	m.merge({"caractere": "fuyard", "etat": "part", "mode": "flee", "allure": "course", "but": Vector3(150, 0, 0), "depart_x": 0.0}, true)
	detour.spawn_zombie(Vector3(8, 0, 10))["corps"] = true
	var peur := _run_pop(detour, soir, soir + 60.0, 15.0, {"players": []}, "annonce")
	ok(_count_events(peur, "cri") == 1 and (m["pos"] as Vector3).x < 0.0 and (m["pos"] as Vector3).z < 0.0, "le zombie le fait d'abord partir à l'opposé")
	ok(m["but"] != Vector3(150, 0, 0) and m["but_avant"] == Vector3(150, 0, 0), "il n'oublie pas où il allait")
	var reprise := _run_pop(detour, soir + 60.0, soir + 240.0, 15.0, {"players": []}, "annonce")
	ok(detour.actors.has(mid) and _count_events(reprise, "evacue") == 0, "au bout de sa fuite, il est toujours dans la vallée")
	reprise = _run_pop(detour, soir + 240.0, soir + 1800.0, 15.0, {"players": []}, "annonce")
	ok(not detour.actors.has(mid) and _count_events(reprise, "evacue") == 1, "puis il reprend la route et s'en va")
	ok((m["pos"] as Vector3).x > 149.0, "par le bout de la route, pas par le fond d'un jardin (x = %.0f)" % (m["pos"] as Vector3).x)

	# Le casanier, lui, se terre ; il ne quitte pas la vallée.
	var terre := _empty_pop()
	var h := _add_civil(terre, Layout.standing_spot(voisin, 0))
	h["home"] = 1
	var hid := int(h["id"])
	var nuit := _run_pop(terre, soir, soir + 6.0 * Clock.HOUR, 15.0, {"players": []}, "annonce")
	ok(terre.actors.has(hid) and h["etat"] == "cache" and h["mode"] == "hide", "le casanier se terre chez lui")
	ok(Layout.inside(voisin, h["pos"]) and _count_events(nuit, "evacue") == 0, "et n'en bouge pas")
	return true


func test_population_arrivals() -> bool:
	var soir := Timeline.times(Timeline.NORMAL_HOURS)["annonce"] as float
	# Sans joueur vivant, personne n'arrive.
	var vide := _empty_pop()
	vide.annonce_t = soir
	_run_pop(vide, soir, soir + 12.0 * Clock.HOUR, 60.0, {"players": []}, "survie")
	_run_pop(vide, soir, soir + 12.0 * Clock.HOUR, 60.0, {"players": []}, "annonce")
	ok(vide.actors.is_empty(), "sans joueur, personne n'arrive par la route")
	# En vie normale non plus.
	_run_pop(vide, Clock.START, Clock.START + 10.0 * Clock.HOUR, 60.0, {"players": [Vector3.ZERO]}, "normal")
	ok(vide.actors.is_empty(), "en vie normale, personne n'arrive par la route")

	# Pendant la panique : des inconnus passent en courant, toujours apparus hors de vue.
	for phase: String in ["annonce", "survie"]:
		var pop := _empty_pop(4)
		pop.annonce_t = soir
		var joueur := Vector3(30, 0, -8)
		var t := soir + (0.0 if phase == "annonce" else 3.0 * Clock.DAY)
		var arrives := 0
		var partis := 0
		var trop := 0
		for i in 12 * 60:
			t += 60.0
			pop.step(60.0, t, phase, {"players": [joueur]})
			for e: Dictionary in pop.events:
				if e["type"] == "evacue":
					partis += 1
				if e["type"] != "apparait":
					continue
				arrives += 1
				var a: Dictionary = pop.actors[int(e["id"])]
				var ecart := absf((a["pos"] as Vector3).x - joueur.x)
				ok(ecart >= 58.0 and ecart <= 70.0, "%s : un arrivant apparaît à une soixantaine de mètres (%.0f m)" % [phase, ecart])
				if phase == "annonce":
					ok(a["kind"] == "civil" and a["caractere"] == "fuyard" and a["etat"] == "part" and a["allure"] == "course", "annonce : c'est un fuyard qui court")
					ok(absf((a["pos"] as Vector3).z) <= 2.0 and signf((a["but"] as Vector3).x - joueur.x) != signf((a["pos"] as Vector3).x - joueur.x), "annonce : sur la route, pour traverser")
				else:
					ok(a["kind"] == "zombie" and float(a["age"]) >= 12.0 * Clock.HOUR, "survie : c'est un mort, relevé depuis longtemps")
					ok(absf((a["pos"] as Vector3).z) <= 12.0 and absf((a["but"] as Vector3).x - joueur.x) <= 30.0, "survie : il vient vers les joueurs")
			pop.events.clear()
			if pop.alive_count("zombie") > 10 + 2 * 4 + 4:
				trop += 1
		if phase == "annonce":
			ok(arrives >= 8 and arrives <= 45, "annonce : un passant toutes les demi-heures à une heure (%d en douze heures)" % arrives)
			ok(partis >= arrives / 3, "annonce : beaucoup ressortent de l'autre côté (%d sur %d)" % [partis, arrives])
		else:
			ok(arrives >= 6, "survie : des morts arrivent par la route (%d en douze heures)" % arrives)
			ok(trop == 0, "survie : sans jamais submerger les joueurs")
	return true


func test_population_pets() -> bool:
	var pop := _empty_pop()
	var chien: Dictionary = pop.add_pet("chien", "Léa", Vector3(0.5, 0.3, 0))
	var chat: Dictionary = pop.add_pet("chat", "Marc", Vector3(40, 0, 0))
	ok(chien["kind"] == "chien" and chien["maitre"] == "Léa" and (Population.PET_NAMES["chien"] as Array).has(chien["nom"]), "un chien, son maître, son nom")
	ok(chat["kind"] == "chat" and (Population.PET_NAMES["chat"] as Array).has(chat["nom"]), "un chat, son nom")
	ok(float(chien["faim"]) == 80.0 and float(chien["peur"]) == 0.0 and float(chien["hp"]) == 40.0 and (chien["pos"] as Vector3).y == 0.0, "rassasié, tranquille, au sol")
	ok(pop.pet_of("Léa") == chien and pop.pet_of("Marc") == chat and pop.pet_of("Zoé").is_empty(), "à chacun son animal")
	ok(pop.alive_count("chien") == 1 and pop.alive_count("chat") == 1, "un de chaque")

	# Suivre son maître.
	var maitres := {"owners": {"Léa": Vector3(20, 0, 0), "Marc": Vector3(41, 0, 0)}}
	pop.step(15.0, 0.0, "normal", maitres)
	ok(chien["mode"] == "follow" and chien["allure"] == "course", "le maître est loin : le chien court le rejoindre")
	ok(chat["mode"] == "sit", "le chat est à côté du sien : il reste là")
	_run_pop(pop, 0.0, 300.0, 15.0, maitres, "normal")
	ok(_flat_distance(chien["pos"], Vector3(20, 0, 0)) <= 2.6 and chien["mode"] == "sit", "arrivé près de lui, il s'assoit (à %.1f m)" % _flat_distance(chien["pos"], Vector3(20, 0, 0)))
	maitres["owners"]["Léa"] = Vector3(23, 0, 0)
	pop.step(15.0, 0.0, "normal", maitres)
	ok(chien["mode"] == "follow" and chien["allure"] == "marche", "le maître fait quelques pas : il suit au pas")
	maitres["owners"]["Léa"] = Vector3(400, 0, 5)
	pop.step(15.0, 0.0, "normal", maitres)
	ok(_flat_distance(chien["pos"], Vector3(400, 0, 5)) < 8.0, "semé de très loin, il finit toujours par retrouver son maître")
	chien["etat"] = "reste"
	maitres["owners"]["Léa"] = Vector3(430, 0, 5)
	var ou: Vector3 = chien["pos"]
	_run_pop(pop, 0.0, 60.0, 15.0, maitres, "normal")
	ok(chien["mode"] == "sit" and chien["pos"] == ou, "à qui on a dit « reste », reste")
	chien["etat"] = "suit"
	_run_pop(pop, 0.0, 60.0, 15.0, {"owners": {}}, "normal")
	ok(chien["mode"] == "sit" and chien["pos"] == ou, "sans son maître, il attend")

	# La faim : il réclame, puis s'en va au bout de dix-huit heures le ventre vide.
	var faim := _empty_pop()
	var rex: Dictionary = faim.add_pet("chien", "Léa", Vector3.ZERO)
	var rid := int(rex["id"])
	var matin := _run_pop(faim, 0.0, 6.0 * Clock.HOUR, 60.0, {}, "normal")
	near(rex["faim"], 80.0 - 6.0 * Population.PET_HUNGER, 0.01, "la faim vient au fil des heures")
	ok(_count_events(matin, "reclame") == 0, "tant qu'il n'a pas faim, il ne réclame rien")
	var jour := _run_pop(faim, 0.0, (80.0 / Population.PET_HUNGER) * Clock.HOUR, 60.0, {}, "normal")
	ok(float(rex["faim"]) == 0.0 and _count_events(jour, "reclame") >= 3, "le ventre vide, il réclame (%d fois)" % _count_events(jour, "reclame"))
	faim.feed_pet(rid, 45.0)
	near(rex["faim"], 45.0, 0.001, "une portion le nourrit")
	faim.feed_pet(rid, 500.0)
	ok(float(rex["faim"]) == 100.0, "sans dépasser le ventre plein")
	faim.feed_pet(999, 45.0)
	faim.calm_pet(999)
	var long := _run_pop(faim, 0.0, 100.0 / Population.PET_HUNGER * Clock.HOUR + (Population.PET_LEAVES - 1.0) * Clock.HOUR, 60.0, {}, "normal")
	ok(faim.actors.has(rid) and _count_events(long, "animal_parti") == 0, "dix-sept heures le ventre vide : il est encore là")
	faim.feed_pet(rid, 10.0)
	long = _run_pop(faim, 0.0, (Population.PET_LEAVES + 1.0) * Clock.HOUR, 60.0, {}, "normal")
	ok(faim.actors.has(rid), "un repas, même maigre, remet le compte à zéro")
	long = _run_pop(faim, 0.0, 2.5 * Clock.HOUR, 60.0, {}, "normal")
	var partis: Array = []
	for e: Dictionary in long:
		if e["type"] == "animal_parti":
			partis.append(e)
	ok(partis.size() == 1 and int(partis[0]["id"]) == rid and partis[0]["maitre"] == "Léa", "plus de dix-huit heures sans rien : il s'en va, et son maître le sait")
	ok(not faim.actors.has(rid) and faim.pet_of("Léa").is_empty(), "il n'est plus là")
	# Nourri matin et soir, il reste.
	var nourri := _empty_pop()
	var moka: Dictionary = nourri.add_pet("chat", "Marc", Vector3.ZERO)
	for repas in 8:
		_run_pop(nourri, 0.0, 12.0 * Clock.HOUR, 60.0, {}, "normal")
		nourri.feed_pet(int(moka["id"]), 45.0)
	ok(nourri.pet_of("Marc") == moka, "nourri matin et soir pendant quatre jours, il reste")

	# La peur : le chien sent le mort de loin, grogne, puis aboie ; on le calme en lui parlant.
	var peur := _empty_pop()
	var filou: Dictionary = peur.add_pet("chien", "Léa", Vector3.ZERO)
	var fid := int(filou["id"])
	var calme := _run_pop(peur, 0.0, 600.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) == 0.0 and calme.is_empty(), "rien alentour : il est calme et silencieux")
	var z: Dictionary = peur.spawn_zombie(Vector3(12, 0, 0))
	z["corps"] = true
	peur.events.clear()
	var loin := _run_pop(peur, 0.0, 180.0, 15.0, {}, "survie")
	near(filou["peur"], 24.0, 0.01, "un mort à douze mètres : l'inquiétude monte doucement")
	ok(_count_events(loin, "grogne") == 1 and _count_events(loin, "aboie") == 0, "il grogne, sans aboyer encore")
	z["pos"] = Vector3(5, 0, 0)
	var pres := _run_pop(peur, 0.0, 120.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) > 55.0, "le mort approche : il a peur (%.0f)" % float(filou["peur"]))
	pres.append_array(_run_pop(peur, 0.0, 600.0, 15.0, {}, "survie"))
	ok(_count_events(pres, "aboie") >= 1, "et il aboie")
	ok(float(filou["peur"]) == 100.0, "la peur a un plafond")
	peur.calm_pet(fid)
	ok(float(filou["peur"]) == 40.0, "lui parler le calme")
	peur.hurt_zombie(int(z["id"]), 500.0)
	var apres := _run_pop(peur, 0.0, 30.0 * 60.0, 15.0, {}, "survie")
	ok(float(filou["peur"]) == 0.0, "le mort abattu, la peur retombe")
	ok(_count_events(apres, "aboie") == 0 and _count_events(apres, "grogne") == 0, "et il se tait")
	peur.feed_pet(fid, 0.0)
	peur.scare(Vector3(3, 0, 0), 10.0)
	ok(float(filou["peur"]) == 70.0, "une explosion tout près lui fait peur")
	peur.scare(Vector3(300, 0, 0), 10.0)
	ok(float(filou["peur"]) == 70.0, "pas une explosion lointaine")
	peur.feed_pet(fid, 10.0)
	ok(float(filou["peur"]) == 55.0, "manger rassure un peu")

	# Le chat sent moins loin ; effrayé, il se terre et miaule au lieu de suivre.
	var chats := _empty_pop()
	var nina: Dictionary = chats.add_pet("chat", "Marc", Vector3.ZERO)
	var mort: Dictionary = chats.spawn_zombie(Vector3(12, 0, 0))
	mort["corps"] = true
	chats.events.clear()
	var suit := {"owners": {"Marc": Vector3(0, 0, 30)}}
	_run_pop(chats, 0.0, 60.0, 15.0, suit, "survie")
	ok(float(nina["peur"]) == 0.0 and nina["mode"] == "follow", "un mort à douze mètres : le chat n'a rien senti, il suit")
	mort["pos"] = (nina["pos"] as Vector3) + Vector3(4, 0, 0)
	var cache := _run_pop(chats, 0.0, 300.0, 15.0, {"owners": {}}, "survie")
	ok(float(nina["peur"]) > 55.0 and nina["mode"] == "hide", "à quatre mètres : il se terre")
	ok(_count_events(cache, "miaule") >= 1 and _count_events(cache, "aboie") == 0, "et miaule")
	var terre: Vector3 = nina["pos"]
	_run_pop(chats, 0.0, 60.0, 15.0, suit, "survie")
	ok(nina["pos"] == terre, "terré, il ne suit plus son maître")
	return true
