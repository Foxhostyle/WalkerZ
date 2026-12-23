extends Node
## Tests automatiques, lancés avec --test=SCENARIO (voir main.gd). Le jeu tourne normalement
## et ce script joue à la place du joueur, puis affiche ce qui a réussi ou échoué.
##   objets       : ramasser, enfiler un sac, ranger de poche en poche, porter, manger, boire, lire,
##                  poser le sac avec ce qu'il contient, ouvrir une conserve à l'établi
##   persistance  : après "objets" et relance de l'hôte, tout doit être resté en l'état
##   combat       : un zombie arrive, on le tue à la batte (hôte seul)
##   mort         : se laisser tuer ; les objets tombent, le corps se relève, on revient par la route
##   poursuite    : le zombie défonce la porte pour rejoindre un joueur enfermé chez lui
##   epidemie     : de la vie normale à l'annonce, aux premiers morts, au bombardement
##   corps        : soif, robinet, sommeil qui accélère le temps
##   animal       : le chien suit, a faim, se nourrit, aboie quand un mort approche
##   remede       : réunir les éléments, lancer le générateur, fabriquer et verser le remède
##   foret        : ramasser du bois et des mûres, manger le mauvais champignon, boire à la rivière,
##                  un mort qui voit moins loin sous les arbres
##   reseau       : chez un joueur qui a rejoint : porte, robinet, lit, lampe, tout passe par l'hôte
##   blessures    : un zombie blesse le joueur ; morsure au bras, mots d'état, nettoyer, panser, le
##                  temps passe, changer le pansement, attelle fabriquée et posée, boiterie, coup affaibli
##   blesse, soigneur : à deux. L'hôte (blesse) attend, mordu au bras ; celui qui a rejoint
##                  (soigneur) le nettoie et le panse
##   confort      : Échap ouvre le menu et arrête le temps (seul), les réglages s'appliquent, la vue est
##                  lissée entre deux pas de calcul, un coup reçu dit d'où il vient, un mur étouffe les sons
##   vue-sante    : capture du panneau de santé avec plusieurs blessures
##   vue-livre    : capture du livre de premiers secours ouvert
##   fouille      : viser un placard, l'ouvrir, attendre de voir, prendre, ranger, s'éloigner, revenir ;
##                  le frigo, l'épicerie ; chez l'hôte : deux joueurs sur un meuble, le noir, pillards, bombe
##   fouille-suite: après "fouille" et relance de l'hôte, ce qui était rangé l'est resté
##   vue-inventaire, vue-rue, vue-fouille : pas de vérification, seulement une capture (--screenshot=CHEMIN)
##   horde        : un grand bruit déplace un groupe loin de tout joueur ; un mort perd le joueur et va
##                  au dernier endroit connu ; coups à la tête contre coups au corps ; un rampant ;
##                  un mort jeté à terre se relève
##   fenetres     : ouvrir, tirer le rideau, briser, enjamber, se couper, dégager le verre ; un mort
##                  entre par la fenêtre brisée ; planches clouées ; la barricade tient
##   fenetres-suite : après "fenetres" et relance de l'hôte (ou chez un joueur qui rejoint), l'état
##                  des fenêtres est resté
##   vue-horde, vue-fenetre : captures d'un groupe de morts dans la rue, d'une fenêtre brisée et
##                  d'une fenêtre barricadée vues de l'intérieur
##   savoir       : fabriquer plusieurs fois et faire moins de gestes ; lire un livre à la lumière,
##                  dans le noir, près d'un feu ; frapper, et l'arme s'use moins quand on sait ; la
##                  panique devant des morts, puis le réconfort d'un feu et d'un repas chaud
##   savoir-suite : après "savoir" et relance de l'hôte, ce qu'on a appris et le moral sont restés
##   vue-savoir   : capture de l'encart des savoir-faire et du moral
##   autonomie    : poser et lancer un groupe électrogène, le frigo du bâtiment conserve, panne sèche, gaz ;
##                  bêcher, semer, arroser, laisser passer des jours, récolter ; soupe, viande salée ; pêche,
##                  collet, bûches, pompe à main, poêle (lancer avec --sans-habitants --vie-normale=100000)
##   autonomie-suite : après "autonomie" et relance de l'hôte (ou chez un joueur qui rejoint), tout est resté
##   vue-potager, vue-generateur : captures d'un potager qui pousse, d'une maison éclairée par un groupe
##   mains        : frapper de la main gauche, échanger les mains (touche, glisser), ce qui demande
##                  les deux mains ; la planche va à la porte ou à la fenêtre qu'on regarde ; déclouer
##                  au marteau ; un mort préfère la fenêtre brisée à la porte fermée
##   finitions    : sous l'évier, sous le lit, l'épave, la voiture fermée dont on brise la vitre, le
##                  corps d'un mort, le frigo d'un immeuble ; lampadaires et fenêtres éclairées, la coupure
##   montre, regarde : à deux. L'hôte (montre) porte un sac, une batte, une lampe allumée, fouille un
##                  placard puis boite ; celui qui a rejoint (regarde) vérifie qu'il le voit
##   vue-soir, vue-joueur (hôte) et vue-porteur (celui qui rejoint) : captures d'une rue le soir,
##                  et d'un autre joueur avec son sac et sa lampe
##   physique     : un mort abattu tombe pour de bon, près de la place fixée par l'hôte, et se fouille ;
##                  la table poussée contre la porte, le frigo tiré à deux, le mort qui met plus longtemps
##                  à entrer ; la bouteille lancée qui éclate et attire les morts, l'objet lâché qui tombe
##   physique-suite : après relance (ou chez celui qui rejoint), les meubles sont restés déplacés
##   vue-chute, vue-barrage : captures de morts effondrés contre un mur, d'une porte calée par une armoire
##   foule        : douze morts nés au même point s'écartent (et se confondent si l'on coupe la règle) ;
##                  huit s'entassent devant une porte fermée sans se superposer, et la cognent à
##                  plusieurs ; soixante-dix corps serrés, avec et sans la règle : le coût
##   cuisine      : poser ce qu'on tient sur la table (là où l'on vise, puis à côté), le reprendre, la
##                  table poussée l'emporte ; cuisinière à gaz (marche sans courant, jusqu'à la
##                  bouteille vide) et électrique (seulement avec du courant) ; poêle et pompe
##                  qu'on ne traverse plus et que les chemins contournent
##   cuisine-suite : après un vrai redémarrage de l'hôte : la bouteille de gaz vidée l'est restée ;
##                  chez un joueur qui a rejoint : la cuisinière ne chauffe plus, il pose sur la table,
##                  reprend, pose une planche contre la porte, la cloue et l'arrache
##   serrures     : la nuit, commerces et maisons sont fermés à clé ; la clé de chez soi, le verrou
##                  tourné de l'intérieur, la porte des autres qui résiste, qu'on entame à la batte,
##                  qu'on force au pied-de-biche ; la clé dans la poche d'un habitant ; l'alarme d'un
##                  commerce, que le courant coupé fait taire ; le rideau baissé à l'annonce
##   voiture      : monter, chercher les fils, démarrer, rouler, tourner, l'essence qui baisse, le
##                  bidon, le mur, le mort fauché, le bruit qui attire, l'alarme, descendre ; une
##                  porte fermée à clé et une autre forcée (pour la suite)
##   voiture-suite : après "voiture" et relance de l'hôte (ou chez un joueur qui rejoint) : la voiture
##                  est restée où on l'a laissée, les fils trouvés, les serrures en l'état ; celui
##                  qui rejoint monte, démarre et roule
##   armes        : les armes de la caserne et du poste de police ; tirer, compter ses coups, le clic
##                  à vide, recharger, l'enrayement, la panique qui écarte le tir, le fusil de près,
##                  le bruit qui fait venir les morts de loin
##   survivants   : après la chute, des habitants qui tiennent : l'une mange ce qu'il y a dans ses
##                  meubles et cloue ses fenêtres, un autre sort chercher et rapporte, un troisième
##                  rejoint des voisins, un quatrième meurt de faim ; la lumière du soir attire un
##                  mort ; frapper à une porte, parler, tendre de l'eau (elle rend un objet et dit
##                  une chose vraie), faire signe (elle suit, garde, rentre) ; entrer chez un
##                  méfiant, s'y servir, les coups, le deuil de celle qui reste (--sans-habitants)
##   survivants-suite : après "survivants" et relance de l'hôte (ou chez un joueur qui rejoint) :
##                  planches, tempéraments, confiance, deuil, foyers sont restés ; un corps qui ne
##                  se relève pas pourrit et laisse ce qu'il portait ; on parle, on fait signe
## Les scénarios qui s'appuient sur la logique de l'hôte (tous sauf objets et persistance)
## ne se lancent que chez l'hôte.

const Grid := preload("res://scripts/grid.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Faune := preload("res://scripts/sim/faune.gd")
const Body := preload("res://scripts/sim/body.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Power := preload("res://scripts/sim/power.gd")
const Garden := preload("res://scripts/sim/garden.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const Chute := preload("res://scripts/chute.gd")
const Actor := preload("res://scripts/actor.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")
const M := preload("res://scripts/vitrine/perso_maillage.gd")

var scenario := ""
var screenshot := ""

var _failed := 0
var _radios: Array = []
var _events: Array = []
var _actor_events: Array = []
var _crafts: Array = []
var _death_text := ""
var _notices: Array = []
var _attaques := 0
var _climbs := 0


func _ready() -> void:
	get_tree().create_timer(170.0 if not (scenario.begins_with("vue-") or scenario == "perf") else 1500.0).timeout.connect(_timeout)
	Net.radio.connect(func(text: String, alerte: bool) -> void: _radios.append([text, alerte]))
	Net.world_event.connect(func(what: String, _pos: Vector3, _data: Dictionary) -> void: _events.append(what))
	Net.actor_event.connect(func(id: int, what: String) -> void: _actor_events.append([id, what]))
	Net.crafted.connect(func(ok: bool, rid: String) -> void: _crafts.append([ok, rid]))
	Net.died.connect(func(text: String) -> void: _death_text = text)
	Net.notice.connect(func(text: String) -> void: _notices.append(text))
	Net.climbed.connect(func(_to: Vector3, _seconds: float) -> void: _climbs += 1)
	Net.player_event.connect(func(_peer: int, what: String) -> void:
		if what in ["attaque", "tire"]:    # un coup de feu est annoncé à part, pour son geste
			_attaques += 1)
	await Net.started
	await _wait(1.0)
	print("TEST scenario=%s pseudo=%s joueurs=%d objets=%d personnages=%d" % [scenario, Net.my_name, Net.players.size(), Net.world_items.size(), Net.actors.size()])
	match scenario:
		"objets":
			await _objets()
		"persistance":
			_persistance()
		"combat":
			await _combat()
		"mort":
			await _mort()
		"poursuite":
			await _poursuite()
		"epidemie":
			await _epidemie()
		"corps":
			await _corps()
		"animal":
			await _animal()
		"remede":
			await _remede()
		"foret":
			await _foret()
		"reseau":
			await _reseau()
		"blessures":
			await _blessures()
		"blesse":
			await _blesse()
		"soigneur":
			await _soigneur()
		"vue-sante":
			await _vue_sante()
		"vue-livre":
			await _vue_livre()
		"vue-inventaire":
			await _vue_inventaire()
		"vue-rue":
			await _vue_rue()
		"vue-habitant":
			await _vue_habitant()
		"fouille":
			await _fouille()
		"fouille-suite":
			await _fouille_suite()
		"vue-fouille":
			await _vue_fouille()
		"horde":
			await _horde()
		"fenetres":
			await _fenetres()
		"fenetres-suite":
			await _fenetres_suite()
		"vue-horde":
			await _vue_horde()
		"vue-fenetre":
			await _vue_fenetre()
		"savoir":
			await _savoir()
		"savoir-suite":
			_savoir_suite()
		"vue-savoir":
			await _vue_savoir()
		"autonomie":
			await _autonomie()
		"autonomie-suite":
			await _autonomie_suite()
		"vue-potager":
			await _vue_potager()
		"vue-generateur":
			await _vue_generateur()
		"mains":
			await _mains()
		"finitions":
			await _finitions()
		"montre":
			await _montre()
		"regarde":
			await _regarde()
		"vue-soir":
			await _vue_soir()
		"vue-joueur":
			await _vue_joueur()
		"vue-porteur":
			await _vue_porteur()
		"physique":
			await _physique()
		"physique-suite":
			await _physique_suite()
		"foule":
			await _foule()
		"cuisine":
			await _cuisine()
		"cuisine-suite":
			await _cuisine_suite()
		"serrures":
			await _serrures()
		"voiture":
			await _voiture()
		"voiture-suite":
			await _voiture_suite()
		"armes":
			await _armes()
		"faune":
			await _faune()
		"interactions":
			await _interactions()
		"survivants":
			await _survivants()
		"survivants-suite":
			await _survivants_suite()
		"triches":
			await _triches()
		"lumieres":
			await _lumieres()
		"quotidien":
			await _quotidien()
		"gens":
			await _gens()
		"secours":
			await _secours()
		"confort":
			await _confort()
		"vue-chute":
			await _vue_chute()
		"vue-barrage":
			await _vue_barrage()
		"vue-objets":
			await _vues().vue_objets()
		"vue-equipements":
			await _vues().vue_equipements()
		"vue-scenes":
			await _vues().vue_scenes()
		"vue-mains":
			await _vues().vue_mains()
		"vue-modeles":
			await _vues().vue_modeles()
		"vue-modeles-2":
			await _vues().vue_modeles_2()
		"vue-voiture":
			await _vues().vue_voiture()
		"vue-secours":
			await _vues().vue_secours()
		"vue-lumieres":
			await _vues().vue_lumieres()
		"vue-nuit":
			await _vues().vue_nuit()
		"vue-personnages":
			await _vues().vue_personnages()
		"vue-portraits":
			await _vues().vue_portraits()
		"perf":
			# Mesures de coût (scripts/autotest_perf.gd) : rien n'est vérifié, on lit les chiffres.
			var mesures: RefCounted = (load("res://scripts/autotest_perf.gd") as Script).new()
			mesures.test = self
			await mesures.mesurer()
		_:
			_check("scenario connu", false)
	print("TEST termine : %d echec(s)" % _failed)
	get_tree().quit(_failed)


# --- Scénarios ---

func _objets() -> void:
	_check("sante 100 au depart", Net.health == 100)
	_check("depart dans la maison", not Layout.building_at(_me().global_position).is_empty())
	_check("veste portee au depart", _item("veste").get("slot", "") == "porte")
	_check("fiche du corps recue", Net.status.has("corps") and Net.status.has("effets"))

	_check("pas de sac sur le dos au depart", not Grid.has_backpack(Net.inventory))
	_check("la charge est connue, et nulle les mains vides", float(Net.status["effets"].get("charge", -1.0)) == 0.0)

	# Ramasser : le couteau va en main, le reste dans les poches du pantalon et de la veste.
	_check("couteau ramasse", await _take("couteau"))
	_check("couteau en main", _item("couteau").get("slot", "") == "main")
	_check("arme annoncee aux autres", Net.players[Net.my_id()]["weapon"] == "couteau")
	_check("conserve ramassee", await _take("conserve"))
	_check("conserve dans une poche du pantalon", _item("conserve").get("slot", "") == "poche" and int(_item("conserve")["dans"]) == Grid.PANTALON)
	_check("eau ramassee", await _take("eau"))
	var veste := int(_item("veste")["uid"])
	_check("livre ramasse", await _take("livre"))
	_check("pantalon plein : le livre va dans une poche de la veste", int(_item("livre").get("dans", -9)) == veste)
	_check("pain ramasse", await _take("pain"))
	_check("le pain se glisse debout dans l'autre poche de la veste", int(_item("pain").get("dans", -9)) == veste and _item("pain")["rot"] == true)
	# Sans sac, on ne porte presque rien : deux mains et ses poches.
	_check("casserole ramassee", await _take("casserole"))
	_check("trop grosse pour une poche : la casserole reste dans la main gauche", _item("casserole").get("slot", "") == "main2")
	Net.request_move(int(_item("conserve")["uid"]), "main2", 0, 0, false)
	await _wait(0.3)
	_check("une main ne tient qu'une chose", _item("conserve")["slot"] == "poche")
	var carte := _find("livre")
	await _take("livre")
	_check("ni poche ni main libre : le second livre reste par terre", carte >= 0 and Net.world_items.has(carte))

	# Le sac : il attend par terre, on l'enfile en le ramassant.
	_check("sac d'ecolier ramasse", await _take("sac_ecole"))
	var sac := int(_item("sac_ecole")["uid"])
	_check("sac sur le dos", _item("sac_ecole").get("slot", "") == "porte" and Grid.has_backpack(Net.inventory))
	Net.request_pickup(carte)
	await _wait(0.3)
	_check("avec un sac, le second livre trouve sa place dedans", not Net.world_items.has(carte) and Net.inventory.any(func(it: Dictionary) -> bool: return int(it["uid"]) == carte and int(it.get("dans", -9)) == sac))
	Net.request_drop(carte)
	Net.request_move(int(_item("casserole")["uid"]), "poche", 0, 0, false, sac, 0)
	await _wait(0.3)
	_check("la casserole passe de la main au sac", int(_item("casserole").get("dans", -9)) == sac and _item("casserole")["slot"] == "poche")

	# Ranger d'une poche à l'autre : du pantalon vers le compartiment principal du sac.
	var eau := int(_item("eau")["uid"])
	Net.request_move(eau, "poche", 2, 1, true, sac, 0)
	await _wait(0.3)
	var e := _item("eau")
	_check("eau rangee dans le sac, pivotee, en (2,1)", int(e["dans"]) == sac and int(e["poche"]) == 0 and int(e["x"]) == 2 and int(e["y"]) == 1 and e["rot"] == true)
	var conserve := _item("conserve")
	Net.request_move(eau, "poche", int(conserve["x"]), int(conserve["y"]), false, int(conserve["dans"]), int(conserve["poche"]))
	await _wait(0.3)
	_check("chevauchement refuse", int(_item("eau")["dans"]) == sac and int(_item("eau")["x"]) == 2)
	Net.request_move(eau, "poche", 4, 0, true, sac, 0)
	await _wait(0.3)
	_check("depassement du compartiment refuse", int(_item("eau")["x"]) == 2)
	Net.request_move(eau, "poche", 0, 0, false, sac, 7)
	Net.request_move(eau, "poche", 0, 0, false, 999999, 0)
	Net.request_move(eau, "poche", 0, 0, false, eau, 0)
	await _wait(0.3)
	_check("poche ou contenant qui n'existe pas : refuse", int(_item("eau")["dans"]) == sac and int(_item("eau")["x"]) == 2)
	Net.request_move(int(_item("casserole")["uid"]), "poche", 0, 0, false, Grid.PANTALON, 0)
	await _wait(0.3)
	_check("une casserole ne rentre pas dans une poche de pantalon", int(_item("casserole")["dans"]) == sac)
	Net.request_move(int(_item("pain")["uid"]), "poche", 0, 3, false, sac, 0)
	await _wait(0.3)
	_check("pain range au fond du sac", int(_item("pain")["dans"]) == sac and int(_item("pain")["y"]) == 3)

	# Manger, boire : la quantité baisse.
	Net.request_use(int(_item("pain")["uid"]))
	await _wait(0.3)
	_check("pain entame (1 part restante)", int(_item("pain").get("etat", {}).get("q", 0)) == 1)
	Net.request_use(eau)
	await _wait(0.3)
	_check("une gorgee bue (3 restantes)", int(_item("eau")["etat"]["q"]) == 3)
	Net.request_use(int(_item("conserve")["uid"]))
	await _wait(0.3)
	_check("une conserve fermee ne se mange pas", not _item("conserve").is_empty())

	# Vêtements : la veste part avec ce qu'elle a dans les poches.
	Net.request_use(veste)
	await _wait(0.3)
	_check("veste retiree, poches pleines : elle passe dans la main gauche", _item("veste")["slot"] == "main2")
	_check("le livre est toujours dans sa poche", int(_item("livre")["dans"]) == veste)
	Net.request_move(veste, "poche", 0, 0, false, sac, 0)
	await _wait(0.3)
	_check("une veste aux poches pleines ne se range pas dans le sac", _item("veste")["slot"] == "main2")
	Net.request_use(veste)
	await _wait(0.3)
	_check("veste remise", _item("veste")["slot"] == "porte")

	# Poser le sac : il tombe avec ce qu'il contient, et se reprend tel quel.
	var avant := Net.inventory.size()
	Net.request_drop(sac)
	await _wait(0.4)
	_check("sac pose au sol", _item("sac_ecole").is_empty() and Net.world_items.has(sac))
	var contenu: Array = Net.world_items.get(sac, {}).get("etat", {}).get("contenu", [])
	_check("il a emporte la casserole, l'eau et le pain (%d objets)" % contenu.size(), contenu.size() == 3 and _item("eau").is_empty() and _item("pain").is_empty())
	_check("la conserve, dans le pantalon, est restee", not _item("conserve").is_empty())
	_check("ce qu'il contient n'est pas eparpille au sol", not Net.world_items.has(eau))
	Net.request_move(int(_item("conserve")["uid"]), "poche", 0, 0, false, sac, 0)
	await _wait(0.3)
	_check("on ne range rien dans un sac pose", int(_item("conserve")["dans"]) == Grid.PANTALON)
	Net.request_pickup(sac)
	await _wait(0.4)
	e = _item("eau")
	_check("sac repris, sur le dos", _item("sac_ecole").get("slot", "") == "porte" and Net.inventory.size() == avant)
	_check("l'eau est revenue a sa place, entamee comme avant", not e.is_empty() and int(e["dans"]) == sac and int(e["x"]) == 2 and int(e["y"]) == 1 and e["rot"] == true and int(e["etat"]["q"]) == 3)
	_check("le sac repris ne garde pas de double de son contenu", not _item("sac_ecole")["etat"].has("contenu"))

	# Inventaire à la souris : mêmes gestes qu'un joueur.
	var ui: Control = Net.world.hud.inventory
	ui.open()
	_check("inventaire ouvert", ui.visible)
	var c := _item("conserve")
	ui.press_left(ui.cell_center(int(c["dans"]), int(c["poche"]), int(c["x"]), int(c["y"])))
	ui.release_left(ui.cell_center(sac, 0, 3, 3))
	await _wait(0.3)
	c = _item("conserve")
	_check("souris : conserve glissee du pantalon au sac, en (3,3)", int(c["dans"]) == sac and int(c["x"]) == 3 and int(c["y"]) == 3)
	ui.press_left(ui.cell_center(sac, 0, 3, 3))
	ui.release_left(ui.cell_center(sac, 1, 1, 0))
	await _wait(0.3)
	c = _item("conserve")
	_check("souris : puis dans la poche avant du sac", int(c["dans"]) == sac and int(c["poche"]) == 1 and int(c["x"]) == 1)
	ui.press_left(ui.cell_center(sac, 1, 1, 0))
	ui.release_left(ui.slot_center("main2"))
	await _wait(0.3)
	_check("souris : conserve glissee dans la main gauche", _item("conserve")["slot"] == "main2")
	ui.press_right(ui.slot_center("main2"))
	_check("souris : menu du clic droit", ui._menu.size() >= 2)
	ui.press_left(Vector2(5, 5))
	ui._run("stow", _item("conserve"))
	await _wait(0.3)
	_check("« Ranger » la remet dans une poche", _item("conserve")["slot"] == "poche")
	_check("le poids se dit en mots dans l'infobulle", ui._label_of(_item("conserve")).contains("léger") and not ui._label_of(_item("conserve")).contains("kg"))

	# Lire.
	ui._run("read", _item("livre"))
	_check("livre ouvert", ui._book != "")
	ui.press_left(Vector2(5, 5))
	_check("livre referme", ui._book == "")

	# Fabriquer : un geste qui ne mène à rien, puis le bon.
	ui.put_on_bench(int(_item("conserve")["uid"]))
	ui.put_on_bench(int(_item("couteau")["uid"]))
	_check("2 objets sur l'etabli", ui.bench.size() == 2)
	await _strokes(ui, "tailler", 6)
	_check("un mauvais geste ne fabrique rien", _item("conserve_ouverte").is_empty() and _crafts.is_empty())
	await _strokes(ui, "frapper", 8)
	await _wait(0.5)
	_check("conserve ouverte au couteau, a coups secs", not _item("conserve_ouverte").is_empty() and _item("conserve").is_empty())
	_check("le couteau est toujours la", not _item("couteau").is_empty())
	_check("l'hote a confirme la fabrication", _crafts.size() == 1 and _crafts[0][0] == true)
	ui.close()

	# Jeter.
	var pain := int(_item("pain")["uid"])
	Net.request_drop(pain)
	await _wait(0.4)
	_check("pain jete au sol", _item("pain").is_empty() and Net.world_items.has(pain))
	_check("le pain au sol garde son etat", int(Net.world_items[pain].get("etat", {}).get("q", 0)) == 1)

	# Porte : la fermer, la rouvrir.
	var porte: Dictionary = Net.doors[Layout.PLAYER_HOME]
	_check("la porte de la maison est ouverte au depart", porte["open"] == true)
	_goto(Layout.doorstep(Layout.building(Layout.PLAYER_HOME), -1.2))
	await _wait(0.3)
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.4)
	_check("porte fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	_check("la porte fermee bloque le regard", not Net.world.line_clear(Vector3(0, 1.5, -5.0), Vector3(0, 1.5, -7.0)))
	_goto(Layout.player_spawn(1) + Vector3(0.5, 0, 0.5))
	await _wait(1.5)


func _persistance() -> void:
	_check("conserve ouverte toujours la", _item("conserve_ouverte").get("slot", "") == "poche")
	var sac := _item("sac_ecole")
	_check("sac toujours sur le dos", sac.get("slot", "") == "porte")
	_check("eau toujours dans le sac, a sa place", not sac.is_empty() and int(_item("eau").get("dans", -9)) == int(sac["uid"]) and int(_item("eau")["x"]) == 2 and _item("eau")["rot"] == true)
	_check("casserole toujours dans le sac", not sac.is_empty() and int(_item("casserole").get("dans", -9)) == int(sac["uid"]))
	_check("livre toujours dans la poche de la veste", int(_item("livre").get("dans", -9)) == int(_item("veste").get("uid", -8)))
	_check("couteau toujours en main", _item("couteau").get("slot", "") == "main")
	_check("eau toujours entamee", int(_item("eau").get("etat", {}).get("q", 0)) == 3)
	_check("veste toujours portee", _item("veste").get("slot", "") == "porte")
	_check("porte toujours fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	var prevu := Layout.player_spawn(1) + Vector3(0.5, 0, 0.5)
	var p := _me().global_position
	_check("revenu la ou il etait", Vector2(p.x - prevu.x, p.z - prevu.z).length() < 1.0)
	var pain := false
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "pain":
			pain = true
	_check("pain toujours au sol", pain)


func _combat() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	_check("monde vide pour ce test", pop.actors.is_empty())
	_check("grilles de deplacement (%d zones)" % Net.world._grids.size(), Net.world._grids.size() == Layout.ZONES.size())
	var chemin: PackedVector3Array = Net.world.find_path(Vector3(0, 0, 0), Layout.standing_spot(Layout.building(1), 0))
	_check("un trajet de la rue a l'interieur d'une maison (%d points)" % chemin.size(), chemin.size() >= 2)
	_check("batte ramassee", await _take("batte"))
	_goto(Vector3(0, 0.2, 0))
	# Un mort déjà vieux : il marche, il ne court plus.
	var z: Dictionary = pop.spawn_zombie(Vector3(10, 0, 0), 80.0 * Clock.HOUR)
	await _wait(1.0)
	_check("le zombie a pris corps", Net.world.actor_node(int(z["id"])) != null)
	# Il ne regarde pas forcément par ici : un bruit, pour qu'il vienne.
	Net.server.noise(_me().global_position, 20.0)
	var kill := await _fight(int(z["id"]), 40.0)
	_check("zombie tue a la batte", kill)
	_check("son corps reste a terre", pop.actors.has(int(z["id"])) and z["mode"] == "dead")
	_check("annonce de sa mort", _actor_events.has([int(z["id"]), "meurt"]))
	var sur_soi: Dictionary = Net.server.players[Net.my_name]["corps"]
	_check("on ne sort pas propre d'un combat a la batte (du sang sur soi)", float(sur_soi.get("souille", 0.0)) >= Hygiene.SANG_TUE)
	# --- Agrippé : tenu, on n'avance plus guère ; sans rien faire, il mord ; repoussé, il lâche ---
	var srv: Node = Net.server
	_goto(Vector3(0, 0.2, 20))
	var a: Dictionary = pop.spawn_zombie(Vector3(1.0, 0, 20), 80.0 * Clock.HOUR)
	await _wait(0.6)
	var corps: Dictionary = srv.players[Net.my_name]["corps"]
	srv.players[Net.my_name]["hp"] = 100.0
	_check("il agrippe", srv.prises.grab(1, int(a["id"])))
	await _wait(0.3)
	_check("tenu, on n'avance presque plus", srv.prises.held(1) and float(Net.status.get("effets", {}).get("vitesse", 1.0)) < 0.5)
	var plaies := (corps.get("plaies", []) as Array).size()
	await _wait(1.8)
	_check("personne ne le repousse : il mord", (corps.get("plaies", []) as Array).size() > plaies or float(srv.players[Net.my_name]["hp"]) < 100.0)
	srv.prises.grab(1, int(a["id"]))
	var lache := false
	for essai in 10:
		_aim((a["pos"] as Vector3) + Vector3(0, 1.2, 0))
		await get_tree().physics_frame
		Net.request("shove")
		await _wait(0.2)
		if not srv.prises.held(1):
			lache = true
			break
		await _wait(0.8)
	_check("repousse, il lache prise", lache)
	await _wait(0.6)
	var recul := Vector2(a["pos"].x - _me().global_position.x, a["pos"].z - _me().global_position.z).length()
	_check("... et il recule ou tombe (%.1f m, %s)" % [recul, a["mode"]], recul > 1.3 or a["mode"] == "down")
	pop.hurt_zombie(int(a["id"]), 100000.0)


func _mort() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var server: Node = Net.server
	_check("couteau ramasse", await _take("couteau"))
	_check("eau ramassee", await _take("eau"))
	_check("conserve ramassee", await _take("conserve"))
	_check("sac ramasse", await _take("sac_ecole"))
	var sac := int(_item("sac_ecole")["uid"])
	var eau := int(_item("eau")["uid"])
	var conserve := int(_item("conserve")["uid"])
	var couteau := int(_item("couteau")["uid"])
	Net.request_move(eau, "poche", 0, 0, false, sac, 0)
	await _wait(0.3)
	_check("eau dans le sac", int(_item("eau")["dans"]) == sac)
	Net.request_move(conserve, "poche", 0, 0, false, Grid.PANTALON, 1)
	Net.request_move(couteau, "main", 0, 0, false)
	await _wait(0.3)
	_check("la conserve dans le pantalon, le couteau en main", _item("conserve")["slot"] == "poche" and int(_item("conserve")["dans"]) == Grid.PANTALON and _item("couteau")["slot"] == "main")
	_goto(Vector3(0, 0.2, 0))
	# Le mal des morts l'a déjà pris : ce corps-là se relèvera, quoi qu'il arrive pendant le combat.
	server.players[Net.my_name]["corps"]["infection"] = 5.0
	var z: Dictionary = pop.spawn_zombie(Vector3(6, 0, 0), 0.0)
	var t := 0.0
	while Net.health > 0 and t < 60.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 25 == 5:
			Net.server.noise(_me().global_position, 20.0)    # qu'il vienne, même s'il regardait ailleurs
	_check("tue par le zombie", Net.health <= 0)
	var la := _me().global_position
	await _wait(0.5)
	_check("annonce de la mort a tous", Net.players[Net.my_id()]["dead"] == true)
	_check("une cause est donnee", _death_text != "")
	_check("inventaire vide", Net.inventory.is_empty())
	_check("le couteau lui a echappe des mains", Net.world_items.has(couteau) and (Net.world_items[couteau]["pos"] as Vector3).distance_to(la) < 3.0)
	_check("ni le sac ni la conserve ne sont au sol", not Net.world_items.has(sac) and not Net.world_items.has(conserve) and not Net.world_items.has(eau))
	var corps := {}
	for id in pop.actors:
		if pop.actors[id].get("nom", "") == Net.my_name:
			corps = pop.actors[id]
	_check("le corps du joueur reste la", not corps.is_empty() and corps["mode"] == "dead")
	_check("atteint par le mal des morts, il se relevera", not corps.is_empty() and float(corps["leve"]) > 0.0)
	pop.hurt_zombie(int(z["id"]), 1000.0)
	Net.request_respawn()
	await _wait(0.6)
	_check("revenu en vie", Net.health == 100 and Net.players[Net.my_id()]["dead"] == false)
	_check("arrive par le bout de la rue", absf(_me().global_position.x) > 45.0)
	if corps.is_empty():
		return
	# Le nouveau venu fouille l'ancien corps : tout ce qu'il portait est resté sur lui.
	var cle := Layout.CORPS + int(corps["id"])
	var gisant: Vector3 = corps["pos"]
	var sur_lui := await _ouvrir_la(cle, Vector3(gisant.x - 0.9, 0.2, gisant.z))
	_check("le corps d'un joueur se fouille", int(Net.store.get("key", -1)) == cle and Net.store.get("genre", "") == "depouille")
	var e_sac := _stored("sac_ecole")
	var dans_le_sac: Array = e_sac.get("etat", {}).get("contenu", [])
	_check("il a encore son sac, l'eau dedans", dans_le_sac.size() == 1 and int(dans_le_sac[0]["uid"]) == eau)
	_check("et la conserve dans sa poche (%d objets sur lui)" % sur_lui.size(), int(_stored("conserve").get("uid", -1)) == conserve and int(_stored("conserve").get("poche", -1)) == 1)
	Net.request("store_take", [sac, "auto", 0, 0, false, Grid.PANTALON, 0])
	await _wait(0.5)
	_check("on reprend le sac avec ce qu'il contient", _item("sac_ecole").get("slot", "") == "porte" and int(_item("eau").get("dans", -1)) == sac)
	await _fermer()
	corps["leve"] = 2.0
	await _wait(1.5)
	_check("l'ancien corps s'est releve", corps["kind"] == "zombie" and corps["mode"] != "dead")
	_check("annonce : il se releve", _actor_events.has([int(corps["id"]), "releve"]))
	Net.request("open_store", [cle])
	await _wait(0.4)
	_check("debout, il ne se fouille plus", int(Net.store.get("key", -1)) != cle)
	pop.hurt_zombie(int(corps["id"]), 1000.0)
	await _wait(0.3)

	# Seconde mort, sans morsure : vidé de son sang. Le corps reste, se fouille, et ne se relève pas.
	_goto(Vector3(3.0, 0.2, 4.0))
	await _wait(0.3)
	var moi: Dictionary = server.players[Net.my_name]
	# « Sans morsure » : l'ancien corps, relevé tout près, a pu mordre ou griffer avant d'être abattu
	# (une fois sur quelques dizaines) ; on efface ce qu'il aurait laissé, sinon ce corps-ci se relève.
	(moi["corps"]["expo"] as Array).clear()
	moi["corps"]["infection"] = -1.0
	Wounds.add(moi["corps"], "cou", "laceration", 1.0, moi["profil"])
	moi["hp"] = 0.4
	server.time_factor = 240.0
	_death_text = ""
	var mort := await _jusqua(func() -> bool: return Net.health <= 0, 20.0)
	server.time_factor = 1.0
	await _wait(0.5)
	_check("mort d'hemorragie (« %s »)" % _death_text, mort and _death_text == Body.death_text("hemorragie"))
	var second := {}
	for id in pop.actors:
		if pop.actors[id].get("nom", "") == Net.my_name and int(id) != int(corps["id"]):
			second = pop.actors[id]
	_check("il laisse un corps, lui aussi", not second.is_empty() and second["mode"] == "dead" and second.get("joueur", false))
	_check("sans le mal des morts, ce corps ne se relevera pas", not second.is_empty() and float(second["leve"]) <= 0.0)
	_check("l'annonce de sa mort est arrivee", _actor_events.has([int(second.get("id", -1)), "meurt"]))
	Net.request_respawn()
	await _wait(0.6)
	if second.is_empty():
		return
	var cle2 := Layout.CORPS + int(second["id"])
	var ou: Vector3 = second["pos"]
	await _ouvrir_la(cle2, Vector3(ou.x - 0.9, 0.2, ou.z))
	_check("le sac repris est sur le second corps, l'eau toujours dedans", int(_stored("sac_ecole").get("uid", -1)) == sac and (_stored("sac_ecole").get("etat", {}).get("contenu", []) as Array).size() == 1)
	await _fermer()
	server.time_factor = 240.0
	await _wait(1.5)
	server.time_factor = 1.0
	_check("des heures plus tard, il git toujours", second["kind"] == "civil" and second["mode"] == "dead")
	server.save()
	_check("la sauvegarde garde ce que le corps porte", (server.stores.get(cle2, []) as Array).size() >= 1)

	# Le premier corps, relevé puis abattu, finit par pourrir : ce qu'il portait encore reste par terre.
	var premier := int(corps["id"])
	_check("le premier corps, abattu, porte encore la conserve", (server.stores.get(cle, []) as Array).any(func(e: Dictionary) -> bool: return int(e["uid"]) == conserve))
	corps["pourrit"] = 30.0
	server.time_factor = 240.0
	var parti := await _jusqua(func() -> bool: return not pop.actors.has(premier), 15.0)
	server.time_factor = 1.0
	await _wait(0.4)
	_check("il a fini par disparaitre", parti)
	_check("ce qu'il portait est reste par terre, la ou il gisait", Net.world_items.has(conserve) and (Net.world_items[conserve]["pos"] as Vector3).distance_to(corps["pos"]) < 2.0)
	_check("et l'hote ne garde plus rien pour lui", not server.stores.has(cle))


func _poursuite() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var home := Layout.building(Layout.PLAYER_HOME)
	_goto(Layout.standing_spot(home, 1) + Vector3(0, 0.2, 0))
	Net.server.set_door(Layout.PLAYER_HOME, false)
	await _wait(0.3)
	_check("porte fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	# Les murs étouffent : à vingt mètres, il n'entend ce bruit que la porte ouverte.
	var sourd: Dictionary = pop.spawn_zombie(_me().global_position * Vector3(1, 0, 1) + Vector3(0, 0, -20.0 * signf((home["c"] as Vector3).z)), 0.0)
	sourd["ouie"] = 1.0
	await _wait(0.8)
	var n_sourd: Node = Net.world.actor_node(int(sourd["id"]))
	n_sourd.set_physics_process(false)
	n_sourd._alert = 0.0
	Net.server.noise(_me().global_position, 30.0)
	var etouffe: bool = n_sourd._alert < 0.5
	Net.server.set_door(Layout.PLAYER_HOME, true)
	Net.server.noise(_me().global_position, 30.0)
	_check("les murs etouffent un bruit ; la porte ouverte le laisse sortir", etouffe and n_sourd._alert >= 1.0)
	Net.server.set_door(Layout.PLAYER_HOME, false)
	pop.actors.erase(int(sourd["id"]))
	await _wait(0.3)
	var z: Dictionary = pop.spawn_zombie(Layout.doorstep(home, 6.0), 0.0)
	await _wait(1.0)
	# Un bruit dans la maison : il vient, et trouve porte close.
	Net.server.noise(_me().global_position, 30.0)
	var t := 0.0
	while float(Net.doors[Layout.PLAYER_HOME]["hp"]) >= 160.0 and t < 25.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 10 == 0:
			Net.server.noise(_me().global_position, 30.0)
	_check("il cogne contre la porte (%.0f s)" % t, float(Net.doors[Layout.PLAYER_HOME]["hp"]) < 160.0)
	while float(Net.doors[Layout.PLAYER_HOME]["hp"]) > 0.0 and t < 60.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 10 == 0:
			Net.server.noise(_me().global_position, 30.0)
	_check("la porte cede (%.0f s)" % t, float(Net.doors[Layout.PLAYER_HOME]["hp"]) <= 0.0)
	var hp := Net.health
	while Net.health >= hp and t < 90.0:
		await _wait(0.2)
		t += 0.2
	_check("il entre et frappe (%.0f s)" % t, Net.health < hp)


func _epidemie() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var civils: int = pop.alive_count("civil")
	_check("des habitants partout (%d)" % civils, civils > 80)
	_check("aucun zombie avant l'annonce", pop.alive_count("zombie") == 0)
	_check("phase normale au depart", Net.phase == "normal")
	var malades := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["sante"] != "sain":
			malades += 1
	_check("des habitants deja contamines par l'eau (%d)" % malades, malades >= 10)
	_check("eau et courant", Net.flags["eau"] and Net.flags["courant"])
	_check("des habitants ont pris corps pres du joueur", Net.world.actor_nodes("civil").size() >= 3)
	_check("l'epicerie vend", _shop_item() >= 0)
	# Acheter : l'argent baisse.
	var argent := int(Net.status.get("argent", 0))
	var article := _shop_item()
	if article >= 0:
		var ici := _me().global_position
		_goto((Net.world_items[article]["pos"] as Vector3) + Vector3(0, 0, 1.0))
		await _wait(0.2)
		Net.request_pickup(article)
		await _wait(0.3)
		_check("achat a l'epicerie : l'argent baisse", int(Net.status.get("argent", 0)) < argent)
		_goto(ici)
	# On laisse filer le temps jusqu'à l'annonce.
	Net.server.time_factor = 60.0
	var t := 0.0
	while Net.phase == "normal" and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("l'annonce tombe (%s)" % Clock.text(Net.time), Net.phase == "annonce")
	var alerte := false
	for r: Array in _radios:
		if r[1]:
			alerte = true
	_check("la sirene et l'alerte sont recues", alerte)
	_check("des bulletins de radio avant l'annonce (%d)" % _radios.size(), _radios.size() >= 1)
	t = 0.0
	while pop.alive_count("zombie") == 0 and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("les premiers morts se relevent (%s)" % Clock.text(Net.time), pop.alive_count("zombie") > 0)
	t = 0.0
	while Net.phase == "annonce" and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("le bombardement commence (%s)" % Clock.text(Net.time), Net.phase == "bombardement")
	_check("l'armee et les secours ont laisse leurs postes", Net.flags.get("autorites", false) and Net.world._autorites != null and Net.world._autorites.get_child_count() >= 7)
	var restants: int = pop.alive_count("civil")
	_check("la population a fondu (%d -> %d)" % [civils, restants], restants < civils)
	_check("des gens ont fui", _actor_events.any(func(e: Array) -> bool: return e[1] == "parti"))
	Net.server.time_factor = 20.0
	t = 0.0
	while Net.phase == "bombardement" and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("la survie commence (%s)" % Clock.text(Net.time), Net.phase == "survie")
	_check("des bombes sont tombees", _events.has("explosion"))
	_check("des batiments sont en ruine (%d)" % Net.ruins.size(), Net.ruins.size() >= 1)
	_check("plus d'eau ni de courant", not Net.flags["eau"] and not Net.flags["courant"])
	_check("des zombies (%d)" % pop.alive_count("zombie"), pop.alive_count("zombie") >= 5)
	Net.server.time_factor = 1.0


func _corps() -> void:
	if not _host_only():
		return
	var corps: Dictionary = Net.server.players[Net.my_name]["corps"]
	var soif: float = corps["soif"]
	Net.server.time_factor = 60.0
	await _wait(4.0)
	Net.server.time_factor = 1.0
	_check("la soif vient (%.0f -> %.0f)" % [soif, float(corps["soif"])], float(corps["soif"]) < soif - 3.0)
	_check("la faim vient", float(corps["faim"]) < 99.0)
	_check("la fatigue vient", float(corps["fatigue"]) > 1.0)
	# Le robinet.
	var home := Layout.building(Layout.PLAYER_HOME)
	var evier := Vector3.ZERO
	var lit := Vector3.ZERO
	for f: Dictionary in Layout.furniture(home):
		if f["type"] == "evier":
			evier = f["pos"]
		elif f["type"] == "lit":
			lit = f["pos"]
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.3)
	_check("viser l'evier", (await _aim(evier)).get("type", "") == "evier")
	soif = corps["soif"]
	Net.request("tap", [-1])
	await _wait(0.3)
	_check("boire au robinet", float(corps["soif"]) > soif)
	_check("eau ramassee", await _take("eau"))
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.2)
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.3)
	Net.request("tap", [int(_item("eau")["uid"])])
	await _wait(0.3)
	var e := _item("eau")
	_check("bouteille remplie au robinet : pleine, mais plus sure", int(e["etat"]["q"]) == 4 and e["etat"]["eau"] == "robinet")
	# Viser la porte depuis l'intérieur, puis un objet posé.
	var seuil := Layout.doorstep(home, -1.2)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.3)
	if Net.doors[Layout.PLAYER_HOME]["open"]:
		Net.request("toggle_door", [Layout.PLAYER_HOME])
		await _wait(0.8)
	var vu: Dictionary = await _aim(Layout.doorstep(home, 0.0) + Vector3(0.2, 1.1, 0))
	_check("viser la porte (%s)" % [vu], vu.get("kind", "") == "door" and int(vu.get("id", -1)) == Layout.PLAYER_HOME)
	var pain := _find("pomme")    # la pomme, sur la table : le pain est rangé dans le placard
	if pain >= 0:
		var ou: Vector3 = Net.world_items[pain]["pos"]
		_goto(Vector3(ou.x, 0.2, ou.z + 1.0))
		await _wait(0.3)
		vu = await _aim(ou + Vector3(0, 0.03, 0))
		_check("viser un objet pose (%s)" % [vu], vu.get("kind", "") == "item")
	# Un feu à l'abri : deux planches et des allumettes, en frottant. Une seule planche ne suffit pas.
	var moi: Dictionary = Net.server.players[Net.my_name]
	for type: String in ["planche", "planche", "allumettes"]:
		Net.server._give(moi, type, {}, 1)
	Net.server._send_status(1)
	await _wait(0.2)
	var planches := []
	for it: Dictionary in Net.inventory:
		if it["type"] == "planche":
			planches.append(int(it["uid"]))
	var allum := int(_item("allumettes")["uid"])
	Net.request("craft", [[planches[0], allum], "frotter"])
	await _wait(0.3)
	_check("une seule planche ne fait pas un feu", _find("feu") < 0)
	Net.request("craft", [[planches[0], planches[1], allum], "frotter"])
	await _wait(0.4)
	_check("deux planches et des allumettes : le feu prend", _find("feu") >= 0)
	_check("les deux planches y sont passees", _item("planche").is_empty())
	_check("une allumette de moins", int(_item("allumettes")["etat"]["q"]) == 7)
	# Le poids : un sac militaire chargé à bloc ralentit et coupe le souffle, sans arrêter net.
	var leger: Dictionary = (Net.status["effets"] as Dictionary).duplicate()
	Net.server._give(moi, "sac_militaire", {}, 1)
	for type: String in ["essence", "essence", "essence", "essence", "casserole_eau", "croquettes"]:
		Net.server._give(moi, type, {}, 1)
	Net.server._send_status(1)
	await _wait(0.2)
	var lourd: Dictionary = Net.status["effets"]
	_check("sac militaire sur le dos, charge dedans", Grid.has_backpack(Net.inventory) and int(_item("essence").get("dans", -9)) == int(_item("sac_militaire")["uid"]))
	# Ce qui ne se porte qu'à deux mains n'entre dans aucun sac : ni la centrifugeuse, ni le groupe.
	_check("une centrifugeuse ne tient dans aucun sac, un groupe electrogene non plus", Grid.find_spot(Net.inventory, "centrifugeuse").is_empty() and Grid.find_spot(Net.inventory, "groupe").is_empty() and not Grid.find_spot(Net.inventory, "conserve").is_empty())
	_check("charge sentie (%.2f pour %.0f kg)" % [float(lourd["charge"]), Grid.carried_weight(Net.inventory)], float(lourd["charge"]) > 0.3 and float(leger["charge"]) < 0.1)
	_check("on ralentit, sans s'arreter (%.2f -> %.2f)" % [float(leger["vitesse"]), float(lourd["vitesse"])], float(lourd["vitesse"]) < float(leger["vitesse"]) - 0.1 and float(lourd["vitesse"]) > 0.3)
	_check("le souffle baisse (%.2f -> %.2f)" % [float(leger["endurance"]), float(lourd["endurance"])], float(lourd["endurance"]) < float(leger["endurance"]) * 0.8)
	_check("le HUD le dit en mots, sans chiffre", Net.world.hud._state.text.contains("sac") or Net.world.hud._state.text.contains("charge") or Net.world.hud._state.text.contains("poids"))
	Net.request_drop(int(_item("sac_militaire")["uid"]))
	await _wait(0.3)
	_check("sac pose : la charge retombe (%.2f)" % float(Net.status["effets"]["charge"]), float(Net.status["effets"]["charge"]) < float(lourd["charge"]) * 0.5 and _item("essence").is_empty())
	# Dormir : il faut avoir sommeil, et le temps file.
	corps["fatigue"] = 10.0
	Net.request("sleep", [true])
	await _wait(0.3)
	_check("repose, on ne s'endort pas", Net.status.get("dort", false) == false and _noticed("sommeil"))
	corps["fatigue"] = 60.0
	Net.request("sleep", [true])
	await _wait(0.3)
	_check("epuise, on s'allonge par terre", Net.status.get("dort", false) == true and Net.server._body_context(1, moi)["couche"] in ["sol", "dehors"])
	Net.request("sleep", [false])
	await _wait(0.2)
	_goto(Vector3(lit.x - 1.0, 0.2, lit.z))
	await _wait(0.3)
	Net.request("sleep", [true])
	await _wait(0.3)
	_check("endormi dans le lit", Net.status.get("dort", false) == true)
	var avant := Net.time
	corps["fatigue"] = 60.0
	await _wait(3.0)
	_check("le temps file pendant le sommeil (%.0f min en 3 s)" % ((Net.time - avant) / 60.0), Net.time - avant > 3.0 * Clock.SCALE * 6.0)
	_check("la fatigue baisse en dormant", float(corps["fatigue"]) < 60.0)
	corps["fatigue"] = 1.0
	corps["intox"] = 0.0
	corps["rhume"] = 0.0
	corps["infection"] = -1.0
	moi["hp"] = 90.0
	_check("repose, on se reveille seul", await _jusqua(func() -> bool: return not Net.status.get("dort", false), 4.0))
	corps["fatigue"] = 60.0
	Net.request("sleep", [true])
	await _wait(0.3)
	Net.server._bulletin("ALERTE : essai")
	_check("la sirene reveille", not moi["dort"])
	Net.request("sleep", [true])
	await _wait(0.3)
	Net.server.noise(_me().global_position, 12.0)
	await _wait(0.3)
	_check("un bruit reveille", Net.status.get("dort", false) == false)
	# Morsure : infection, puis désinfection à temps.
	Net.server.rng.seed = 3
	var mordu := false
	for i in 20:
		Net.server.zombie_hits(1, 1.0)
		if not (corps["expo"] as Array).is_empty():
			mordu = true
			break
	_check("les mots d'etat signalent quelque chose", Net.world.hud._state.text != "" or mordu)
	_check("le sang coule apres les coups", Body.bleeding(corps) > 0.0)
	Net.server._give(Net.server.players[Net.my_name], "bandage", {}, 1)
	Net.server._send_status(1)
	await _wait(0.2)
	Net.request_use(int(_item("bandage")["uid"]))
	await _wait(0.3)
	_check("le bandage arrete ou ralentit le saignement", _item("bandage").is_empty())
	await _toilette(evier)


## Se laver : le sang et la crasse sur soi et sur le linge, dits en mots ; la bouteille, le
## robinet tant qu'il coule, le savon.
func _toilette(evier: Vector3) -> void:
	var server: Node = Net.server
	var moi: Dictionary = server.players[Net.my_name]
	var corps: Dictionary = moi["corps"]
	Net.world.hud.inventory.close()
	_donner("pull")
	await _wait(0.2)
	Net.request_move(int(_item("pull")["uid"]), "porte", 0, 0, false)
	await _wait(0.3)
	_check("un pull sur le dos", _item("pull").get("slot", "") == "porte")
	var propre := Hygiene.infection_factor(corps)
	Hygiene.stain(corps, moi["items"], 0.9)
	corps["crasse"] = 0.6
	server._send_status(1)
	await _wait(0.6)
	var etat: String = Net.world.hud._state.text
	_check("couvert de sang : l'ecran le dit, en mots", etat.contains("couvert de sang") and etat.contains("Tes vêtements"))
	_check("le pull porte la tache (« %s »)" % Items.label("pull", _item("pull")["etat"]), Items.label("pull", _item("pull")["etat"]).contains("sang"))
	_check("une plaie s'infecterait plus souvent (%.1f fois)" % (Hygiene.infection_factor(corps) / propre), Hygiene.infection_factor(corps) > propre * 2.0)
	_check("et le moral en prend un coup", int(server._mood_context(1, moi)["sale"]) == 2)
	# Loin de l'eau, avec la bouteille : on se rince, le linge reste taché.
	var seuil := Layout.doorstep(Layout.building(Layout.PLAYER_HOME), -1.2)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.3)
	var gorgees := Items.quantity("eau", _item("eau")["etat"])
	var linge := float(_item("pull")["etat"]["souille"])
	_notices.clear()
	Net.request("wash")
	await _wait(0.3)
	_check("a la bouteille : deux gorgees y passent, on se rince", Items.quantity("eau", _item("eau")["etat"]) == gorgees - Provisions.TOILETTE_GORGEES and float(corps["souille"]) < 0.5 and _noticed("Tu te rinces"))
	_check("le pull, lui, reste tache", is_equal_approx(float(_item("pull")["etat"]["souille"]), linge))
	# À l'évier : F remplit d'abord la bouteille ; plus rien à remplir, F lave, linge compris.
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.3)
	var vise := await _aim(evier)
	_check("l'ecran propose de s'y laver", (Net.world.hud._prompt.text as String).contains("se laver"))
	Hygiene.stain(corps, moi["items"], 0.5)
	_me()._interact(vise, true)
	await _wait(0.3)
	_check("F : la bouteille d'abord", Items.quantity("eau", _item("eau")["etat"]) == int(Items.TYPES["eau"]["q"]))
	var avant := float(corps["souille"])
	corps["mouille"] = 0.0
	_me()._interact(vise, true)
	await _wait(0.3)
	_check("F encore : on se rince au robinet, le linge avec, et l'on en sort mouille", float(corps["souille"]) < avant * 0.6 and float(_item("pull")["etat"].get("souille", 0.0)) < linge and float(corps["mouille"]) >= Hygiene.TREMPE)
	_check("la bouteille est restee pleine", Items.quantity("eau", _item("eau")["etat"]) == int(Items.TYPES["eau"]["q"]))
	# Avec du savon : propre pour de bon.
	_donner("savon")
	await _wait(0.2)
	corps["peine"] = 40.0
	Hygiene.stain(corps, moi["items"], 0.6)
	_notices.clear()
	_me()._interact(vise, true)
	await _wait(0.6)
	_check("au savon : plus rien sur la peau ni sur le pull", float(corps["souille"]) < 0.02 and float(corps["crasse"]) < 0.02 and float(_item("pull")["etat"].get("souille", 0.0)) < 0.02 and _noticed("Tu te laves"))
	_check("le savon s'use, et ca fait du bien", Items.quantity("savon", _item("savon")["etat"]) == int(Items.TYPES["savon"]["q"]) - 1 and float(corps["peine"]) < 40.0 - Mood.TOILETTE + 1.0)
	_check("l'ecran ne parle plus de sang", not (Net.world.hud._state.text as String).contains("sang sur") and not (Net.world.hud._state.text as String).contains("couvert de sang"))
	_check("le risque est revenu a ce qu'il etait", is_equal_approx(Hygiene.infection_factor(corps), 1.0) and int(server._mood_context(1, moi)["sale"]) == 0)
	# L'eau coupée : le robinet ne lave plus ; reste la bouteille, puis plus rien.
	server.flags["eau"] = false
	Hygiene.stain(corps, moi["items"], 0.6)
	Net.request("wash")
	await _wait(0.3)
	_check("eau coupee : c'est la bouteille qui y passe, et le pull reste tache", Items.quantity("eau", _item("eau")["etat"]) == int(Items.TYPES["eau"]["q"]) - Provisions.TOILETTE_GORGEES and float(_item("pull")["etat"].get("souille", 0.0)) > 0.3)
	Net.request("wash")
	await _wait(0.3)
	_notices.clear()
	Net.request("wash")
	await _wait(0.3)
	_check("plus d'eau du tout : on ne se lave pas", _noticed("Il te faut de l'eau."))
	server.flags["eau"] = true


func _animal() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var chien: Dictionary = pop.pet_of(Net.my_name)
	_check("le chien est la", not chien.is_empty() and chien["kind"] == "chien")
	if chien.is_empty():
		return
	_check("les croquettes attendent dans le sac, a la maison", _item("croquettes").is_empty())
	_check("sac ramasse", await _take("sac_ecole"))
	_check("des croquettes dans le sac", int(_item("croquettes").get("dans", -9)) == int(_item("sac_ecole")["uid"]))
	await _wait(0.6)
	_check("il a pris corps", Net.world.actor_node(int(chien["id"])) != null)
	_goto(Vector3(0, 0.2, -2.0))
	await _wait(5.0)
	var d := (chien["pos"] as Vector3).distance_to(_me().global_position)
	_check("il suit son maitre dans la rue (%.1f m)" % d, d < 4.5)
	chien["faim"] = 10.0
	Net.request("talk", [int(chien["id"])])
	await _wait(0.3)
	_check("nourri avec les croquettes", float(chien["faim"]) > 40.0 and int(_item("croquettes")["etat"]["q"]) == 5)
	Net.request("pet_stay")
	await _wait(0.2)
	_check("« reste »", chien["etat"] == "reste")
	Net.request("pet_stay")
	# Un mort approche : il a peur, il aboie, et ça s'entend.
	var z: Dictionary = pop.spawn_zombie((chien["pos"] as Vector3) + Vector3(5, 0, 0), 90.0 * Clock.HOUR)
	Net.server.time_factor = 20.0
	var t := 0.0
	while not _actor_events.has([int(chien["id"]), "aboie"]) and t < 20.0:
		await _wait(0.3)
		t += 0.3
		z["pos"] = (chien["pos"] as Vector3) + Vector3(5, 0, 0)
	Net.server.time_factor = 1.0
	_check("il aboie quand un mort est tout pres", _actor_events.has([int(chien["id"]), "aboie"]))
	pop.calm_pet(int(chien["id"]))
	_check("une caresse le calme", float(chien["peur"]) < 60.0)


func _remede() -> void:
	if not _host_only():
		return
	var server = Net.server
	# Avant l'annonce, rien de tout cela n'existe, et la cuve ne s'ouvre pas.
	_check("avant l'annonce, pas de remede a trouver", Net.world_items.values().all(func(d: Dictionary) -> bool: return not Layout.REMEDE.has(d["type"])) and server._a_venir.size() == 4)
	server.time = Timeline.times(server.normal_hours)["survie"] + 60.0
	await _wait(0.6)
	# Chaque élément se trouve bien dans sa ville.
	var lieux := {"echantillon": "hopital", "reactif": "usine", "notes": "universite", "centrifugeuse": "caserne"}
	for type: String in lieux:
		var ou := ""
		for id in Net.world_items:
			if Net.world_items[id]["type"] == type:
				ou = Layout.building_at(Net.world_items[id]["pos"]).get("kind", "")
		_check("%s : a trouver (%s)" % [type, ou], ou == lieux[type])
	# Sans sac, impossible de tout rapporter : on enfile le sien avant de partir.
	_check("sac ramasse", await _take("sac_ecole"))
	# Ni les pillards ni les bombes ne le font disparaître.
	var hop := Layout.nearest_building("hopital", Vector3(-400, 0, 0))
	for i in 400:
		server._loot_building(int(hop["id"]))
	server.strike(hop["c"] + Vector3(0, 0, 60), int(hop["id"]))
	_check("pilles et bombardes, les echantillons sont toujours la", Net.world_items.values().any(func(d: Dictionary) -> bool: return d["type"] == "echantillon"))
	# Le voyage jusqu'à l'hôpital, pour de vrai : on prend l'échantillon sur place.
	_check("echantillon pris a l'hopital de Sarcy", await _take("echantillon"))
	_check("la-bas, on est a Sarcy", Layout.zone_at(_me().global_position).get("id", "") == "sarcy")
	var pdata: Dictionary = server.players[Net.my_name]
	for type: String in ["reactif", "notes", "centrifugeuse", "essence"]:
		server._give(pdata, type, {}, 1)
	server._send_status(1)
	var station := Layout.nearest_building("station", Vector3(170, 0, 0))
	_goto(Layout.standing_spot(station, 0) + Vector3(0, 0.2, 0))
	await _wait(0.5)
	var uids := []
	for type: String in ["echantillon", "reactif", "notes", "centrifugeuse"]:
		uids.append(int(_item(type)["uid"]))
	Net.request("craft", [uids, "tourner"])
	await _wait(0.3)
	_check("sans courant, pas de remede", _item("remede").is_empty())
	var gen := Vector3.ZERO
	var cuve := Vector3.ZERO
	for f: Dictionary in Layout.furniture(station):
		if f["type"] == "generateur":
			gen = f["pos"]
		elif f["type"] == "cuve":
			cuve = f["pos"]
	var vers: Vector3 = ((station["c"] as Vector3) - gen)
	vers.y = 0.0
	var pres := gen + vers.normalized() * 1.3
	_goto(Vector3(pres.x, 0.2, pres.z))
	await _wait(0.3)
	Net.request("use_furniture", ["generateur"])
	await _wait(0.3)
	_check("le generateur tourne", float(Net.flags.get("generateur", 0.0)) > Net.time)
	Net.request("craft", [uids, "tourner"])
	await _wait(0.3)
	_check("remede fabrique", not _item("remede").is_empty())
	_check("les echantillons et le reactif y sont passes", _item("echantillon").is_empty() and _item("reactif").is_empty())
	_check("les notes et la centrifugeuse restent", not _item("notes").is_empty() and not _item("centrifugeuse").is_empty())
	_goto(Vector3(cuve.x + 2.3, 0.2, cuve.z))
	await _wait(0.3)
	Net.request("use_furniture", ["cuve"])
	await _wait(0.4)
	_check("remede verse dans la cuve : c'est gagne", Net.phase == "remede" and _events.has("fin"))
	# Plus personne ne se relève.
	var a: Dictionary = server.pop._new_actor("civil", Vector3(160, 0, 0))
	server.pop._die(a, 1.0)
	await _wait(1.0)
	_check("un mort ne se releve plus", a["kind"] == "civil")


## Les demandes d'un joueur qui a rejoint la partie : elles partent chez l'hôte et le résultat revient.
func _reseau() -> void:
	_check("on n'est pas l'hote", Net.server == null)
	_check("l'heure est recue (%s)" % Clock.text(Net.time), Net.time > 0.0 and Net.phase == "normal")
	_check("les portes sont recues", Net.doors.size() == Layout.doors().size())
	# Les habitants proches arrivent un instant après le reste : sur une machine chargée, on attend un peu.
	await _jusqua(func() -> bool: return Net.actors.size() >= 1, 6.0)
	_check("des habitants sont recus", Net.actors.size() >= 1)
	var home := Layout.building(Layout.PLAYER_HOME)
	var seuil := Layout.doorstep(home, -1.2)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.5)
	var ouverte: bool = Net.doors[Layout.PLAYER_HOME]["open"]
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.6)
	_check("porte actionnee a distance", Net.doors[Layout.PLAYER_HOME]["open"] != ouverte)
	# La lumière de la pièce : reçue à l'arrivée, et l'interrupteur répond à un invité.
	var piece := Layout.PLAYER_HOME * Lampes.PAR_BATIMENT
	var levee: bool = Net.lampes.has(piece)
	_check("les lumieres allumees sont recues (%d)" % Net.lampes.size(), Net.lampes.size() > 3)
	Net.request("switch_lamp", [piece])
	_check("un invite appuie sur l'interrupteur", await _jusqua(func() -> bool: return Net.lampes.has(piece) != levee, 3.0))
	var evier := Vector3.ZERO
	var lit := Vector3.ZERO
	for f: Dictionary in Layout.furniture(home):
		if f["type"] == "evier":
			evier = f["pos"]
		elif f["type"] == "lit":
			lit = f["pos"]
	_check("eau ramassee", await _take("eau"))
	var eau := int(_item("eau")["uid"])
	Net.request_use(eau)
	await _wait(0.4)
	_check("une gorgee bue", int(_item("eau")["etat"]["q"]) == 3)
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.5)
	Net.request("tap", [eau])
	await _wait(0.5)
	_check("bouteille remplie au robinet", int(_item("eau")["etat"]["q"]) == 4 and _item("eau")["etat"]["eau"] == "robinet")
	_goto(Vector3(lit.x - 1.0, 0.2, lit.z))
	await _wait(0.5)
	Net.request("sleep", [true])
	await _wait(0.6)
	_check("endormi", Net.status.get("dort", false) == true)
	var avant := Net.time
	await _wait(2.0)
	_check("la nuit ne file pas tant que l'hote veille", Net.time - avant < 2.0 * Clock.SCALE * 2.0)
	Net.request("sleep", [false])
	await _wait(0.6)
	_check("reveille", Net.status.get("dort", false) == false)
	Net.request("light", [true])
	Net.request("pet_stay")
	Net.request("use_furniture", ["cuve"])
	Net.request("talk", [int(Net.actors.keys()[0])])
	Net.request("use_placed", [-5])
	Net.request("craft", [[eau], "tourner"])
	await _wait(0.6)
	_check("un geste sans recette est refuse proprement", _crafts.size() >= 1 and _crafts[-1][0] == false)
	# Des demandes mal formées (un autre programme, une version différente) : l'hôte les écarte
	# sans rien faire ni rien écrire dans son journal (le lanceur vérifie qu'il n'a aucune erreur).
	ouverte = Net.doors[Layout.PLAYER_HOME]["open"]
	Net.request("toggle_door", ["la porte"])
	Net.request("toggle_door", [{"id": Layout.PLAYER_HOME}])
	Net.request("craft", [[{"uid": eau}, "x", null], "tourner"])
	Net.request("craft", ["pas une liste", "tourner"])
	Net.request("put_on", [0, Vector3(NAN, 0.0, INF)])
	Net.request("car_drive", [NAN, INF, false])
	Net.request("move_item", [eau, "poche", "zero", 0, false, -1, 0])
	Net.request("read", [eau, "oui"])
	Net.request("save")
	Net.request("_kill", [1, {}])
	await _wait(0.6)
	_check("des demandes mal formees ne font rien", Net.doors[Layout.PLAYER_HOME]["open"] == ouverte and not _item("eau").is_empty())
	Net.request("sleep", [true])
	await _wait(0.6)
	_check("l'hote repond toujours ensuite", Net.status.get("dort", false) == true)
	Net.request("sleep", [false])
	await _wait(0.4)


# --- Blessures et soins ---

## Vrai si l'une des phrases reçues contient ce texte.
func _noticed(texte: String) -> bool:
	return _notices.any(func(n: String) -> bool: return n.contains(texte))


## Combien d'objets de ce type on a sur soi.
func _count(type: String) -> int:
	return Net.inventory.filter(func(it: Dictionary) -> bool: return it["type"] == type).size()


## Glisse un objet de l'inventaire sur une partie de la silhouette, comme à la souris.
func _drop_on_part(ui: Control, type: String, part: String) -> void:
	var it := _item(type)
	if it.is_empty():
		return
	ui.press_left(ui._item_rect(it).get_center())
	ui.release_left(ui.sante_part_center(part))
	await _wait(0.35)


## Clic droit sur une partie de la silhouette, puis clic sur la ligne du menu qui commence par "debut".
func _menu_on_part(ui: Control, part: String, debut: String) -> bool:
	ui.press_right(ui.sante_part_center(part))
	for i in ui._menu.size():
		if str(ui._menu[i]["label"]).begins_with(debut):
			ui.press_left(ui._menu_pos + Vector2(12.0, (i + 0.5) * ui.MENU_ROW))
			await _wait(0.35)
			return true
	ui._menu = []
	return false


## Avance tout droit dans la rue pendant "secondes" en tenant la touche, et renvoie la distance parcourue.
func _walk(secondes: float, courir := false) -> float:
	var me := _me()
	_goto(Vector3(0, 0.2, 0))
	me.rotation.y = PI / 2.0
	await _wait(0.3)
	var depart := me.global_position
	Input.action_press("avancer")
	if courir:
		Input.action_press("courir")
	await _wait(secondes)
	Input.action_release("avancer")
	Input.action_release("courir")
	await _wait(0.1)
	return Vector2(me.global_position.x - depart.x, me.global_position.z - depart.z).length()


func _blessures() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var pop = srv.pop
	var moi: Dictionary = srv.players[Net.my_name]
	var corps: Dictionary = moi["corps"]
	var ui: Control = Net.world.hud.inventory
	_check("aucune blessure au depart", (corps["plaies"] as Array).is_empty() and float(Net.status["effets"]["boite"]) == 0.0 and float(Net.status["effets"]["coup"]) == 1.0)
	# La marche et la course d'un corps sain, pour comparer plus tard.
	var marche := await _walk(1.5)
	var course := await _walk(1.5, true)
	_check("sain : on marche (%.1f m) et on court (%.1f m)" % [marche, course], marche > 2.4 and course > marche * 1.8)
	_attaques = 0
	Net.request_attack()
	await _wait(0.56)
	Net.request_attack()
	await _wait(0.3)
	_check("sain : deux coups de poing a un peu plus d'une demi-seconde d'intervalle partent tous les deux", _attaques == 2)

	# Un vrai mort : bras nus (la veste est posée), on le laisse frapper jusqu'à ce qu'il blesse.
	Net.request_drop(int(_item("veste")["uid"]))
	await _wait(0.3)
	_goto(Vector3(0, 0.2, 0))
	var z: Dictionary = pop.spawn_zombie(Vector3(3, 0, 0), 0.0)
	var t := 0.0
	var premier := -1.0
	var mordu_au_bras := ""
	while t < 40.0 and mordu_au_bras == "":
		if premier < 0.0 and int(t * 5.0) % 15 == 0:
			Net.server.noise(_me().global_position, 20.0)    # il ne regarde pas forcément par ici
		await _wait(0.2)
		t += 0.2
		moi["hp"] = maxf(float(moi["hp"]), 70.0)     # qu'il ne nous tue pas avant d'avoir mordu
		if premier < 0.0 and not (corps["plaies"] as Array).is_empty():
			premier = t
		for w: Dictionary in corps["plaies"]:
			if w["genre"] == "morsure" and w["part"] in ["bras_g", "bras_d", "main_g", "main_d"]:
				mordu_au_bras = w["part"]
	_check("le zombie blesse le joueur a un endroit precis (au bout de %.0f s)" % premier, premier >= 0.0 and Wounds.PARTIES.has(str(corps["plaies"][0]["part"])))
	await _wait(0.3)
	_check("la blessure se lit sur l'ecran de jeu ou dans les messages", _noticed("Il t'a mordu") or _noticed("Il t'a griffé") or Net.world.hud._state.text != "")
	# On s'en débarrasse.
	var noeud: Node = Net.world.actor_node(int(z["id"]))
	for i in 12:
		if noeud != null and z["mode"] != "dead":
			noeud.hurt(500.0, _me().global_position, 0.0, 1)
	await _wait(0.3)
	_check("le zombie est abattu", z["mode"] == "dead")
	pop.actors.erase(int(z["id"]))
	# Il faut une morsure au bras pour la suite. Si le mort n'en a pas donné, l'hôte en donne une
	# par le même chemin (zombie_hits), en visant le bras gauche.
	var du_zombie := mordu_au_bras != ""
	if not du_zombie:
		for graine in 60:
			srv.rng.seed = graine
			srv.zombie_hits(1, 8.0, "bras_g")
			if (corps["plaies"] as Array).any(func(w: Dictionary) -> bool: return w["genre"] == "morsure" and w["part"] == "bras_g"):
				mordu_au_bras = "bras_g"
				break
	if du_zombie:
		print("TEST note : morsure au bras donnee par le zombie lui-meme, en %.0f s" % t)
	else:
		print("TEST note : en 40 s le zombie n'avait pas mordu un bras ; morsure obtenue par zombie_hits(joueur, degats, \"bras_g\")")
	_check("mordu au bras (%s)" % mordu_au_bras, mordu_au_bras != "")
	if mordu_au_bras == "":
		return
	await _wait(0.3)
	_check("l'hote l'annonce avec l'endroit", _noticed("Il t'a mordu %s." % Wounds.NOMS_AU[mordu_au_bras]))
	# Pour la suite, on ne garde que cette morsure, et on se remet d'aplomb.
	var bras := mordu_au_bras
	var morsure: Dictionary = {}
	for w: Dictionary in corps["plaies"]:
		if w["genre"] == "morsure" and w["part"] == bras:
			morsure = w
	corps["plaies"] = [morsure]
	corps["expo"] = [{"reste": Body.EXPOSURE_WINDOW, "chance": Body.BITE_CHANCE, "plaie": int(morsure["id"])}]
	moi["hp"] = 90.0
	corps["soif"] = 100.0
	corps["faim"] = 100.0
	var home := Layout.building(Layout.PLAYER_HOME)
	var dedans := Layout.standing_spot(home, 0)
	_goto(Vector3(dedans.x, 0.2, dedans.z))
	srv._send_status(1)
	await _wait(0.3)

	# Les mots : sur l'écran de jeu, quelques-uns ; dans le panneau, l'état de la partie.
	var hud_texte: String = Net.world.hud._state.text
	_check("l'ecran de jeu dit la morsure et le sang (%s)" % hud_texte.replace("\n", " / "), hud_texte.contains("morsure") and hud_texte.contains("saignes"))
	var lu: String = Wounds.describe_part(Net.status["corps"], bras)
	_check("le panneau dit l'etat du bras en mots (%s)" % lu, lu.begins_with("morsure") and lu.contains("saigne") and lu.contains("souillée"))
	_check("aucun chiffre dans ces mots", RegEx.create_from_string("[0-9%]").search(lu + hud_texte) == null)
	var effets: Dictionary = Net.status["effets"]
	_check("le bras blesse gene : coups (%.2f), gestes (%.2f), portage (%.2f)" % [float(effets["coup"]), float(effets["gestes"]), float(effets["portage"])], float(effets["coup"]) < 1.0 and float(effets["gestes"]) > 1.1 and float(effets["portage"]) < 1.0)
	_check("fabriquer demande plus de gestes (%d au lieu de 8 pour une attelle)" % ui.needed("attelle"), ui.needed("attelle") > 8)

	# Nettoyer puis panser, dans le panneau de santé : en glissant, puis par clic droit.
	for type: String in ["sac_ecole", "desinfectant", "bandage", "bandage", "antidouleur"]:
		srv._give(moi, type, {}, 1)
	srv._send_status(1)
	await _wait(0.2)
	ui.open()
	_check("l'etabli est affiche par defaut", not ui.sante_open())
	ui.press_left(ui.sante_tab_center())
	_check("un clic sur SANTE ouvre le panneau de sante", ui.sante_open())
	_check("la silhouette repond sous le curseur", ui._sante_part_at(ui.sante_part_center(bras)) == bras and ui._sante_part_at(ui.sante_part_center("tete")) == "tete")
	await _drop_on_part(ui, "bandage", "jambe_d")
	_check("un bandage glisse sur une jambe saine n'est pas gache", _count("bandage") == 2)
	await _drop_on_part(ui, "desinfectant", bras)
	_check("desinfectant glisse sur le bras : une dose de moins", int(_item("desinfectant")["etat"]["q"]) == 3)
	_check("la plaie est propre", float(morsure["sale"]) < 0.15 and Wounds.describe_part(Net.status["corps"], bras).contains("propre"))
	_check("desinfectee dans l'heure : le risque de la morsure est divise", corps["expo"][0].get("soignee", false) and float(corps["expo"][0]["chance"]) < Body.BITE_CHANCE * 0.3)
	_check("le clic droit propose de panser", await _menu_on_part(ui, bras, "Panser"))
	_check("pansee : un bandage de moins, et ca ne saigne plus guere", morsure["pans"] == "bandage" and _count("bandage") == 1 and float(morsure["sang"]) < 1.0)
	lu = Wounds.describe_part(Net.status["corps"], bras)
	_check("le panneau le dit (%s)" % lu, lu.contains("pansement propre"))
	ui.close()

	# Le temps passe : un peu plus d'un jour. Le pansement se salit, la plaie commence à se fermer.
	corps["expo"] = []        # le sort de la morsure (maladie des morts) n'est pas l'objet de ce test
	srv.rng.seed = 11
	_notices.clear()
	var heure := Net.time
	srv.time_factor = 1200.0
	while Net.time - heure < 26.0 * Clock.HOUR:
		await _wait(0.1)
	srv.time_factor = 1.0
	srv._send_status(1)
	await _wait(0.3)
	lu = Wounds.describe_part(Net.status["corps"], bras)
	_check("vingt-six heures plus tard (%s)" % lu, lu.contains("pansement sale"))
	_check("l'hote previent que le pansement est sale", _noticed("le pansement est sale"))
	_check("l'ecran de jeu dit qu'un pansement est a changer", (Net.world.hud._state.text as String).contains("Un pansement est à changer."))
	_check("la plaie a commence a guerir (%.2f)" % float(morsure["soin"]), float(morsure["soin"]) > 0.15 and float(morsure["soin"]) < 0.6)
	_check("on est toujours en vie (%d)" % Net.health, Net.health > 50)

	# Changer le pansement : le neuf par-dessus, l'ancien revient en bandes sales.
	ui.open()
	ui.show_sante(true)
	await _drop_on_part(ui, "bandage", bras)
	_check("pansement change : propre, et le dernier bandage y est passe (%s, sale %.2f, bandages %d, vie %d)" % [bras, float(morsure.get("pans_sale", -1.0)), _count("bandage"), Net.health], float(morsure["pans_sale"]) < 0.05 and _item("bandage").is_empty())
	_check("l'ancien revient en bandes sales", _count("bandes_sales") == 1)
	_check("le clic droit propose de le retirer", await _menu_on_part(ui, bras, "Retirer le pansement"))
	_check("pansement retire : une seconde poignee de bandes sales", morsure["pans"] == "" and _count("bandes_sales") == 2)
	await _drop_on_part(ui, "bandes_sales", bras)
	lu = Wounds.describe_part(Net.status["corps"], bras)
	_check("des bandes sales font un pansement sale (%s)" % lu, lu.contains("pansement sale") and _count("bandes_sales") == 1)
	ui.close()

	# Une jambe cassée et un bras ouvert : on boite, on ne court plus, on frappe mou et lentement.
	corps["plaies"] = [morsure]
	Wounds.add(corps, "jambe_d", "fracture", 0.7, moi["profil"])
	# L'autre bras que celui de la morsure, pour que la plaie à recoudre soit seule à son endroit.
	var autre_bras := "bras_g" if bras.ends_with("_d") else "bras_d"
	var ouverte: Dictionary = Wounds.add(corps, autre_bras, "laceration", 0.9, moi["profil"])
	ouverte["sang"] = 0.0
	corps["soif"] = 100.0
	corps["faim"] = 100.0
	corps["fatigue"] = 10.0
	moi["hp"] = 90.0
	srv._send_status(1)
	await _wait(0.3)
	effets = Net.status["effets"]
	_check("jambe cassee : on boite (%.2f), la course est impossible" % float(effets["boite"]), float(effets["boite"]) > 0.6 and float(effets["course"]) == 0.0)
	_check("l'ecran de jeu le dit", (Net.world.hud._state.text as String).contains("Tu peux à peine poser le pied."))
	var boiteux := await _walk(1.5)
	var boiteux_course := await _walk(1.5, true)
	_check("on marche bien moins vite (%.1f m au lieu de %.1f)" % [boiteux, marche], boiteux < marche * 0.75 and boiteux > 0.5)
	_check("et vouloir courir n'y change rien (%.1f m au lieu de %.1f)" % [boiteux_course, course], boiteux_course < boiteux * 1.15)
	_check("un bras ouvert, l'autre mordu : coups plus faibles (%.2f) et plus lents (%.2f)" % [float(effets["coup"]), float(effets["coup_lent"])], float(effets["coup"]) < 0.85 and float(effets["coup_lent"]) > 1.2)
	await _wait(1.0)
	_attaques = 0
	Net.request_attack()
	await _wait(0.56)
	Net.request_attack()
	await _wait(0.3)
	_check("le second coup, au meme intervalle, est refuse par l'hote : le bras n'a pas eu le temps", _attaques == 1)
	# Le coup lui-même : un mort encaisse moins d'un poing blessé que d'un poing sain.
	var cible: Dictionary = pop.spawn_zombie(Vector3(-1.3, 0, 0), 0.0)
	_goto(Vector3(0, 0.2, 0))
	await _wait(0.6)
	var zn: Node3D = Net.world.actor_node(int(cible["id"]))
	var recu_blesse := 0.0
	var recu_sain := 0.0
	if zn != null:
		# Le mort bouge, et selon l'endroit touché il encaisse plus ou moins : on se replace et on
		# vise le torse avant chaque coup, et on compare quatre coups blessé à quatre coups sain.
		var gardees: Array = corps["plaies"]
		for sain: bool in [false, true]:
			corps["plaies"] = [] if sain else gardees
			var portes := 0
			for essai in 10:
				if portes >= 4:
					break
				await _wait(1.2)
				moi["hp"] = 90.0
				cible["hp"] = 400.0
				if zn.is_lying():
					continue
				_goto(Vector3(zn.global_position.x + 1.2, 0.2, zn.global_position.z))
				await _aim(zn.global_position + Vector3(0, 1.2, 0))
				srv.rng.seed = 5
				pop.rng.seed = 5
				srv.attack(1)
				var recu := 400.0 - float(cible["hp"])
				if recu > 0.0:
					portes += 1
					if sain:
						recu_sain += recu / 4.0
					else:
						recu_blesse += recu / 4.0
			if portes < 4:
				print("TEST note : seulement %d coup(s) porte(s) sur 4 (%s)" % [portes, "sain" if sain else "blesse"])
		corps["plaies"] = gardees
		for i in 12:
			if cible["mode"] != "dead":
				zn.hurt(500.0, _me().global_position, 0.0, 1)
		pop.actors.erase(int(cible["id"]))
		moi["hp"] = 90.0
	_check("quatre coups de poing font moins mal blesse (%.1f en moyenne) que sain (%.1f)" % [recu_blesse, recu_sain], recu_blesse > 0.0 and recu_blesse < recu_sain * 0.92)

	# L'attelle : deux bâtons et une bande, en tournant ; puis on la pose sur la jambe.
	corps["plaies"] = (corps["plaies"] as Array).filter(func(w: Dictionary) -> bool: return w["part"] in [bras, "jambe_d", autre_bras] and w["genre"] in ["morsure", "fracture", "laceration"])
	corps["expo"] = []
	_goto(Vector3(dedans.x, 0.2, dedans.z))
	for type: String in ["baton", "baton", "bandes"]:
		srv._give(moi, type, {}, 1)
	srv._send_status(1)
	await _wait(0.3)
	var etabli := []
	for it: Dictionary in Net.inventory:
		if it["type"] == "baton":
			etabli.append(int(it["uid"]))
	_check("un baton dans chaque main, des bandes dans le sac", etabli.size() == 2 and _count("bandes") == 1)
	Net.request("craft", [etabli, "tourner"])
	await _wait(0.3)
	_check("deux batons sans rien pour les lier ne font pas une attelle", _item("attelle").is_empty() and _count("baton") == 2)
	etabli.append(int(_item("bandes")["uid"]))
	Net.request("craft", [etabli, "tourner"])
	await _wait(0.4)
	_check("attelle fabriquee, batons et bandes y sont passes", _count("attelle") == 1 and _item("baton").is_empty() and _item("bandes").is_empty())
	ui.open()
	ui.show_sante(true)
	await _drop_on_part(ui, "attelle", bras)
	_check("une attelle ne se pose pas sur un bras mordu", _count("attelle") == 1)
	var avant_attelle := float(Net.status["effets"]["boite"])
	var douleur_avant := float(Net.status["effets"]["douleur"])
	await _drop_on_part(ui, "attelle", "jambe_d")
	lu = Wounds.describe_part(Net.status["corps"], "jambe_d")
	_check("attelle posee sur la jambe (%s)" % lu, _item("attelle").is_empty() and lu.contains("attelle posée"))
	_check("on boite moins (%.2f -> %.2f), sans marcher normalement" % [avant_attelle, float(Net.status["effets"]["boite"])], float(Net.status["effets"]["boite"]) < avant_attelle * 0.75 and float(Net.status["effets"]["boite"]) > 0.3)
	_check("et ca fait moins mal (%.2f -> %.2f)" % [douleur_avant, float(Net.status["effets"]["douleur"])], float(Net.status["effets"]["douleur"]) < douleur_avant)
	# Recoudre le bras ouvert : il faut du fil, et la plaie nue.
	srv._give(moi, "fil", {}, 1)
	srv._send_status(1)
	await _wait(0.2)
	_check("le clic droit propose de recoudre le bras ouvert", await _menu_on_part(ui, autre_bras, "Recoudre"))
	lu = Wounds.describe_part(Net.status["corps"], autre_bras)
	_check("recousu, un point de fil en moins (%s)" % lu, lu.begins_with("plaie recousue") and int(_item("fil")["etat"]["q"]) == 3)
	# Les antidouleurs : la douleur s'étouffe, rien ne guérit.
	douleur_avant = float(Net.status["effets"]["douleur"])
	var boite_avant := float(Net.status["effets"]["boite"])
	if _item("antidouleur").is_empty():
		print("TEST note : plus d'antidouleur ; sur soi : ", Net.inventory.map(func(it: Dictionary) -> String: return "%s/%s" % [it["type"], it["slot"]]))
		srv._give(moi, "antidouleur", {}, 1)
		srv._send_status(1)
		await _wait(0.3)
	Net.request_use(int(_item("antidouleur")["uid"]))
	await _wait(0.3)
	_check("un antidouleur : la douleur tombe (%.2f -> %.2f), la boiterie reste (%.2f -> %.2f), reste %s" % [douleur_avant, float(Net.status["effets"]["douleur"]), boite_avant, float(Net.status["effets"]["boite"]), _item("antidouleur").get("etat", {})], float(Net.status["effets"]["douleur"]) < douleur_avant * 0.5 and absf(float(Net.status["effets"]["boite"]) - boite_avant) < 0.02 and int(_item("antidouleur")["etat"]["q"]) == 5)
	ui.close()
	# La sauvegarde garde les blessures telles quelles.
	srv.save()
	var relu: Dictionary = str_to_var(FileAccess.get_file_as_string(srv.save_file))
	var plaies_relues: Array = relu["players"][Net.my_name]["corps"]["plaies"]
	_check("la sauvegarde garde les blessures (%d)" % plaies_relues.size(), plaies_relues.size() == (corps.get("plaies", []) as Array).size() and plaies_relues.any(func(w: Dictionary) -> bool: return w["genre"] == "fracture" and w["attelle"] == true))


## À deux, côté hôte : mordu au bras gauche, il attend qu'un autre joueur vienne le soigner.
func _blesse() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var moi: Dictionary = srv.players[Net.my_name]
	var corps: Dictionary = moi["corps"]
	var morsure: Dictionary = Wounds.add(corps, "bras_g", "morsure", 0.7, moi["profil"])
	srv._send_status(1)
	var t := 0.0
	while Net.players.size() < 2 and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("un second joueur a rejoint", Net.players.size() == 2)
	t = 0.0
	while morsure["pans"] == "" and t < 60.0:
		await _wait(0.5)
		t += 0.5
	await _wait(0.5)
	_check("l'autre joueur a panse la morsure", morsure["pans"] == "bandage")
	_check("il l'avait nettoyee d'abord", float(morsure["sale"]) < 0.15)
	_check("soigne par un autre, infirmier : le pansement tient mieux qu'un pansement fait seul (%.2f)" % float(morsure["pans_tenue"]), float(morsure["pans_tenue"]) > 1.5)
	_check("l'hote est prevenu qu'on le soigne", _noticed("Ami te soigne."))
	_check("son propre panneau montre le pansement", Wounds.describe_part(Net.status["corps"], "bras_g").contains("pansement propre"))
	_check("rien ne lui a ete pris ni donne", _item("bandage").is_empty() and _item("bandes_sales").is_empty())
	# On laisse à l'autre le temps de finir ses vérifications avant de fermer la partie.
	t = 0.0
	while Net.players.size() > 1 and t < 25.0:
		await _wait(0.5)
		t += 0.5


## À deux, côté de celui qui a rejoint : il va vers l'hôte blessé, voit ses blessures, le nettoie
## et le panse avec ses propres objets.
func _soigneur() -> void:
	_check("on n'est pas l'hote", Net.server == null)
	_check("la trousse de l'infirmier est dans les poches", not _item("desinfectant").is_empty() and _count("bandage") == 2)
	_check("soi-meme, on n'a rien", (Net.status["corps"]["plaies"] as Array).is_empty())
	var hote: Node3D = Net.world.player_node(1)
	_check("l'hote est la", hote != null)
	if hote == null:
		return
	var ui: Control = Net.world.hud.inventory
	# De loin : on ne voit pas ses blessures et on ne peut pas le soigner.
	var pres := hote.global_position
	_goto(Vector3(pres.x, 0.2, pres.z + 30.0))
	await _wait(5.0)
	_check("de loin, on ne voit pas ses blessures", (Net.status.get("proches", {}) as Dictionary).is_empty())
	Net.request("care", [int(_item("bandage")["uid"]), "bras_g", 1])
	await _wait(0.6)
	_check("de loin, le soin est refuse et rien n'est consomme", _noticed("tout près") and _count("bandage") == 2)
	# Tout près : l'hôte montre ses blessures à celui qui peut le soigner.
	_goto(Vector3(pres.x + 1.0, 0.2, pres.z))
	var t := 0.0
	while not (Net.status.get("proches", {}) as Dictionary).has(1) and t < 12.0:
		await _wait(0.5)
		t += 0.5
	var proches: Dictionary = Net.status.get("proches", {})
	_check("tout pres, on voit qui l'on peut soigner", proches.has(1) and proches[1]["nom"] == "Hote")
	if not proches.has(1):
		return
	var lu: String = Wounds.describe_part(proches[1]["corps"], "bras_g")
	_check("on lit sa blessure en mots (%s)" % lu, lu.begins_with("morsure") and lu.contains("souillée"))
	ui.open()
	ui.show_sante(true, 1)
	_check("le panneau de sante montre l'hote", ui._sante_cible() == 1 and ui._sante_gens().size() == 2)
	await _drop_on_part(ui, "desinfectant", "bras_g")
	await _wait(0.4)
	_check("desinfectant glisse sur son bras : une dose de moins chez nous", int(_item("desinfectant")["etat"]["q"]) == 3)
	_check("le clic droit propose de le panser", await _menu_on_part(ui, "bras_g", "Panser"))
	await _wait(0.6)
	_check("un bandage de moins chez nous", _count("bandage") == 1)
	lu = Wounds.describe_part(Net.status["proches"][1]["corps"], "bras_g")
	_check("on voit son pansement (%s)" % lu, lu.contains("pansement propre") and not lu.contains("souillée"))
	_check("notre corps n'a pas change", (Net.status["corps"]["plaies"] as Array).is_empty())
	_check("le soin est annonce a celui qui soigne", _noticed("La plaie est propre") and _noticed("C'est pansé"))
	ui.close()


## Le panneau de santé avec plusieurs blessures, à tous les stades.
func _vue_sante() -> void:
	if Net.server == null:
		return
	var srv: Node = Net.server
	var moi: Dictionary = srv.players[Net.my_name]
	var corps: Dictionary = moi["corps"]
	for type: String in ["sac_ecole", "bandage", "bandage", "desinfectant", "fil", "attelle", "antidouleur", "bandes", "eau", "plantain", "gants"]:
		srv._give(moi, type, {}, 1)
	var bras: Dictionary = Wounds.add(corps, "bras_g", "morsure", 0.85)
	Wounds.treat(corps, "bras_g", Wounds.care_of("bandage"))
	bras["pans_sale"] = 1.2
	Wounds.add(corps, "jambe_d", "fracture", 0.7)
	Wounds.treat(corps, "jambe_d", Wounds.care_of("attelle"))
	Wounds.add(corps, "main_d", "coupure", 0.5)
	var torse: Dictionary = Wounds.add(corps, "torse", "laceration", 0.8)
	torse["inf"] = 45.0
	torse["sang"] = 0.0
	Wounds.add(corps, "tete", "contusion", 0.7)
	var pied: Dictionary = Wounds.add(corps, "pied_g", "brulure", 0.4)
	Wounds.treat(corps, "pied_g", Wounds.care_of("desinfectant"))
	Wounds.treat(corps, "pied_g", Wounds.care_of("bandes"))
	pied["soin"] = 0.3
	moi["hp"] = 62.0
	srv._send_status(1)
	await _wait(0.5)
	var ui: Control = Net.world.hud.inventory
	ui.open()
	ui.show_sante(true)
	# Un bandage tenu au-dessus du bras gauche : la partie visée s'éclaire.
	ui.press_left(ui._item_rect(_item("bandage")).get_center())
	ui._mouse = ui.sante_part_center("bras_g") + Vector2(-4.0, 10.0)
	ui.queue_redraw()
	await _wait(0.5)
	await _shot()


## Le livre de premiers secours ouvert : le texte doit tenir dans la page.
func _vue_livre() -> void:
	var ui: Control = Net.world.hud.inventory
	ui.open()
	ui._book = "secours"
	if Net.server != null:
		# Le livre se découvre page à page : pour l'image, il est lu jusqu'au bout.
		Net.server._skills(Net.server.players[Net.my_name])["lu"]["secours"] = 99.0
		Net.server._send_status(1)
	ui.queue_redraw()
	await _wait(0.5)
	await _shot()


# --- Captures : rien n'est vérifié, on regarde l'image ---

func _shot() -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	if screenshot != "":
		get_viewport().get_texture().get_image().save_png(screenshot)


## L'inventaire ouvert : un sac de randonnée sur le dos, une banane à la taille, des objets dans
## plusieurs poches, une hache sous les sangles, une conserve et un couteau sur l'établi.
func _vue_inventaire() -> void:
	if Net.server != null:
		var moi: Dictionary = Net.server.players[Net.my_name]
		for type: String in ["sac_rando", "banane", "hache", "bandage", "lampe", "corde", "riz", "croquettes", "scie", "bache", "desinfectant", "barre", "piles", "briquet"]:
			Net.server._give(moi, type, {}, 1)
	for type: String in ["couteau", "conserve", "eau", "pain", "livre", "allumettes", "pomme", "casserole"]:
		await _take(type)
	if Net.server != null:
		Net.server._send_status(1)
		await _wait(0.3)
		var sac := int(_item("sac_rando")["uid"])
		var banane := int(_item("banane")["uid"])
		# Quelques objets déplacés à la main, pour que chaque compartiment montre quelque chose.
		var rangement := [["casserole", sac, 0, 0, 0, false], ["croquettes", sac, 0, 2, 0, false], ["bache", sac, 0, 0, 2, false],
			["scie", sac, 0, 4, 0, false], ["riz", sac, 0, 2, 2, false], ["corde", sac, 2, 0, 0, false], ["pain", sac, 1, 0, 0, false],
			["lampe", sac, 3, 0, 0, false], ["bandage", sac, 1, 0, 1, false], ["desinfectant", sac, 1, 1, 1, false],
			["piles", banane, 0, 0, 0, false], ["briquet", banane, 0, 1, 0, false], ["barre", banane, 1, 0, 0, false],
			["allumettes", banane, 0, 2, 1, false], ["pomme", Grid.PANTALON, 0, 0, 0, false], ["livre", sac, 4, 0, 0, false],
			["hache", sac, 5, 0, 0, false]]
		# Deux passes : la première libère des places que la seconde occupe.
		for passe in 2:
			for r: Array in rangement:
				var it := _item(r[0])
				if not it.is_empty():
					Net.request_move(int(it["uid"]), "poche", r[3], r[4], r[5], r[1], r[2])
			await _wait(0.3)
		Net.request_move(int(_item("couteau")["uid"]), "main", 0, 0, false)
		await _wait(0.3)
	var ui: Control = Net.world.hud.inventory
	ui.open()
	ui.put_on_bench(int(_item("conserve")["uid"]))
	ui.put_on_bench(int(_item("couteau")["uid"]))
	if not _item("croquettes").is_empty():
		ui._mouse = ui._item_rect(_item("croquettes")).get_center()
	await _wait(0.5)
	await _shot()


## Face à l'habitant (ou au mort) le plus proche.
func _vue_habitant() -> void:
	await _wait(6.0)
	var best: Node3D = null
	for kind: String in ["zombie", "civil"]:
		for n: Node3D in Net.world.actor_nodes(kind):
			if best == null or n.global_position.distance_to(_me().global_position) < best.global_position.distance_to(_me().global_position):
				best = n
		if best != null:
			break
	if best == null:
		_check("quelqu'un a regarder", false)
		return
	var p := best.global_position
	_goto(Vector3(p.x + 2.2, 0.2, p.z + 2.2))
	await _aim(p + Vector3(0, 1.2, 0))
	await _shot()


## La forêt entre les villes : troncs, cueillette, champignon douteux, rivière, vue des morts.
func _foret() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var corps: Dictionary = Net.server.players[Net.my_name]["corps"]
	while Clock.is_night(Net.server.time):
		Net.server.time += 1800.0
	_check("une bouteille d'eau prise a la maison", await _take("eau"))
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.2)
	var avant := 0
	for id in Net.world_items:
		if Items.TYPES[Net.world_items[id]["type"]].has("foret"):
			avant += 1
	_check("rien de la foret n'est pose tant qu'on est en ville", avant == 0)

	# Au cœur du bois, entre le lotissement et la station.
	var ici := Forest.free_spot(Vector3(300.0, 0.0, -60.0))
	_goto(ici)
	await _wait(2.5)
	_check("on est en foret, sur des feuilles ou de la mousse", Forest.in_forest(_me().global_position))
	_check("le joueur tient debout sur le sol du bois (y = %.2f)" % _me().global_position.y, absf(_me().global_position.y) < 0.3)
	# Les troncs arrêtent : un rayon tiré à hauteur de poitrine vers l'arbre le plus proche le touche.
	var arbres := Forest.trees_near(ici.x, ici.z, 12.0)
	_check("des arbres autour (%d a moins de 12 m)" % arbres.size(), arbres.size() >= 4)
	var touches := 0
	var espace := _me().get_world_3d().direct_space_state
	for t: Array in arbres:
		var pied := Vector3(float(t[0]), 0.4, float(t[1]))
		var de := pied + Vector3(float(t[2]) + 0.6, 0, 0)
		var q := PhysicsRayQueryParameters3D.create(de, pied, 1)
		q.exclude = [_me().get_rid()]
		var hit := espace.intersect_ray(q)
		if not hit.is_empty() and absf((hit["position"] as Vector3).distance_to(pied) - float(t[2])) < 0.15:
			touches += 1
	_check("chaque tronc est un obstacle (%d sur %d)" % [touches, arbres.size()], touches == arbres.size())
	var libre: Vector3 = Net.world._free_spot(Vector3(float(arbres[0][0]), 0, float(arbres[0][1])))
	_check("on ne peut pas apparaitre dans un tronc", Vector2(libre.x - float(arbres[0][0]), libre.z - float(arbres[0][1])).length() > float(arbres[0][2]) + 0.3)

	# La cueillette : posée par l'hôte autour du joueur.
	var par_type := {}
	for id in Net.world_items:
		var type: String = Net.world_items[id]["type"]
		if Items.TYPES[type].has("foret") or type == "baton":
			if (Net.world_items[id]["pos"] as Vector3).distance_to(ici) < Forest.POSE_PRES + 1.0:
				par_type[type] = int(par_type.get(type, 0)) + 1
	_check("la foret donne de quoi cueillir autour du joueur (%s)" % [par_type], par_type.size() >= 3 and par_type.has("baton"))
	_check("branche morte ramassee", await _take("baton"))
	var branche := _find("baton")
	await _wait(1.2)
	_check("elle ne repousse pas aussitot", Net.server.foret.pris.size() == 1 and (branche < 0 or (Net.world_items[branche]["pos"] as Vector3).distance_to(_me().global_position) > 1.0))
	# Les mûres : on va les chercher où il y en a.
	var mures := _spot_near("baies", ici)
	_check("un roncier dans les environs", not mures.is_empty())
	if not mures.is_empty():
		_goto((mures["pos"] as Vector3) + Vector3(0.8, 0, 0))
		await _wait(1.5)
		_check("mures cueillies", await _take("baies"))
		corps["faim"] = 50.0
		Net.request_use(int(_item("baies")["uid"]))
		await _wait(0.3)
		_check("les mures nourrissent un peu, sans mal", float(corps["faim"]) > 50.0 and float(corps["intox"]) == 0.0)
	# Le champignon à collerette : rien ne dit qu'il est mauvais, sauf le livre.
	var mauvais := _spot_near("amanite", ici)
	_check("un champignon douteux dans les environs", not mauvais.is_empty())
	if not mauvais.is_empty():
		_goto((mauvais["pos"] as Vector3) + Vector3(0.8, 0, 0))
		await _wait(1.5)
		_check("champignon a collerette cueilli", await _take("amanite"))
		_check("son nom ne previent pas", not str(Items.TYPES["amanite"]["nom"]).to_lower().contains("tox"))
		Net.request_use(int(_item("amanite")["uid"]))
		await _wait(0.3)
		_check("mange : rien ne previent", float(corps["intox"]) == 0.0 and corps.has("lent") and not "\n".join(Body.describe(corps, 100.0, false)).contains("ventre"))
		corps["lent"]["t"] = float(corps["lent"]["debut"]) + 1.0
		corps["intox"] = 0.0
		await _wait(2.5)
		_check("une demi-journee plus tard, on vomit", float(corps["intox"]) > 0.0)
		_check("le corps le dit en mots", "\n".join(Body.describe(corps, 100.0, false)).contains("ventre"))
		_check("on s'essouffle plus vite", float(Body.effects(corps, 100.0, {})["endurance"]) < 1.0)

	# La rivière.
	var rx := 300.0
	var rz := Forest.river_z(rx)
	var berge := Vector3(rx, 0.0, rz - Forest.RIVER_HALF - 1.4)
	_goto(berge + Vector3(0, 0.3, 0))
	await _wait(0.8)
	_check("au bord de l'eau", Forest.near_water(_me().global_position) and not Forest.in_water(_me().global_position))
	var vu: Dictionary = await _aim(Vector3(rx, Forest.WATER_Y, rz - Forest.RIVER_HALF + 0.2))
	_check("viser l'eau (%s)" % [vu], vu.get("type", "") == "riviere")
	corps["soif"] = 40.0
	corps["intox"] = 0.0
	Net.request("tap", [-1])
	await _wait(0.3)
	_check("boire a la riviere", float(corps["soif"]) > 40.0)
	Net.request("tap", [int(_item("eau")["uid"])])
	await _wait(0.3)
	var e := _item("eau")
	_check("bouteille remplie a la riviere : pleine, d'une eau qu'il faudrait bouillir", int(e["etat"]["q"]) == 4 and e["etat"]["eau"] == "riviere")
	_goto(Vector3(rx, 0.3, rz))
	await _wait(1.0)
	var dans: Vector3 = _me().global_position
	_check("dans le lit, on a de l'eau aux mollets (y = %.2f)" % dans.y, dans.y < -0.2 and dans.y > -1.3 and Forest.in_water(dans))
	_check("on y patauge et on s'y entend", Forest.wade(dans) < 1.0 and Forest.noise_factor(dans) > 1.0)
	_goto(Vector3(0, 0.3, 0))
	await _wait(0.6)
	Net.request("tap", [-1])
	await _wait(0.2)

	# Un mort tourné vers le joueur, à 17 m : sous les arbres il ne le voit pas, sur la route si.
	var portee := 22.0 * (0.6 if Net.meteo == "brouillard" else 1.0)
	var dist := portee * 0.78
	var a := Forest.free_spot(Vector3(300.0, 0.0, -70.0))
	var b := a
	var pire := 1.0
	for k in 48:
		var c := a + Vector3(cos(k * TAU / 48.0), 0, sin(k * TAU / 48.0)) * dist
		if Forest.sight_factor(a, c) < pire:
			pire = Forest.sight_factor(a, c)
			b = Forest.free_spot(c)
	_check("sous les arbres, la vue porte moins loin (x %.2f)" % pire, portee * pire < dist * 0.95)
	_goto(a)
	await _wait(0.5)
	var z1: Dictionary = pop.spawn_zombie(b, 80.0 * Clock.HOUR)
	await _wait(0.6)
	var n1: Node3D = Net.world.actor_node(int(z1["id"]))
	_check("le mort a pris corps dans le bois", n1 != null)
	var vu_bois := false
	if n1 != null:
		for k in 8:
			n1.look_at(Vector3(a.x, n1.global_position.y, a.z))
			await _wait(0.25)
			vu_bois = vu_bois or n1._memory > 0.0
	_check("a %.0f m dans le bois, immobile, on n'est pas vu" % dist, not vu_bois)
	pop.hurt_zombie(int(z1["id"]), 1000.0)
	var r := Vector3(300.0, 0.0, 0.0)
	_goto(r)
	await _wait(0.5)
	var z2: Dictionary = pop.spawn_zombie(r + Vector3(dist, 0, 0), 80.0 * Clock.HOUR)
	await _wait(0.6)
	var n2: Node3D = Net.world.actor_node(int(z2["id"]))
	var vu_route := false
	if n2 != null:
		for k in 8:
			n2.look_at(Vector3(r.x, n2.global_position.y, r.z))
			await _wait(0.25)
			vu_route = vu_route or n2._memory > 0.0
	_check("a la meme distance sur la route, on est vu", vu_route)
	# Il vient : les troncs ne doivent pas l'arrêter quand on s'enfonce dans le bois.
	# (Les morts ne se ressemblent plus : celui-ci marche, entend bien, et n'est pas encore au plus bas.)
	z2.merge({"genre": "traine", "jambes": 0.0, "ouie": 1.2, "rapide": 1.15, "age": 40.0 * Clock.HOUR}, true)
	var fond := Forest.free_spot(Vector3(300.0, 0.0, -45.0))
	_goto(fond)
	var t := 0.0
	var proche := INF
	while t < 45.0 and proche > 3.0:
		await _wait(0.25)
		t += 0.25
		if int(t * 4.0) % 8 == 0:
			Net.server.noise(_me().global_position, 70.0)
		proche = ((z2["pos"] as Vector3) - _me().global_position).length()
	_check("le mort traverse le bois jusqu'au joueur sans rester coince (%.0f s, a %.1f m)" % [t, proche], proche <= 3.0)
	pop.hurt_zombie(int(z2["id"]), 1000.0)
	# En repartant, ce qui était posé loin est retiré.
	_goto(Vector3(0, 0.3, 0))
	await _wait(1.5)
	var reste := 0
	for id in Net.world_items:
		var type: String = Net.world_items[id]["type"]
		if Items.TYPES[type].has("foret") and (Net.world_items[id]["pos"] as Vector3).distance_to(ici) < 40.0:
			reste += 1
	_check("revenu en ville, la cueillette laissee au bois n'encombre plus le monde (%d)" % reste, reste == 0)


## Le point de cueillette mûr de ce type le plus proche d'ici.
func _spot_near(type: String, ici: Vector3) -> Dictionary:
	var best := {}
	var dmin := INF
	for s: Dictionary in Forest.spots_near(ici, 160.0):
		if s["type"] == type and Net.server.foret.ready_at(s) <= Net.server.time and not Net.server.foret.pris.has(int(s["id"])):
			var d := (s["pos"] as Vector3).distance_to(ici)
			if d < dmin:
				dmin = d
				best = s
	return best


## Sur le pas de la porte, tourné vers la rue.
func _vue_rue() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	var p := Layout.doorstep(home, 2.0)
	_goto(Vector3(p.x, 0.2, p.z))
	_me().rotation.y = PI if float(home["dir"]) > 0.0 else 0.0
	await _wait(25.0)
	await _shot()


# --- Outils ---

## Tourne le regard du joueur vers un point et renvoie ce qu'il vise.
func _aim(point: Vector3) -> Dictionary:
	var me := _me()
	var d: Vector3 = point - (me._camera as Camera3D).global_position
	me.rotation.y = atan2(-d.x, -d.z)
	me._head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().physics_frame
	await get_tree().physics_frame
	return me._looked()


func _host_only() -> bool:
	_check("ce scenario se lance chez l'hote", Net.server != null)
	return Net.server != null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _me() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("local_player") as CharacterBody3D


## Remet un personnage à cette place (sa fiche et son corps), sans rien changer d'autre.
func _tenir(id: int, pos: Vector3) -> void:
	var a: Dictionary = Net.server.pop.actors.get(id, {})
	if a.is_empty():
		return
	a["pos"] = Vector3(pos.x, 0.0, pos.z)
	var n: Node = Net.world.actor_node(id)
	if n != null:
		n.global_position = Vector3(pos.x, n.global_position.y, pos.z)


func _goto(pos: Vector3) -> void:
	_me().global_position = Vector3(pos.x, maxf(pos.y, 0.2), pos.z)
	_me().velocity = Vector3.ZERO


## Id de l'objet au sol de ce type le plus proche, ou -1.
func _find(type: String) -> int:
	var best := -1
	var dmin := INF
	for id in Net.world_items:
		if Net.world_items[id]["type"] == type:
			var d := (Net.world_items[id]["pos"] as Vector3).distance_squared_to(_me().global_position)
			if d < dmin:
				dmin = d
				best = id
	return best


func _shop_item() -> int:
	for id in Net.world_items:
		var def: Dictionary = Net.world_items[id]
		if def.get("vente", false) and absf((def["pos"] as Vector3).x) < 60.0:
			return id
	return -1


func _item(type: String) -> Dictionary:
	for it in Net.inventory:
		if it["type"] == type:
			return it
	return {}


## Prend un objet de ce type : celui qui traîne à vue dans le bâtiment où l'on est ; sinon on
## fouille les meubles du bâtiment ; sinon on va chercher le plus proche, où qu'il soit.
func _take(type: String) -> bool:
	var id := _find(type)
	var ici := Layout.building_at(_me().global_position)
	if not ici.is_empty() and (id < 0 or not Layout.inside(ici, Net.world_items[id]["pos"])):
		for i in Layout.furniture(ici).size():
			var key := Layout.store_key(int(ici["id"]), i)
			if Layout.store_at(key).is_empty():
				continue
			await _open(key)
			var e := _stored(type)
			if not e.is_empty():
				Net.request("store_take", [int(e["uid"]), "auto", 0, 0, false, Grid.PANTALON, 0])
				await _wait(0.35)
				Net.world.hud.inventory.close()
				await _wait(0.15)
				return not _item(type).is_empty()
		Net.world.hud.inventory.close()
		await _wait(0.15)
	if id < 0:
		return false
	var pos: Vector3 = Net.world_items[id]["pos"]
	_goto(Vector3(pos.x, 0.2, pos.z + (0.9 if pos.z < 0.0 else -0.9) * (1.0 if absf(pos.z) > 8.0 else -1.0)))
	await _wait(0.25)
	Net.request_pickup(id)
	await _wait(0.35)
	return not _item(type).is_empty()


## Fait "n" fois un geste dans le cadre de travail, comme le ferait une main à la souris.
func _strokes(ui: Control, geste: String, n: int) -> void:
	var cadre: Rect2 = ui.pad_rect()
	var t := 100.0
	for i in n:
		var a := cadre.position + Vector2(cadre.size.x * 0.5, 30.0)
		var b := a + Vector2(0.0, 180.0)
		var duree := 0.12
		if geste == "tailler":
			a = cadre.position + Vector2(40.0, 60.0)
			b = a + Vector2(200.0, 60.0)
			duree = 0.5
		ui.press_left(a, t)
		for k in range(1, 10):
			ui.work_move(a.lerp(b, k / 10.0), t + duree * k / 10.0)
		ui.release_left(b, t + duree)
		t += 1.0
		await get_tree().process_frame


## Se bat contre un zombie : lui faire face, frapper quand il est à portée, reculer quand il arme.
func _fight(id: int, max_seconds: float) -> bool:
	var me := _me()
	var t := 0.0
	while t < max_seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not Net.actors.has(id) or Net.actors[id]["mode"] == "dead":
			return true
		var zpos: Vector3 = Net.actors[id]["pos"]
		var to := zpos - me.global_position
		to.y = 0.0
		me.rotation.y = atan2(-to.x, -to.z)
		# Un mort à terre (sonné, ou rampant) se frappe de haut en bas.
		var node: Node = Net.world.actor_node(id)
		me._head.rotation.x = atan2(0.3 - 1.6, maxf(0.3, to.length())) if node != null and node.is_lying() else 0.0
		if Net.actors[id]["mode"] == "attack" and to.length() < 2.6:
			me.global_position -= to.normalized() * 0.08
		elif to.length() <= 2.1:
			me._try_attack()
	print("TEST   (il vit encore : %s, a %.1f m, vie %.0f, joueur %d)" % [Net.actors[id]["mode"], (Net.actors[id]["pos"] as Vector3).distance_to(me.global_position), float(Net.actors[id]["hp"]), Net.health])
	return false


func _check(label: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("TEST %s : %s" % [label, "OK" if ok else "ECHEC"])


func _timeout() -> void:
	print("TEST delai depasse : ECHEC")
	get_tree().quit(maxi(_failed, 1) + 100)

# --- Les meubles : fouiller, prendre, ranger ---

## Un endroit où se tenir devant un meuble : contre lui, dans le bâtiment, hors des autres
## meubles et des cloisons, du côté du milieu de la pièce si possible.
func _devant(key: int) -> Vector3:
	var m := Layout.store_at(key)
	var b: Dictionary = m["b"]
	var size: Vector3 = m["f"]["size"]
	var p: Vector3 = m["f"]["pos"]
	var obstacles := Layout.partitions(b)
	for g: Dictionary in Layout.furniture(b):
		obstacles.append([g["size"], g["pos"]])
	var vers: Vector3 = (b["c"] as Vector3) - p
	var cotes := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	cotes.sort_custom(func(u: Vector3, v: Vector3) -> bool: return u.dot(vers) > v.dot(vers))
	for d: Vector3 in cotes:
		var c := p + d * ((size.x if d.x != 0.0 else size.z) / 2.0 + 0.7)
		var libre := Layout.inside(b, c, -0.45)
		for o: Array in obstacles:
			if absf(c.x - (o[1] as Vector3).x) < (o[0] as Vector3).x / 2.0 + 0.25 and absf(c.z - (o[1] as Vector3).z) < (o[0] as Vector3).z / 2.0 + 0.25:
				libre = false
		if libre:
			return Vector3(c.x, 0.2, c.z)
	return Layout.standing_spot(b, 0) + Vector3(0, 0.2, 0)


## Numéro du premier meuble de ce genre dans un bâtiment, ou -1.
func _meuble(b: Dictionary, genre: String) -> int:
	var meubles := Layout.furniture(b)
	for i in meubles.size():
		if Containers.genre(meubles[i]) == genre:
			return Layout.store_key(int(b["id"]), i)
	return -1


## Ouvre un meuble comme le ferait un joueur : se placer devant, le demander à l'hôte, attendre
## d'en avoir tout vu ("tout" à faux : seulement qu'il s'ouvre). Renvoie ce qu'on y voit.
func _open(key: int, tout := true) -> Array:
	if Layout.store_at(key).is_empty():
		return []
	_goto(_devant(key))
	await _wait(0.25)
	Net.request("open_store", [key])
	var t := 0.0
	while t < 12.0 and (int(Net.store.get("key", -1)) != key or (tout and Net.store.get("reste", true))):
		await _wait(0.1)
		t += 0.1
	if int(Net.store.get("key", -1)) != key:
		return []
	return Net.store.get("items", [])


func _stored(type: String) -> Dictionary:
	for e: Dictionary in Net.store.get("items", []):
		if e["type"] == type:
			return e
	return {}


## Attend que l'hôte ait répondu : le meuble ouvert est de nouveau à jour.
func _settle() -> void:
	await _wait(0.4)


## Fouiller chez soi : viser, ouvrir, attendre, prendre, ranger, s'éloigner, revenir. Puis le
## frigo, l'épicerie, et chez l'hôte : un second joueur sur le même meuble, les pillards, la bombe.
func _fouille() -> void:
	var ui: Control = Net.world.hud.inventory
	var home := Layout.building(Layout.PLAYER_HOME)
	var placard := _meuble(home, "placard")
	var frigo := _meuble(home, "frigo")
	_check("chez soi : un placard et un frigo", placard >= 0 and frigo >= 0)
	_check("ce qui est range ne traine pas a vue", _find("conserve") < 0 or Layout.building_at(Net.world_items[_find("conserve")]["pos"]).get("id", -1) != Layout.PLAYER_HOME)

	# Viser le placard : une invite, rien de plus. E l'ouvre.
	_goto(_devant(placard))
	await _wait(0.4)
	var vu: Dictionary = await _aim(Layout.store_at(placard)["f"]["pos"])
	_check("viser le placard (%s)" % [vu], vu.get("kind", "") == "furniture" and Layout.store_key(int(vu.get("building", -1)), int(vu.get("meuble", -1))) == placard)
	Net.world.hud.show_target(vu, false)
	_check("l'invite : « %s »" % Net.world.hud._prompt.text, Net.world.hud._prompt.text == "[E] Fouiller le placard")
	_check("ferme tant qu'on n'a rien demande", Net.store.is_empty() and not ui.visible)
	_me()._interact(vu, false)
	await _wait(0.25)
	_check("E : le placard s'ouvre a cote de l'inventaire", ui.visible and int(Net.store.get("key", -1)) == placard and Net.store.get("genre", "") == "placard")
	_check("ca s'entend", _events.has("fouille"))
	_check("on ne voit rien tout de suite", (Net.store.get("items", [1]) as Array).is_empty() and Net.store.get("reste", false))
	var tailles := []
	var t := 0.25
	while Net.store.get("reste", false) and t < 10.0:
		await _wait(0.1)
		t += 0.1
		var n: int = (Net.store.get("items", []) as Array).size()
		if tailles.is_empty() or tailles[-1] != n:
			tailles.append(n)
	_check("le contenu se decouvre peu a peu (%s)" % [tailles], tailles.size() >= 4 and tailles[-1] == 4)
	_check("en quelques secondes (%.1f s)" % t, t > 1.5 and t < 6.0)
	_check("conserve, pain, couteau et casserole", not _stored("conserve").is_empty() and not _stored("pain").is_empty() and not _stored("couteau").is_empty() and not _stored("casserole").is_empty())
	_check("la colonne du meuble tient dans le panneau", ui._panel_rect().encloses(ui._store_comps()[-1]) and ui._middle_rect().end.x < (ui._store_comps()[0] as Rect2).position.x)
	_check("l'infobulle dit ce que c'est, sans chiffrer le poids", ui._store_label(_stored("conserve")).contains("Boîte de conserve") and not ui._store_label(_stored("conserve")).contains("kg"))

	# Prendre : à la souris, du placard vers une poche ; puis par le clic droit.
	var c := _stored("conserve")
	ui.press_left(ui.store_cell_center(int(c["poche"]), int(c["x"]), int(c["y"])))
	var libre := 1 if int(_item("telephone").get("poche", 0)) == 0 else 0    # la poche où n'est pas le téléphone
	ui.release_left(ui.cell_center(Grid.PANTALON, libre, 0, 0))
	await _settle()
	_check("souris : conserve glissee du placard a la poche du pantalon", int(_item("conserve").get("dans", -9)) == Grid.PANTALON and int(_item("conserve").get("poche", -1)) == libre and _stored("conserve").is_empty())
	var k := _stored("couteau")
	ui.press_right(ui.store_cell_center(int(k["poche"]), int(k["x"]), int(k["y"])))
	_check("clic droit : « Prendre »", ui._menu.size() == 1 and ui._menu[0]["label"] == "Prendre")
	ui.press_left(ui._menu_pos + Vector2(10, 10))
	await _settle()
	_check("le couteau va dans la main", _item("couteau").get("slot", "") == "main" and _stored("couteau").is_empty())

	# Ranger : glisser depuis une poche vers le meuble, puis déplacer à l'intérieur.
	var tel := _item("telephone")
	_check("un telephone en poche au depart", tel.get("slot", "") == "poche")
	ui.press_left(ui.cell_center(int(tel["dans"]), int(tel["poche"]), int(tel["x"]), int(tel["y"])))
	ui.release_left(ui.store_cell_center(1, 2, 2))
	await _settle()
	var range_ := _stored("telephone")
	_check("souris : telephone range dans le compartiment de droite, en (2,2)", _item("telephone").is_empty() and int(range_.get("poche", -1)) == 1 and int(range_.get("x", -1)) == 2 and int(range_.get("y", -1)) == 2)
	ui.press_left(ui.store_cell_center(1, 2, 2))
	ui.release_left(ui.store_cell_center(1, 0, 0))
	await _settle()
	_check("souris : deplace dans le meuble, en (0,0)", int(_stored("telephone").get("x", -1)) == 0 and int(_stored("telephone").get("y", -1)) == 0)
	var pain := _stored("pain")
	Net.request("store_move", [int(_stored("telephone")["uid"]), int(pain["poche"]), int(pain["x"]), int(pain["y"]), false])
	Net.request("store_take", [999999, "auto", 0, 0, false, Grid.PANTALON, 0])
	Net.request("store_put", [999999, 0, 0, 0, false])
	Net.request("store_move", [int(pain["uid"]), 7, 0, 0, false])
	await _settle()
	_check("chevauchement, objet ou compartiment qui n'existe pas : refuse", int(_stored("telephone").get("poche", -1)) == 1 and int(_stored("pain")["poche"]) == int(pain["poche"]) and (Net.store["items"] as Array).size() == 3)
	ui.press_right(ui.cell_center(Grid.PANTALON, libre, 0, 0))
	_check("clic droit sur ce qu'on porte : « Mettre dans le placard »", ui._menu.any(func(e: Dictionary) -> bool: return e["label"] == "Mettre dans le placard"))
	ui.press_left(Vector2(5, 5))

	# S'éloigner : tout se referme. De loin, on n'ouvre rien.
	_goto(Layout.doorstep(home, -1.0))
	await _wait(0.6)
	_check("on s'eloigne : le placard se referme, et l'inventaire avec", Net.store.is_empty() and not ui.visible)
	Net.request("open_store", [placard])
	Net.request("open_store", [-4])
	Net.request("open_store", [Layout.store_key(Layout.PLAYER_HOME, 0)])
	await _settle()
	_check("de loin, ou sur un meuble qui ne s'ouvre pas : rien", Net.store.is_empty())

	# Revenir : tout y est, et ce qu'on a déjà fouillé se voit d'emblée.
	var revus: Array = await _open(placard, false)
	_check("revenu : deja fouille, tout se voit d'emblee (%d objets)" % revus.size(), revus.size() == 3)
	_check("le telephone range est toujours la, a sa place", int(_stored("telephone").get("poche", -1)) == 1 and int(_stored("telephone").get("x", -1)) == 0)
	Net.request("store_take", [int(_stored("pain")["uid"]), "auto", 0, 0, false, Grid.PANTALON, 0])
	await _settle()
	_check("pain pris", not _item("pain").is_empty())
	ui.close()
	await _settle()
	_check("fermer l'inventaire referme le meuble", Net.store.is_empty())

	# Le frigo : la bouteille d'eau y attend ; le pain qu'on y range se garde.
	var au_frais: Array = await _open(frigo)
	_check("au frigo : la bouteille d'eau (%d objet)" % au_frais.size(), au_frais.size() == 1 and not _stored("eau").is_empty())
	Net.world.hud.show_target(await _aim(Layout.store_at(frigo)["f"]["pos"]), false)
	Net.request("store_put", [int(_item("pain")["uid"]), -1, 0, 0, false])
	await _settle()
	_check("pain range au frigo", _item("pain").is_empty() and not _stored("pain").is_empty())
	var avant := float(_stored("pain")["etat"]["frais"])
	var t0 := Net.time
	if Net.server != null:
		Net.server.time_factor = 40.0
	await _wait(5.0)
	if Net.server != null:
		Net.server.time_factor = 1.0
	ui.close()
	await _settle()
	await _open(frigo)
	var gagne := float(_stored("pain")["etat"]["frais"]) - avant
	var passe := Net.time - t0
	_check("avec du courant, le pain du frigo se garde (%.0f min passees, %.0f min gagnees)" % [passe / 60.0, gagne / 60.0], gagne > passe * 0.5 and gagne < passe + (0.0 if Net.server != null else 60.0))    # chez un client, l'heure arrive par à-coups

	# L'épicerie : ce qui est en rayon se paie tant que la vie est normale.
	var epicerie := Layout.nearest_building("magasin", Vector3.ZERO)
	var argent := int(Net.status.get("argent", 0))
	var achete := false
	for i in Layout.furniture(epicerie).size():
		var key := Layout.store_key(int(epicerie["id"]), i)
		for e: Dictionary in await _open(key):
			if not achete and e.get("vente", false) and int(Items.TYPES[e["type"]].get("prix", 0)) > 0 and not Items.is_weapon(e["type"]):
				_check("en rayon : l'infobulle donne le prix", ui._store_label(e).contains("€"))
				Net.request("store_take", [int(e["uid"]), "auto", 0, 0, false, Grid.PANTALON, 0])
				await _settle()
				achete = int(Net.status.get("argent", 0)) == argent - int(Items.TYPES[e["type"]]["prix"])
		if achete:
			break
	_check("a l'epicerie, prendre en rayon coute son prix (%d -> %d)" % [argent, int(Net.status.get("argent", 0))], achete)
	ui.close()
	await _settle()

	if Net.server != null:
		await _fouille_hote(placard, frigo)
	_goto(Layout.player_spawn(1))
	await _wait(1.0)


## Ce que seul l'hôte peut vérifier : la coupure de courant, deux joueurs sur un meuble, le
## trait Fouineur, le noir, les pillards, la bombe.
func _fouille_hote(placard: int, frigo: int) -> void:
	var server = Net.server
	var home := Layout.building(Layout.PLAYER_HOME)
	# Sans courant, porte fermée : le pain du frigo tourne plus vite qu'à l'air.
	var pain: Dictionary = Containers.find(server.stores[frigo], int(_open_find(server.stores[frigo], "pain")))
	var avant := float(pain["etat"]["frais"])
	server.flags["courant"] = false
	server._keep_cold(3600.0)
	_check("sans courant, le frigo ferme gate plus vite (%.0f min perdues en une heure)" % ((avant - float(pain["etat"]["frais"])) / 60.0), float(pain["etat"]["frais"]) < avant)
	server.flags["courant"] = true
	server._keep_cold(3600.0)
	_check("le courant revenu, il conserve de nouveau", float(pain["etat"]["frais"]) > avant)

	# Un second joueur sur le même placard : l'hôte arbitre, le premier servi a l'objet.
	Net.players[2] = {"name": "Bis", "weapon": "", "dead": false}
	server.player_data("Bis")
	Net.states[2] = {"pos": _devant(placard), "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
	await _open(placard)
	server.open_store(2, placard)
	_check("deux joueurs fouillent le meme placard", server._sessions.has(1) and server._sessions.has(2) and int(server._sessions[2]["key"]) == placard)
	var casserole := int(_stored("casserole")["uid"])
	server.store_take(2, casserole, "auto", 0, 0, false, Grid.PANTALON, 0)
	await _settle()
	_check("l'autre prend la casserole : elle disparait sous mes yeux", _stored("casserole").is_empty() and server.players["Bis"]["items"].any(func(it: Dictionary) -> bool: return int(it["uid"]) == casserole))
	Net.request("store_take", [casserole, "auto", 0, 0, false, Grid.PANTALON, 0])
	await _settle()
	_check("trop tard pour moi : un seul l'a", _item("casserole").is_empty())
	var veste := {}
	for it: Dictionary in server.players["Bis"]["items"]:
		if it["type"] == "veste":
			veste = it
	server.store_put(2, int(veste.get("uid", -1)), 0, 0, 0, false)
	await _settle()
	_check("ce qu'il range, je le vois aussitot", not _stored("veste").is_empty())
	Net.states[2]["pos"] = Vector3(0, 0, 0)
	await _wait(0.3)
	_check("il s'eloigne : c'est referme pour lui, pas pour moi", not server._sessions.has(2) and server._sessions.has(1))
	Net.players.erase(2)
	Net.states.erase(2)
	Net.world.hud.inventory.close()
	await _settle()

	# Le noir et l'habitude : une étagère d'un voisin, fouillée de jour puis à tâtons.
	var voisin := Layout.building(1)
	var etagere := _meuble(voisin, "etagere")
	var n: int = (server.stores.get(etagere, []) as Array).size()
	_check("l'etagere du voisin contient quelque chose (%d)" % n, n >= 2)
	var t := Time.get_ticks_msec()
	await _open(etagere)
	var de_jour := (Time.get_ticks_msec() - t) / 1000.0
	Net.world.hud.inventory.close()
	await _settle()
	server.fouilles.erase(etagere)
	var heure: float = server.time
	server.time = Clock.DAY + 2.0 * Clock.HOUR
	server.flags["courant"] = false
	t = Time.get_ticks_msec()
	await _open(etagere)
	var de_nuit := (Time.get_ticks_msec() - t) / 1000.0
	Net.world.hud.inventory.close()
	await _settle()
	_check("la nuit, sans courant ni lampe, la fouille est plus lente (%.1f s de jour, %.1f s a tatons)" % [de_jour, de_nuit], de_nuit > de_jour * 1.4)
	server.fouilles.erase(etagere)
	server.flags["courant"] = true
	server.time = heure
	server.players[Net.my_name]["profil"]["traits"] = ["fouineur"]
	t = Time.get_ticks_msec()
	await _open(etagere)
	var fouineur := (Time.get_ticks_msec() - t) / 1000.0
	server.players[Net.my_name]["profil"]["traits"] = []
	Net.world.hud.inventory.close()
	await _settle()
	_check("le fouineur va plus vite (%.1f s)" % fouineur, fouineur < de_jour - 0.2)

	# Les pillards vident aussi les meubles ; la bombe détruit ce qui était rangé.
	var total := func(b: Dictionary) -> int:
		var somme := 0
		for id in server.items:
			if Layout.inside(b, server.items[id]["pos"]):
				somme += 1
		for key: int in server._store_keys(int(b["id"])):
			somme += (server.stores[key] as Array).size()
		return somme
	var range_total := func(b: Dictionary) -> int:
		var somme := 0
		for key: int in server._store_keys(int(b["id"])):
			somme += (server.stores[key] as Array).size()
		return somme
	var cible := Layout.nearest_building("superette", Vector3(520, 0, 0))
	var a0: int = total.call(cible)
	var r0: int = range_total.call(cible)
	for i in 10:
		server._loot_building(int(cible["id"]))
	_check("dix pillages a la superette : dix objets de moins (%d -> %d), pris aussi dans les meubles (%d -> %d)" % [a0, total.call(cible), r0, range_total.call(cible)],
		total.call(cible) == a0 - 10 and range_total.call(cible) < r0)
	var r1: int = range_total.call(cible)
	server.strike(cible["c"], int(cible["id"]))
	await _wait(0.3)
	_check("une bombe sur la superette : ce qui etait range est en grande partie perdu (%d -> %d)" % [r1, range_total.call(cible)], Net.ruins.has(int(cible["id"])) and range_total.call(cible) < r1 * 0.6)
	server.save()


func _open_find(contenu: Array, type: String) -> int:
	for e: Dictionary in contenu:
		if e["type"] == type:
			return int(e["uid"])
	return -1


## Après "fouille" et relance de l'hôte : ce qu'on a rangé est resté rangé.
func _fouille_suite() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	var placard := _meuble(home, "placard")
	var frigo := _meuble(home, "frigo")
	_check("conserve toujours en poche, couteau toujours en main", _item("conserve").get("slot", "") == "poche" and _item("couteau").get("slot", "") == "main")
	var revus: Array = await _open(placard, false)
	_check("le placard se rouvre d'emblee : il a deja ete fouille (%d objets)" % revus.size(), revus.size() >= 1 and not _stored("telephone").is_empty())
	_check("le telephone est toujours a sa place", int(_stored("telephone").get("poche", -1)) == 1 and int(_stored("telephone").get("x", -1)) == 0 and int(_stored("telephone").get("y", -1)) == 0)
	_check("la conserve et le couteau pris n'y sont pas revenus", _stored("conserve").is_empty() and _stored("couteau").is_empty())
	await _open(frigo)
	_check("au frigo : l'eau, et le pain qu'on y a range", not _stored("eau").is_empty() and not _stored("pain").is_empty())
	_check("le pain y est encore bon", not Items.is_spoiled(_stored("pain").get("etat", {}), Net.time))
	Net.world.hud.inventory.close()
	await _settle()


## Capture : le placard de la maison ouvert à côté de l'inventaire.
func _vue_fouille() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	if Net.server != null:
		var moi: Dictionary = Net.server.players[Net.my_name]
		for type: String in ["sac_ecole", "bandage", "lampe", "barre", "piles", "briquet", "riz"]:
			Net.server._give(moi, type, {}, 1)
		# Un placard un peu garni, pour l'image.
		var contenu: Array = Net.server.stores[_meuble(home, "placard")]
		for type: String in ["riz", "soda", "allumettes", "bouteille", "ouvre_boite", "conserve"]:
			var spot := Containers.find_spot("placard", contenu, type, Grid.AUCUN, 1)
			if not spot.is_empty():
				var e := {"uid": Net.server.next_id, "type": type, "etat": Items.new_state(type, Net.server.time)}
				Net.server.next_id += 1
				e.merge(spot)
				contenu.append(e)
		Net.server._send_status(1)
	await _wait(1.0)
	var placard := _meuble(home, "placard")
	_goto(_devant(placard))
	await _wait(0.5)
	var vu: Dictionary = await _aim(Layout.store_at(placard)["f"]["pos"])
	_me()._interact(vu, false)
	var t := 0.0
	while t < 60.0 and (Net.store.is_empty() or Net.store.get("reste", true)):
		await _wait(0.2)
		t += 0.2
	var ui: Control = Net.world.hud.inventory
	Net.request("store_take", [int(_stored("couteau").get("uid", -1)), "main", 0, 0, false, Grid.PANTALON, 0])
	await _wait(0.5)
	if not _stored("pain").is_empty():
		ui._mouse = ui._store_item_rect(_stored("pain")).get_center()
	ui.queue_redraw()
	await _wait(0.5)
	await _shot()


# --- Les morts en nombre, les fenêtres ---

func _centre_de(fiches: Array) -> Vector3:
	var c := Vector3.ZERO
	for a: Dictionary in fiches:
		c += a["pos"]
	return c / float(maxi(1, fiches.size()))


## Un mort tout simple pour un essai : traînant, vieux, d'une solidité choisie.
func _mort_simple(pos: Vector3, hp: float, genre := "traine") -> Dictionary:
	var z: Dictionary = Net.server.pop.spawn_zombie(pos, 80.0 * Clock.HOUR, genre)
	z["hp"] = hp
	z["hp_max"] = hp
	z["vue"] = 1.0
	z["ouie"] = 1.0
	z["rapide"] = 1.0
	z["jambes"] = hp * Horde.LEGS_LIMIT if genre == "rampant" else 0.0
	return z


## Se bat en visant une hauteur précise sur le mort (1,7 m : la tête ; 1,1 m : le corps) ; un mort
## à terre se frappe vers le bas. Renvoie le nombre de coups qui ont porté, ou -1 s'il vit encore.
func _frapper(id: int, hauteur: float, max_seconds: float) -> int:
	var me := _me()
	var avant := _actor_events.count([id, "touche"])
	var t := 0.0
	while t < max_seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not Net.actors.has(id) or Net.actors[id]["mode"] == "dead":
			return _actor_events.count([id, "touche"]) - avant + 1
		var node: Node = Net.world.actor_node(id)
		var zpos: Vector3 = Net.actors[id]["pos"]
		var to := zpos - me.global_position
		to.y = 0.0
		me.rotation.y = atan2(-to.x, -to.z)
		if to.length() > 3.0 and Engine.get_physics_frames() % 120 == 0:
			Net.server.noise(me.global_position, 25.0)    # qu'il vienne
		var vise := 0.3 if node != null and node.is_lying() else hauteur
		me._head.rotation.x = atan2(vise - 1.6, maxf(0.3, to.length()))
		if Net.actors[id]["mode"] == "attack" and to.length() < 2.6:
			me.global_position -= to.normalized() * 0.08
		elif to.length() <= 2.0:
			me._try_attack()
		elif to.length() < 3.0 and node != null and node.is_lying():
			# Jeté à terre un peu trop loin pour la batte : on fait le pas qui manque (sans cela,
			# ni lui ni le joueur ne bougeaient plus, et le combat n'aboutissait jamais).
			me.global_position += to.normalized() * 0.04
	print("TEST   (il vit encore : %s, a %.1f m, vie %.0f, joueur %d)" % [Net.actors[id]["mode"], (Net.actors[id]["pos"] as Vector3).distance_to(me.global_position), float(Net.actors[id]["hp"]), Net.health])
	return -1


func _horde() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var moi := Net.my_id()
	_check("batte ramassee", await _take("batte"))
	_goto(Vector3(0, 0.2, 0))
	await _wait(0.3)

	# Un grand bruit, loin de tout joueur : le groupe se met en route, sans corps, en données.
	var groupe := []
	for i in 6:
		var z := _mort_simple(Vector3(150.0 + float(i % 3) * 2.5, 0.0, -3.0 + float(i / 3) * 4.0), 100.0)
		z["age"] = 30.0 * Clock.HOUR
		groupe.append(z)
	var temoin := _mort_simple(Vector3(420.0, 0.0, 0.0), 100.0)
	await _wait(0.6)
	var sans_corps := 0
	for z: Dictionary in groupe:
		if Net.world.actor_node(int(z["id"])) == null and not z["corps"]:
			sans_corps += 1
	_check("six morts loin du joueur, sans corps (%d)" % sans_corps, sans_corps == 6)
	var bruit := Vector3(95.0, 0.0, 0.0)
	var d0 := _centre_de(groupe).distance_to(bruit)
	Net.server.noise(bruit, 90.0)
	var appeles := 0
	for z: Dictionary in groupe:
		if z["mode"] == "chase":
			appeles += 1
	_check("un grand bruit a soixante metres : tous l'entendent (%d sur 6)" % appeles, appeles == 6)
	_check("un mort a trois cents metres n'entend rien", temoin["mode"] != "chase")
	await _wait(10.0)
	var d1 := _centre_de(groupe).distance_to(bruit)
	_check("dix secondes plus tard le groupe s'est rapproche du bruit (%.0f m -> %.0f m)" % [d0, d1], d1 < d0 - 9.0)
	var ecart := 0.0
	for z: Dictionary in groupe:
		ecart = maxf(ecart, (z["pos"] as Vector3).distance_to(_centre_de(groupe)))
	_check("il est reste groupe (%.0f m)" % ecart, ecart < 12.0)
	for z: Dictionary in groupe + [temoin]:
		pop.actors.erase(int(z["id"]))

	# Il perd le joueur : il va au dernier endroit où il l'a perçu, et cherche là.
	var z1 := _mort_simple(Vector3(13.0, 0.0, 0.0), 100.0)
	await _wait(1.0)
	var n1: Node = Net.world.actor_node(int(z1["id"]))
	_check("un mort prend corps dans la rue", n1 != null)
	if n1 == null:
		return
	Net.server.noise(_me().global_position, 30.0)
	var t := 0.0
	while n1._target != moi and t < 8.0:
		await _wait(0.2)
		t += 0.2
	_check("il a vu le joueur (%.1f s)" % t, n1._target == moi)
	var vu: Vector3 = Net.states[moi]["pos"]
	_goto(Vector3(-46.0, 0.2, 0.0))
	t = 0.0
	while (z1["pos"] as Vector3).distance_to(Vector3(vu.x, 0.0, vu.z)) > 1.6 and t < 25.0:
		await _wait(0.2)
		t += 0.2
	var arrive := (z1["pos"] as Vector3).distance_to(Vector3(vu.x, 0.0, vu.z))
	_check("le joueur disparu, il va la ou il l'a vu en dernier (%.1f m, %.0f s)" % [arrive, t], arrive <= 1.6)
	t = 0.0
	while n1._search <= 0.0 and t < 12.0:
		await _wait(0.2)
		t += 0.2
	await _wait(0.3)
	_check("arrive, il cherche sur place (%.0f s)" % t, n1._search > 0.0 and n1._target == 0)
	await _wait(2.0)
	_check("il ne sait pas ou est le joueur", (z1["pos"] as Vector3).distance_to(Vector3(vu.x, 0.0, vu.z)) < 6.0)
	n1.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	await _wait(0.3)
	_check("un grand coup a la tete : mort", z1["mode"] == "dead")

	# La tête ou le corps : deux morts pareils, l'un frappé au corps, l'autre à la tête.
	_goto(Vector3(-46.0, 0.2, 0.0))
	var z2 := _mort_simple(Vector3(-38.0, 0.0, 0.0), 180.0)
	await _wait(1.0)
	var au_corps := await _frapper(int(z2["id"]), 1.1, 40.0)
	_check("abattu de coups au corps (%d coups)" % au_corps, au_corps > 0)
	_goto(Vector3(-46.0, 0.2, 4.0))
	var z3 := _mort_simple(Vector3(-38.0, 0.0, 4.0), 180.0)
	await _wait(1.0)
	var a_la_tete := await _frapper(int(z3["id"]), 1.7, 40.0)
	_check("abattu de coups a la tete (%d coups)" % a_la_tete, a_la_tete > 0)
	_check("la tete : moins de coups que le corps (%d contre %d)" % [a_la_tete, au_corps], a_la_tete > 0 and a_la_tete < au_corps)
	_check("leurs corps restent au sol", pop.actors.has(int(z2["id"])) and pop.actors.has(int(z3["id"])) and Net.world.actor_node(int(z3["id"])) != null)

	# Un rampant : au ras du sol, lent, et un coup porté à hauteur d'homme passe au-dessus.
	_goto(Vector3(-46.0, 0.2, -4.0))
	var z4 := _mort_simple(Vector3(-40.0, 0.0, -4.0), 60.0, "rampant")
	await _wait(1.0)
	var n4: Node = Net.world.actor_node(int(z4["id"]))
	_check("un rampant prend corps, a terre", n4 != null and n4.is_lying() and n4._lying)
	Net.server.noise(_me().global_position, 20.0)
	var depart: Vector3 = z4["pos"]
	await _wait(4.0)
	var fait := depart.distance_to(z4["pos"])
	_check("il se traine vers le joueur, lentement (%.1f m en 4 s)" % fait, fait > 0.4 and fait < 4.5 and (z4["pos"] as Vector3).x < depart.x)
	t = 0.0
	while (z4["pos"] as Vector3).distance_to(Vector3(-46.0, 0.0, -4.0)) > 1.6 and t < 12.0:
		await _wait(0.2)
		t += 0.2
	await _aim((z4["pos"] as Vector3) + Vector3(0, 1.6, 0))
	_me()._next_attack = 0.0
	Net.server._last_attack.erase(moi)
	_me()._try_attack()
	await _wait(0.4)
	_check("un coup a hauteur d'homme passe au-dessus de lui", float(z4["hp"]) == 60.0)
	var au_sol := await _frapper(int(z4["id"]), 0.3, 30.0)
	_check("frappe vers le bas, il meurt (%d coups)" % au_sol, au_sol > 0)

	# Jeté à terre, un mort se relève.
	_goto(Vector3(-60.0, 0.2, 0.0))
	var z5 := _mort_simple(Vector3(-52.0, 0.0, 0.0), 100.0)
	await _wait(1.0)
	var n5: Node = Net.world.actor_node(int(z5["id"]))
	z5["terre"] = 3.0
	z5["mode"] = "down"
	await _wait(1.0)
	_check("un mort a terre ne bouge plus", n5 != null and n5.mode == "down" and n5.is_lying() and Net.actors[int(z5["id"])]["mode"] == "down")
	await _wait(3.5)
	_check("puis il se releve", n5.mode != "down" and z5["mode"] != "dead" and not n5.is_lying())
	n5.hurt(999.0, _me().global_position, 0.0, moi, "tete")


## Les fenêtres de la maison des joueurs qui servent aux essais : celle du pignon ouest (brisée,
## enjambée), celle du pignon est (barricadée), les deux de façade (rideau ; vitre cognée).
func _fen(nom: String) -> Dictionary:
	var c: Vector3 = Layout.building(Layout.PLAYER_HOME)["c"]
	var facade := []
	var ouest := {}
	var est := {}
	for w: Dictionary in Windows.of_building(Layout.PLAYER_HOME):
		if w["le_long"] == "x" and float((w["n"] as Vector3).z) == float(Layout.building(Layout.PLAYER_HOME)["dir"]):
			facade.append(w)
		elif w["le_long"] == "z" and (w["pos"] as Vector3).x < c.x:
			ouest = w
		elif w["le_long"] == "z":
			est = w
	match nom:
		"ouest":
			return ouest
		"est":
			return est
		"rideau":
			return facade[0] if facade.size() > 0 else {}
	return facade[1] if facade.size() > 1 else {}


func _grille_de(b: Dictionary) -> RefCounted:
	var c: Vector3 = b["c"]
	for z: Dictionary in Net.world._grids:
		if (z["rect"] as Rect2).has_point(Vector2(c.x, c.z)):
			return z["grid"]
	return null


func _fen_etat(w: Dictionary) -> Dictionary:
	return Windows.state(Net.windows, int(w["id"]))


func _pres(w: Dictionary, cote: float, recul := 0.0) -> void:
	var p := Windows.landing(w, cote) + (w["n"] as Vector3) * (cote * recul)
	_goto(Vector3(p.x, 0.2, p.z))


func _oeil(w: Dictionary, cote: float) -> Vector3:
	return Windows.landing(w, cote) + Vector3(0, 1.5, 0)


func _fenetres() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var pop = server.pop
	var moi := Net.my_id()
	var home := Layout.building(Layout.PLAYER_HOME)
	var a := _fen("ouest")
	var b := _fen("est")
	var r := _fen("rideau")
	var c := _fen("vitre")
	_check("la maison a ses quatre fenetres", not a.is_empty() and not b.is_empty() and not r.is_empty() and not c.is_empty())
	if a.is_empty() or b.is_empty() or r.is_empty() or c.is_empty():
		return
	var ida := int(a["id"])
	var idb := int(b["id"])
	_check("au depart, aucune fenetre n'a change", Net.windows.is_empty())
	_check("batte ramassee", await _take("batte"))
	server.set_door(Layout.PLAYER_HOME, false)

	# De l'intérieur : on la vise, on voit au travers, on l'ouvre, on tire le rideau.
	_pres(a, -1.0)
	await _wait(0.4)
	var vise := await _aim((a["pos"] as Vector3) + Vector3(0, 1.5, 0))
	_check("on vise la fenetre", vise.get("kind", "") == "window" and int(vise.get("id", -1)) == ida)
	_check("on voit au travers d'une vitre", Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0)))
	_check("mais elle arrete les coups", not Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0), true))
	_check("a cote, le mur bouche la vue", not Net.world.line_clear(_oeil(a, -1.0) + Vector3(0, 0, 1.4), _oeil(a, 1.0) + Vector3(0, 0, 1.4)))
	Net.request("climb_window", [ida])
	await _wait(0.5)
	_check("fermee, on ne l'enjambe pas", Windows.side(a, _me().global_position) < 0.0 and _noticed("Elle est fermée."))
	Net.request("toggle_window", [ida, "ouvrir"])
	await _wait(0.4)
	_check("ouverte de l'interieur", _fen_etat(a)["etat"] == "ouverte" and Windows.passable(_fen_etat(a)))
	_check("ouverte, plus rien n'arrete un coup", Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0), true))
	Net.request("toggle_window", [ida, "ouvrir"])
	await _wait(0.4)
	_check("refermee", _fen_etat(a)["etat"] == "intacte")
	Net.request("toggle_window", [ida, "rideau"])
	await _wait(0.4)
	_check("rideau tire : on ne voit plus au travers", _fen_etat(a)["rideau"] == true and not Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0)))
	Net.request("toggle_window", [ida, "rideau"])
	await _wait(0.4)
	_check("rideau ouvert", _fen_etat(a)["rideau"] == false and Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0)))

	# Du dehors : fermée de l'intérieur. On la brise : cela s'entend de loin.
	_pres(a, 1.0)
	await _wait(0.4)
	Net.request("toggle_window", [ida, "ouvrir"])
	await _wait(0.4)
	_check("du dehors, on ne l'ouvre pas", _fen_etat(a)["etat"] == "intacte" and _noticed("fermée de l'intérieur"))
	var loin := _mort_simple((a["pos"] as Vector3) + Vector3(-10.0, 0.0, -14.0), 100.0)
	await _wait(0.8)
	var n_loin: Node = Net.world.actor_node(int(loin["id"]))
	_check("un mort a dix-sept metres, de dos, n'a rien remarque", n_loin != null and n_loin._alert < 1.0 and n_loin._target == 0)
	await _aim((a["pos"] as Vector3) + Vector3(0, 1.6, 0))
	_events.clear()
	_me()._try_attack()
	await _wait(0.5)
	_check("un coup de batte : la vitre est brisee", _fen_etat(a)["etat"] == "brisee" and _fen_etat(a)["eclats"] == true)
	_check("le bris s'entend chez tous", _events.has("vitre"))
	_check("le bris de la vitre l'attire", n_loin != null and n_loin._alert >= 1.0 and n_loin._goal.distance_to(a["pos"]) < 2.0)
	if n_loin != null:
		n_loin.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	else:
		pop.hurt_zombie(int(loin["id"]), 999.0)

	# On l'enjambe sans dégager le verre : lentement, et l'on s'y coupe.
	var hp0 := Net.health
	var passages := 0
	var cote := 1.0
	var t0 := Time.get_ticks_msec()
	Net.request("climb_window", [ida])
	await _wait(1.0)
	_check("enjamber prend du temps : a mi-chemin au bout d'une seconde", absf(Windows.side(a, _me().global_position) * (a["n"] as Vector3).dot(_me().global_position - (a["pos"] as Vector3))) < Windows.RECUL * 0.9)
	await _wait(1.8)
	passages += 1
	cote = -cote
	_check("on est passe de l'autre cote (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0), Windows.side(a, _me().global_position) == cote and _me()._climb <= 0.0)
	while not _noticed("Tu t'entailles") and passages < 6:
		Net.request("climb_window", [ida])
		await _wait(2.8)
		passages += 1
		cote = -cote
	_check("on s'entaille sur le verre reste dans le cadre (%d passages)" % passages, _noticed("Tu t'entailles") and Net.health < hp0)
	var corps: Dictionary = server.players[Net.my_name]["corps"]
	_check("la blessure est sur le corps", not (corps.get("plaies", corps.get("blessures", [1])) as Array).is_empty())
	_pres(a, cote)
	await _wait(0.3)
	Net.request("toggle_window", [ida, "ouvrir"])
	await _wait(0.4)
	_check("on degage le verre", _fen_etat(a)["eclats"] == false and _fen_etat(a)["etat"] == "brisee" and _noticed("Tu fais tomber le verre"))
	var entailles := 0
	for n: String in _notices:
		if n.contains("Tu t'entailles"):
			entailles += 1
	for i in 2:
		Net.request("climb_window", [ida])
		await _wait(2.8)
		cote = -cote
	var apres := 0
	for n: String in _notices:
		if n.contains("Tu t'entailles"):
			apres += 1
	_check("cadre degage : on passe sans se couper", apres == entailles)

	# Porte close, fenêtre brisée : le mort entre par la fenêtre.
	var dedans := Layout.standing_spot(home, 1)
	_goto(dedans + Vector3(0, 0.2, 0))
	var porte_hp := float(Net.doors[Layout.PLAYER_HOME]["hp"])
	var z := _mort_simple(Windows.landing(a, 1.0) + (a["n"] as Vector3) * 1.6, 100.0)
	await _wait(1.0)
	var t := 0.0
	var grimpe := false
	while not Layout.inside(home, z["pos"], 0.3) and t < 40.0:
		if int(t * 5.0) % 10 == 0:
			server.noise(_me().global_position, 30.0)
		await _wait(0.2)
		t += 0.2
		if z["mode"] == "climb":
			grimpe = true
	_check("le mort entre dans la maison (%.0f s)" % t, Layout.inside(home, z["pos"], 0.3))
	_check("… en enjambant la fenetre brisee, la porte intacte", grimpe and float(Net.doors[Layout.PLAYER_HOME]["hp"]) == porte_hp and Net.doors[Layout.PLAYER_HOME]["open"] == false)
	var nz: Node = Net.world.actor_node(int(z["id"]))
	if nz != null:
		nz.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	await _wait(0.3)

	# Planches, clous, marteau : la fenêtre du pignon est, barricadée planche après planche.
	var pdata: Dictionary = server.players[Net.my_name]
	server._give(pdata, "marteau", {}, 1)
	server._give(pdata, "clous", {}, 1)
	server._give(pdata, "clous", {}, 1)    # un débutant en tord : une seule boîte ne suffit pas toujours
	# Une planche se porte à deux mains : marteau et clous en poche, on pose la batte.
	server._send_status(1)
	await _wait(0.3)
	if not _item("batte").is_empty():
		Net.request_drop(int(_item("batte")["uid"]))
		await _wait(0.3)
	_pres(b, -1.0)
	await _wait(0.4)
	for i in Windows.PLANCHES_MAX:
		server._give(pdata, "planche", {}, 1)
		server._send_status(1)
		await _wait(0.3)
		if _item("planche").is_empty():
			# Pas de place sur soi : elle est tombée au sol, on la reprend en main.
			var id := _find("planche")
			if id >= 0:
				Net.request_pickup(id)
				await _wait(0.4)
		if _item("planche").is_empty() or _item("clous").is_empty() or _item("marteau").is_empty():
			break
		await _barricader("fenetre", idb)
		if i == 0:
			_check("une planche clouee en travers", int(_fen_etat(b)["planches"]) == 1 and not Windows.blocks_sight(_fen_etat(b)))
			_check("on voit encore entre les planches", Net.world.line_clear(_oeil(b, -1.0), _oeil(b, 1.0)))
	_check("trois planches : barricadee", int(_fen_etat(b)["planches"]) == Windows.PLANCHES_MAX and Windows.describe(_fen_etat(b)).contains("barricadée"))
	_check("la porte, elle, n'a pas ete touchee", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 0)
	_check("on ne voit plus au travers", not Net.world.line_clear(_oeil(b, -1.0), _oeil(b, 1.0)))
	Net.request("climb_window", [idb])
	await _wait(0.5)
	_check("on ne l'enjambe pas", Windows.side(b, _me().global_position) < 0.0 and _noticed("Elle est barricadée."))
	server.windows[idb]["etat"] = "brisee"    # la vitre derrière les planches ne compte plus
	server._window_changed(idb)

	# Un mort contre la barricade : dix secondes plus tard, il est toujours dehors.
	var z2 := _mort_simple(Windows.landing(b, 1.0) + (b["n"] as Vector3) * 3.0, 100.0)
	await _wait(1.0)
	t = 0.0
	while t < 10.0:
		if int(t * 5.0) % 10 == 0:
			server.noise(_me().global_position, 30.0)
		await _wait(0.2)
		t += 0.2
	_check("la barricade tient : le mort est reste dehors", not Layout.inside(home, z2["pos"], 0.1) and not Windows.passable(_fen_etat(b)))
	var nz2: Node = Net.world.actor_node(int(z2["id"]))
	if nz2 != null:
		nz2.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	# Coup pour coup : deux coups de poing d'un mort brisent une vitre nue, pas une barricade.
	server.windows[idb]["planches"] = Windows.PLANCHES_MAX
	var passe_nue: bool = server.bash_window(int(c["id"]), 12.0)
	_check("un coup : la vitre nue tient encore", not passe_nue and _fen_etat(c)["etat"] == "intacte")
	passe_nue = server.bash_window(int(c["id"]), 12.0)
	var passe_barricade: bool = server.bash_window(idb, 12.0) or server.bash_window(idb, 12.0)
	_check("deux coups : la vitre nue cede, la barricade non", passe_nue and _fen_etat(c)["etat"] == "brisee" and not passe_barricade and int(_fen_etat(b)["planches"]) >= 1)
	_check("le chemin des morts passe par la fenetre brisee, pas par la barricadee", _grille_de(home).window_open(ida) and not _grille_de(home).window_open(idb))

	# Ce qui doit rester après une relance.
	_pres(r, -1.0)
	await _wait(0.4)
	Net.request("toggle_window", [int(r["id"]), "rideau"])
	await _wait(0.4)
	_check("un rideau tire en facade", _fen_etat(r)["rideau"] == true)
	server.save()


## Après "fenetres" : chez l'hôte relancé comme chez un joueur qui rejoint, tout est resté.
func _fenetres_suite() -> void:
	var a := _fen("ouest")
	var b := _fen("est")
	var r := _fen("rideau")
	var c := _fen("vitre")
	_check("des fenetres ont un etat retenu (%d)" % Net.windows.size(), Net.windows.size() >= 4)
	_check("pignon ouest : brisee, cadre degage", _fen_etat(a)["etat"] == "brisee" and _fen_etat(a)["eclats"] == false and int(_fen_etat(a)["planches"]) == 0)
	_check("pignon est : toujours des planches", int(_fen_etat(b)["planches"]) >= 1 and not Windows.passable(_fen_etat(b)))
	_check("facade : le rideau est reste tire", _fen_etat(r)["rideau"] == true and _fen_etat(r)["etat"] == "intacte")
	_check("facade : l'autre vitre est restee brisee, avec son verre", _fen_etat(c)["etat"] == "brisee" and _fen_etat(c)["eclats"] == true)
	# Le monde est bâti d'après cet état : on voit, on passe, ou non.
	_check("le rideau bouche la vue", not Net.world.line_clear(_oeil(r, -1.0), _oeil(r, 1.0)))
	_check("rien n'arrete un coup par la fenetre brisee", Net.world.line_clear(_oeil(a, -1.0), _oeil(a, 1.0), true))
	_check("les planches arretent le passage", not Net.world.line_clear(_oeil(b, -1.0) + Vector3(0, -0.3, 0), _oeil(b, 1.0) + Vector3(0, -0.3, 0), true))
	if Net.server != null:
		return
	# Chez celui qui a rejoint : ses demandes passent par l'hôte, le résultat revient.
	_pres(r, -1.0)
	await _wait(0.6)
	Net.request("toggle_window", [int(r["id"]), "rideau"])
	await _wait(0.8)
	_check("rideau ouvert a distance", _fen_etat(r)["rideau"] == false and Net.world.line_clear(_oeil(r, -1.0), _oeil(r, 1.0)))
	Net.request("toggle_window", [int(r["id"]), "rideau"])
	await _wait(0.8)
	_check("et tire de nouveau", _fen_etat(r)["rideau"] == true)
	_pres(a, -1.0)
	await _wait(0.6)
	Net.request("climb_window", [int(a["id"])])
	await _wait(3.2)
	_check("enjamber, chez celui qui a rejoint : il est dehors", Windows.side(a, _me().global_position) > 0.0)


## Un groupe de morts dans la rue : traînants, un vif, un rampant.
func _vue_horde() -> void:
	if Net.server == null:
		return
	_goto(Vector3(-2.0, 0.2, 1.0))
	var places := [Vector3(7, 0, 0.5), Vector3(8.5, 0, -1.6), Vector3(9.5, 0, 2.2), Vector3(11, 0, 0), Vector3(12, 0, -2.6),
		Vector3(13, 0, 1.8), Vector3(14.5, 0, -0.8), Vector3(16, 0, 2.8), Vector3(17, 0, -2.0), Vector3(19, 0, 0.6)]
	for i in places.size():
		var z: Dictionary = Net.server.pop.spawn_zombie(places[i], float(10 + i * 9) * Clock.HOUR, "rampant" if i == 1 else "traine")
		z["yaw"] = PI / 2.0
	await _wait(2.5)
	await _aim(Vector3(11.0, 1.1, 0.0))
	await _shot()


## De l'intérieur de la maison : une fenêtre brisée, une fenêtre barricadée, un mort derrière.
func _vue_fenetre() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var r := _fen("rideau")
	var c := _fen("vitre")
	Windows.smash(server._window_state(int(c["id"])))
	server._window_state(int(c["id"]))["planches"] = 1
	server._window_changed(int(c["id"]))
	server.set_door(Layout.PLAYER_HOME, false)
	server._window_state(int(r["id"]))["planches"] = 2
	server._window_changed(int(r["id"]))
	var milieu := ((r["pos"] as Vector3) + (c["pos"] as Vector3)) / 2.0
	var n: Vector3 = r["n"]
	var ici := milieu - n * 2.7
	_goto(Vector3(ici.x, 0.2, ici.z))
	for w: Dictionary in [r, c]:
		var p := Windows.landing(w, 1.0) + n * 0.1
		var z: Dictionary = server.pop.spawn_zombie(p, 30.0 * Clock.HOUR, "traine")
		z["yaw"] = atan2(n.x, n.z)
	await _wait(1.2)
	await _aim(milieu + Vector3(0, 1.45, 0))
	await _shot()


# --- Savoir-faire et moral ---

## Frappe le mort "id" jusqu'à l'avoir touché "n" fois (ou jusqu'à "max_seconds"). Renvoie le
## nombre de coups qui ont porté.
func _frapper_n(id: int, n: int, max_seconds: float) -> int:
	var me := _me()
	var avant := _actor_events.count([id, "touche"])
	var t := 0.0
	while t < max_seconds and _actor_events.count([id, "touche"]) - avant < n:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not Net.actors.has(id) or Net.actors[id]["mode"] == "dead":
			break
		var to: Vector3 = (Net.actors[id]["pos"] as Vector3) - me.global_position
		to.y = 0.0
		me.rotation.y = atan2(-to.x, -to.z)
		me._head.rotation.x = atan2(1.1 - 1.6, maxf(0.3, to.length()))
		if to.length() > 1.9:
			me.global_position += to.normalized() * 0.05
		elif to.length() < 1.2:
			me.global_position -= to.normalized() * 0.05
		else:
			me.stamina = 100.0
			me._winded = false
			me._try_attack()
	return _actor_events.count([id, "touche"]) - avant


## L'usure de ce que le joueur a en main droite (côté hôte).
func _usure_main(moi: Dictionary) -> float:
	for it: Dictionary in moi["items"]:
		if it["slot"] == "main":
			return float((it.get("etat", {}) as Dictionary).get("usure", 0.0))
	return -1.0


func _savoir() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var moi: Dictionary = srv.players[Net.my_name]
	var savoir: Dictionary = srv._skills(moi)
	var ui: Control = Net.world.hud.inventory
	var me := _me()
	_check("le savoir arrive avec la fiche", Net.status.has("savoir") and (Net.status["savoir"] as Dictionary).has("xp"))
	_check("un employe sans trait part de zero partout", Skills.ORDRE.all(func(id: String) -> bool: return Skills.level(savoir, id) == 0.0))
	_check("debutant : %d gestes pour ouvrir une conserve sur le beton, comme avant" % ui.needed("ouvrir_beton"), ui.needed("ouvrir_beton") == 24)
	_check("le moral est calme au depart", float(moi["corps"]["panique"]) == 0.0 and float(moi["corps"]["peine"]) == 0.0)
	_check("rien a en dire : %s" % str(Body.describe(moi["corps"], 100.0, false)), not "\n".join(Body.describe(moi["corps"], 100.0, false)).contains("peur"))

	# Fabriquer plusieurs fois la meme chose : les mains apprennent, il faut moins de gestes.
	srv._give(moi, "sac_ecole", {}, 1)
	for i in 5:
		srv._give(moi, "conserve", {}, 1)
		srv._send_status(1)
		await _wait(0.15)
		Net.request("craft", [[int(_item("conserve")["uid"])], "frotter"])
		await _wait(0.25)
		# On vide la boite pour faire de la place.
		var ouverte := _item("conserve_ouverte")
		if not ouverte.is_empty():
			moi["items"].erase(srv._find(moi["items"], int(ouverte["uid"])))
	srv._send_status(1)
	await _wait(0.3)
	_check("cinq conserves ouvertes", _crafts.size() == 5 and _crafts.all(func(c: Array) -> bool: return c[0]))
	_check("la cuisine a progresse (niveau %.3f)" % Skills.level(savoir, "cuisine"), Skills.level(savoir, "cuisine") > 0.1 and Skills.level(savoir, "cuisine") < 0.2)
	_check("rien d'autre n'a bouge", Skills.level(savoir, "menuiserie") == 0.0 and Skills.level(savoir, "lame") == 0.0)
	_check("moins de gestes qu'au debut : %d au lieu de 24" % ui.needed("ouvrir_beton"), ui.needed("ouvrir_beton") < 24)
	_check("un mot discret a dit le progres", _noticed("sentir quand c'est cuit"))
	_check("la fiche le dit en mots", Skills.describe(Net.status["savoir"]).has("Tu sais faire cuire un repas simple."))

	# Lire : a la lumiere du jour les pages viennent avec le temps.
	srv._give(moi, "livre", {"livre": "secours"}, 1)
	srv._send_status(1)
	await _wait(0.2)
	var pages := Skills.pages_of(Recipes.LIVRES["secours"]["texte"])
	ui.open()
	ui._run("read", _item("livre"))
	await _wait(0.3)
	_check("livre ouvert, lecture demandee a l'hote", ui._book == "secours" and str(moi.get("lit", "")) == "secours")
	_check("a l'ouverture, rien n'est encore lu", float(savoir["lu"].get("secours", 0.0)) == 0.0)
	srv.time_factor = 15.0
	await _wait(2.5)
	srv.time_factor = 1.0
	await _wait(0.3)
	var lu := float(savoir["lu"].get("secours", 0.0))
	_check("le temps passe, les pages se lisent (%.1f sur %d)" % [lu, pages], lu > 1.0 and lu < float(pages))
	var vu := Skills.read_part(Recipes.LIVRES["secours"]["texte"], float(Net.status["savoir"]["lu"].get("secours", 0.0)))
	_check("on ne voit que ce qu'on a lu (%d signes)" % vu.length(), vu.length() > 150 and vu.length() < (Recipes.LIVRES["secours"]["texte"] as String).length())
	_check("ce qu'on a lu attend de servir", Skills.studied(savoir, "secours") and Skills.level(savoir, "secours") == 0.0)
	# On ne lit pas en marchant.
	Net.states[1]["speed"] = 1.4
	var gene: String = Skills.reading_trouble(srv._reading_context(1, moi))
	_check("en marchant, on ne lit pas (%s)" % gene, gene.contains("marchant"))
	# Dans le noir : la nuit, courant coupe, sans lampe ni feu.
	var jour: float = srv.time
	var courant: bool = srv.flags["courant"]
	srv.time = Clock.START + 16.5 * Clock.HOUR
	srv.flags["courant"] = false
	me.velocity = Vector3.ZERO
	await _wait(0.3)
	ui._close_book()
	_notices.clear()
	ui._run("read", _item("livre"))
	await _wait(0.3)
	_check("dans le noir, l'hote le dit", _noticed("trop sombre pour lire"))
	lu = float(savoir["lu"].get("secours", 0.0))
	srv.time_factor = 15.0
	await _wait(1.5)
	srv.time_factor = 1.0
	_check("dans le noir, aucune page ne se lit", float(savoir["lu"].get("secours", 0.0)) == lu)
	# Un feu a cote : on y voit de nouveau.
	srv._add_world_item(srv.next_id, "feu", me.global_position + Vector3(1.6, 0.1, 0.0), Items.new_state("feu", srv.time))
	srv.next_id += 1
	srv.time_factor = 15.0
	await _wait(1.5)
	srv.time_factor = 1.0
	await _wait(0.2)
	_check("pres d'un feu, la lecture reprend (%.1f pages)" % float(savoir["lu"].get("secours", 0.0)), float(savoir["lu"].get("secours", 0.0)) > lu)
	ui._close_book()
	await _wait(0.2)
	_check("livre referme : on ne lit plus", ui._book == "" and str(moi.get("lit", "")) == "")
	ui.close()
	srv.time = jour
	srv.flags["courant"] = courant
	# Ce qu'on a lu rend la pratique plus feconde : un pansement pose apprend le double.
	var avant_soin := float(savoir["xp"]["secours"])
	Wounds.add(moi["corps"], "jambe_g", "coupure", 0.4)
	srv._give(moi, "bandage", {}, 1)
	srv._send_status(1)
	await _wait(0.2)
	Net.request("care", [int(_item("bandage")["uid"]), "jambe_g", 1])
	await _wait(0.3)
	_check("un pansement pose apres lecture apprend le double (%.1f)" % (float(savoir["xp"]["secours"]) - avant_soin), is_equal_approx(float(savoir["xp"]["secours"]) - avant_soin, 2.0 * float(Skills.GAIN["soin"])))

	# Frapper : chaque coup qui porte apprend, et l'arme s'use ; quand on sait, elle s'use moins.
	moi["corps"] = Body.new_body()
	srv._give(moi, "batte", {}, 1)
	srv._send_status(1)
	await _wait(0.3)
	var batte := _item("batte")
	if batte.get("slot", "") != "main":
		Net.request_move(int(batte["uid"]), "main", 0, 0, false)
		await _wait(0.3)
	_check("batte en main", _item("batte").get("slot", "") == "main")
	var dehors := Vector3(-20.0, 0.2, 0.0)   # au milieu de la rue
	_goto(dehors)
	await _wait(0.3)
	var z: Dictionary = _mort_simple(dehors + Vector3(2.5, 0.0, 0.0), 100000.0)
	await _wait(0.8)
	var usure0 := _usure_main(moi)
	var coups := await _frapper_n(int(z["id"]), 4, 14.0)
	var par_coup := (_usure_main(moi) - usure0) / maxf(1.0, float(coups))
	var tenue := float(Items.TYPES["batte"]["coups"])
	_check("quatre coups portes (%d)" % coups, coups >= 4)
	_check("debutant : chaque coup use la batte comme avant (1/%.0f)" % (1.0 / maxf(par_coup, 0.000001)), absf(par_coup * tenue - 1.0) < 0.02)
	_check("chaque coup apprend un peu (%.2f)" % float(savoir["xp"]["contondant"]), is_equal_approx(float(savoir["xp"]["contondant"]), float(coups) * float(Skills.GAIN["coup"])))
	# Des semaines de pratique plus tard.
	savoir["xp"]["contondant"] = Skills.xp_for(0.8)
	usure0 = _usure_main(moi)
	coups = await _frapper_n(int(z["id"]), 4, 14.0)
	var par_coup_expert := (_usure_main(moi) - usure0) / maxf(1.0, float(coups))
	_check("quand on sait frapper, l'arme s'use moins (%.0f %% de l'usure d'un debutant)" % (par_coup_expert / par_coup * 100.0), coups >= 4 and absf(par_coup_expert * tenue * (1.0 + 0.6 * 0.8) - 1.0) < 0.02)
	srv._send_status(1)
	await _wait(0.2)
	_check("et les coups essoufflent moins", float(Net.status["effets"].get("souffle_coup", 1.0)) < 0.8)
	_check("la fiche le dit", Skills.describe(Net.status["savoir"]).has("Tu frappes juste, sans y penser."))
	srv.pop.actors.erase(int(z["id"]))
	await _wait(0.5)

	# La panique : trois morts tout pres (sourds et aveugles, pour qu'ils restent ou ils sont).
	moi["corps"] = Body.new_body()
	moi["hp"] = 100.0
	var ici := me.global_position
	var morts := []
	for i in 3:
		var m: Dictionary = _mort_simple(ici + Vector3(7.0, 0.0, -3.0 + 3.0 * float(i)), 60.0)
		m["vue"] = 0.0
		m["ouie"] = 0.0
		morts.append(int(m["id"]))
	srv._send_status(1)
	await _wait(0.3)
	var gestes_calme: int = ui.needed("batte_cloutee")
	# Sourds et aveugles, ils errent quand même : en quelques secondes l'un d'eux sortait du
	# rayon où il fait peur, et la panique plafonnait. On les tient donc à leur place, et l'on
	# compte en temps de jeu (quatorze secondes réelles à l'allure normale), pas en temps réel.
	var t0: float = srv.time
	var t := 0.0
	while t < 14.0 and float(moi["corps"]["panique"]) < 52.0:
		await _wait(0.25)
		t = (srv.time - t0) / Clock.SCALE
		_goto(ici)
		for i in morts.size():
			_tenir(morts[i], ici + Vector3(7.0, 0.0, -3.0 + 3.0 * float(i)))
	srv._send_status(1)
	await _wait(0.3)
	var effets: Dictionary = Net.status["effets"]
	_check("trois morts tout pres : la panique monte (%.0f en %.1f s)" % [float(moi["corps"]["panique"]), t], float(moi["corps"]["panique"]) >= 50.0)
	_check("les mains tremblent (%.2f)" % float(effets.get("tremble", 0.0)), float(effets.get("tremble", 0.0)) > 0.3)
	_check("la vue se resserre (%.2f)" % float(effets.get("tunnel", 0.0)), float(effets.get("tunnel", 0.0)) > 0.2)
	_check("le souffle raccourcit (%.2f)" % float(effets.get("endurance", 1.0)), float(effets.get("endurance", 1.0)) < 0.9)
	_check("les gestes s'en ressentent : %d au lieu de %d" % [ui.needed("batte_cloutee"), gestes_calme], ui.needed("batte_cloutee") > gestes_calme)
	_check("l'ecran le dit en mots", (Net.world.hud._state.text as String).contains("peur"))
	_check("le voile de la vue se ferme", Net.world.hud._tunnel.modulate.a > 0.05)
	_check("on commence a peine a s'y faire", float(moi["corps"]["endurci"]) > 0.0 and float(moi["corps"]["endurci"]) < 0.01)

	# Le reconfort : les morts partis, un feu, un repas chaud.
	for id: int in morts:
		srv.pop.actors.erase(id)
	var panique := float(moi["corps"]["panique"])
	moi["corps"]["peine"] = 40.0
	srv._add_world_item(srv.next_id, "feu", me.global_position + Vector3(1.6, 0.1, 0.0), Items.new_state("feu", srv.time))
	srv.next_id += 1
	for type: String in ["riz", "casserole_eau"]:
		srv._give(moi, type, {}, 1)
	srv._send_status(1)
	await _wait(0.3)
	_crafts.clear()
	Net.request("craft", [[int(_item("riz")["uid"]), int(_item("casserole_eau")["uid"])], "tourner"])
	await _wait(0.4)
	var plat := _item("riz_cuit")
	_check("le riz est cuit, et chaud", not plat.is_empty() and plat["etat"].has("chaud"))
	_notices.clear()
	Net.request_use(int(plat["uid"]))
	await _wait(0.4)
	_check("un repas chaud : l'hote le dit", _noticed("repas chaud"))
	_check("la peur recule d'un coup (%.0f -> %.0f)" % [panique, float(moi["corps"]["panique"])], float(moi["corps"]["panique"]) <= panique - 9.0)
	_check("la peine aussi (%.0f)" % float(moi["corps"]["peine"]), float(moi["corps"]["peine"]) <= 32.5)
	srv.time_factor = 15.0
	await _wait(3.0)
	srv.time_factor = 1.0
	await _wait(0.3)
	_check("pres du feu, la peur retombe (%.0f)" % float(moi["corps"]["panique"]), float(moi["corps"]["panique"]) < 15.0)
	_check("et la peine continue de reculer (%.1f)" % float(moi["corps"]["peine"]), float(moi["corps"]["peine"]) < 31.0)
	_check("plus de tremblement, la vue se rouvre", float(Net.status["effets"].get("tremble", 0.0)) == 0.0 and not (Net.status["effets"] as Dictionary).has("tunnel"))
	# Froid et toujours pareil, c'est l'inverse.
	moi["corps"]["menu"] = []
	var peine := float(moi["corps"]["peine"])
	_notices.clear()
	for i in 3:
		srv._give(moi, "barre", {}, 1) if Items.TYPES.has("barre") else srv._give(moi, "pomme", {}, 1)
		srv._send_status(1)
		await _wait(0.15)
		var froid := _item("barre") if Items.TYPES.has("barre") else _item("pomme")
		Net.request_use(int(froid["uid"]))
		await _wait(0.2)
	_check("trois fois la meme chose froide : ca pese (%.1f -> %.1f)" % [peine, float(moi["corps"]["peine"])], _noticed("la même chose") and float(moi["corps"]["peine"]) > peine + 4.0)

	# Une rasade d'alcool : mieux tout de suite, et une note a payer.
	srv._give(moi, "alcool", {}, 1)
	srv._send_status(1)
	await _wait(0.2)
	peine = float(moi["corps"]["peine"])
	ui._run("sip", _item("alcool"))
	await _wait(0.3)
	_check("une rasade : la peine recule, l'ivresse est la, la note viendra", float(moi["corps"]["peine"]) < peine - 10.0 and float(moi["corps"]["ivresse"]) > 0.0 and float(moi["corps"]["cuite_due"]) > 0.0)
	_check("la bouteille a baisse", int(_item("alcool")["etat"]["q"]) == 2)

	# L'encart : des mots, aucun chiffre.
	ui.open()
	ui.press_left(ui.savoir_tab_center())
	await _wait(0.2)
	_check("l'onglet SAVOIR s'ouvre a la place de l'etabli", ui._savoir and not ui.sante_open())
	var lignes: Dictionary = ui.savoir_lines()
	var toutes := []
	for chapitre: String in lignes:
		for ligne: Array in lignes[chapitre]:
			toutes.append(ligne[0])
	var chiffre := false
	for ligne: String in toutes:
		for c in ligne:
			chiffre = chiffre or (c >= "0" and c <= "9")
	_check("l'encart dit %d choses, sans un chiffre" % toutes.size(), toutes.size() >= Skills.ORDRE.size() and not chiffre)
	_check("il nomme le livre commence", toutes.any(func(l: String) -> bool: return l.contains("Gestes de premiers secours")))
	ui.press_left((ui._sante_tabs()[0] as Rect2).get_center())
	_check("on revient a l'etabli", not ui._savoir)
	ui.close()

	# Sauvegarde : tout cela se retrouve dans le fichier.
	srv.save()
	var sauve: Variant = str_to_var(FileAccess.get_file_as_string(srv.save_file))
	var fiche: Dictionary = sauve["players"][Net.my_name]
	_check("le savoir est sauvegarde", fiche.has("savoir") and is_equal_approx(float(fiche["savoir"]["xp"]["contondant"]), float(savoir["xp"]["contondant"])) and float(fiche["savoir"]["lu"]["secours"]) > 1.0)
	_check("le moral aussi", float(fiche["corps"]["ivresse"]) > 0.0 and fiche["corps"].has("endurci"))


## Après "savoir" et relance de l'hôte.
func _savoir_suite() -> void:
	if not _host_only():
		return
	var moi: Dictionary = Net.server.players[Net.my_name]
	var savoir: Dictionary = moi.get("savoir", {})
	_check("le savoir est revenu", savoir.has("xp") and savoir.has("lu"))
	if not savoir.has("xp"):
		return
	_check("on sait toujours frapper (niveau %.2f)" % Skills.level(savoir, "contondant"), Skills.level(savoir, "contondant") > 0.79)
	_check("la cuisine apprise est restee (niveau %.3f)" % Skills.level(savoir, "cuisine"), Skills.level(savoir, "cuisine") > 0.1)
	_check("ce qu'on a lu est reste lu (%.1f pages)" % float(savoir["lu"].get("secours", 0.0)), float(savoir["lu"].get("secours", 0.0)) > 1.0)
	_check("personne ne lit plus", not moi.has("lit"))
	_check("le moral est revenu avec le corps", float(moi["corps"].get("ivresse", 0.0)) > 0.0 and float(moi["corps"].get("endurci", 0.0)) > 0.0)
	_check("la fiche recue le dit toujours", Net.status.has("savoir") and Skills.describe(Net.status["savoir"]).has("Tu frappes juste, sans y penser."))
	# Un corps d'avant le moral et une fiche d'avant les savoir-faire se complètent au chargement.
	var vieux := {"faim": 50.0, "soif": 50.0, "fatigue": 10.0, "temp": 37.0, "mouille": 0.0, "sang": 0.0, "infection": -1.0, "expo": [], "antibio": 0.0, "intox": 0.0, "rhume": 0.0, "toux": 100.0, "cause": ""}
	Body.repair(vieux)
	_check("un ancien corps recoit son moral", vieux.has("panique") and vieux.has("menu") and vieux.has("plaies"))
	_check("une ancienne fiche recoit son savoir", Skills.level(Net.server._skills({"profil": {"traits": [], "metier": "infirmier"}}), "secours") > 0.3)


## L'encart des savoir-faire et du moral, pour l'image.
func _vue_savoir() -> void:
	if Net.server == null:
		return
	var srv: Node = Net.server
	var moi: Dictionary = srv.players[Net.my_name]
	var savoir: Dictionary = srv._skills(moi)
	for type: String in ["sac_ecole", "batte", "livre", "bandage", "conserve", "couteau", "allumettes", "alcool"]:
		srv._give(moi, type, {"livre": "secours"} if type == "livre" else {}, 1)
	var niveaux := {"contondant": 0.85, "lame": 0.4, "poings": 0.15, "menuiserie": 0.6, "cuisine": 0.2, "secours": 0.35,
		"cueillette": 0.12, "discretion": 0.6, "endurance": 0.4, "force": 0.2, "fouille": 0.9}
	for id: String in niveaux:
		savoir["xp"][id] = Skills.xp_for(float(niveaux[id]))
	savoir["lu"] = {"secours": 4.0, "foret": 99.0, "bricolage": 99.0}
	savoir["etude"] = {"secours": 6.0}
	moi["corps"]["panique"] = 34.0
	moi["corps"]["peine"] = 58.0
	moi["corps"]["ennui"] = 45.0
	moi["corps"]["endurci"] = 0.4
	srv._send_status(1)
	await _wait(0.5)
	var ui: Control = Net.world.hud.inventory
	ui.open()
	ui.show_savoir(true)
	await _wait(0.5)
	await _shot()


# --- Vivre en autonomie : courant, potager, cuisine, pêche ---

## L'hôte met un objet neuf dans les mains ou les poches du joueur.
func _donner(type: String, plus := {}) -> void:
	var server: Node = Net.server
	var etat: Dictionary = Items.new_state(type, server.time)
	etat.merge(plus, true)
	server._give(server.players[Net.my_name], type, etat, 1)
	server._send_status(1)


## Tient un objet de ce type dans la main droite.
func _en_main(type: String) -> void:
	var it := _item(type)
	if not it.is_empty():
		Net.request_move(int(it["uid"]), "main", 0, 0, false)
	await _wait(0.25)


## Laisse passer des heures de jeu à grande vitesse. Le joueur est tenu en vie par le test (il
## ne mange ni ne boit pendant ce temps). S'arrête plus tôt si "jusqu_a" renvoie vrai.
func _passer(heures: float, facteur: float, jusqu_a := Callable()) -> void:
	var server: Node = Net.server
	var fin: float = server.time + heures * Clock.HOUR
	server.time_factor = facteur
	while server.time < fin and not (jusqu_a.is_valid() and jusqu_a.call()):
		var pdata: Dictionary = server.players[Net.my_name]
		for cle: String in ["faim", "soif", "fatigue", "temp", "mouille", "rhume", "intox"]:
			pdata["corps"][cle] = Body.new_body()[cle]
		pdata["hp"] = 100.0
		await get_tree().process_frame
	server.time_factor = 1.0


## L'objet posé de ce type le plus proche du joueur : {id, def}, ou {}.
func _pose(type: String) -> Dictionary:
	var id := _find(type)
	return {"id": id, "def": Net.world_items[id]} if id >= 0 else {}


func _jardin() -> Vector3:
	var chez := Layout.building(Layout.PLAYER_HOME)
	return (chez["c"] as Vector3) - Vector3(0.0, 0.0, float(chez["dir"]) * (float(chez["d"]) / 2.0 + 4.0))


func _autonomie() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var pdata: Dictionary = server.players[Net.my_name]
	var corps: Dictionary = pdata["corps"]
	var chez := Layout.building(Layout.PLAYER_HOME)
	server.meteo = "couvert"
	server._meteo_dans = 1.0e12     # un temps égal pendant tout l'essai : ni pluie ni gel
	# Ce que le monde contient au départ.
	var pompes := 0
	var poeles := 0
	var groupes := []
	for id in Net.world_items:
		var def: Dictionary = Net.world_items[id]
		pompes += 1 if def["type"] == "pompe_main" else 0
		poeles += 1 if def["type"] == "poele" else 0
		if def["type"] == "groupe":
			groupes.append(Layout.building_at(def["pos"]).get("kind", ""))
	_check("cinq pompes a main dans la vallee (%d)" % pompes, pompes == 5)
	_check("des poeles dans certaines maisons (%d)" % poeles, poeles >= 10)
	_check("des groupes electrogenes a trouver : quincaillerie, caserne %s" % str(groupes), groupes.has("quincaillerie") and groupes.has("caserne") and groupes.size() <= 8)
	_check("un sac pour porter tout ca", await _take("sac_ecole"))

	# --- Le courant chez soi ---
	server.flags["courant"] = false     # comme après le bombardement
	server.flags["eau"] = false
	server._send_clock()
	var frigo := _meuble(chez, "frigo")
	var voisin := Layout.building(Layout.PLAYER_HOME - 1)
	var frigo_voisin := _meuble(voisin, "frigo")
	_check("un frigo chez soi et chez le voisin", frigo >= 0 and frigo_voisin >= 0)
	for key: int in [frigo, frigo_voisin]:
		server.stores[key] = [{"uid": server.next_id, "type": "viande", "poche": 0, "x": 0, "y": 0, "rot": false, "etat": Items.new_state("viande", server.time)}]
		server.next_id += 1
	var date: float = server.stores[frigo][0]["etat"]["frais"]
	_donner("groupe")
	await _wait(0.3)
	var porte := _item("groupe")
	_check("le groupe se porte a deux mains (%s)" % porte.get("slot", "?"), porte.get("slot", "") in ["main", "main2"] and Grid.both_hands_taken(Net.inventory))
	_check("il pese : la charge se sent", float(Net.status["effets"].get("charge", 0.0)) > 0.5)
	var dehors := Layout.doorstep(chez, 3.0)
	_goto(dehors + Vector3(1.5, 0.2, 0.0))
	_me().rotation.y = PI / 2.0
	await _wait(0.4)
	Net.request_drop(int(porte["uid"]))
	await _wait(0.4)
	var g := _pose("groupe")
	_check("pose devant la maison", not g.is_empty() and Layout.building_at(g["def"]["pos"]).is_empty() and (g["def"]["pos"] as Vector3).distance_to(_me().global_position) < 3.0)
	var vu: Dictionary = await _aim(g["def"]["pos"])
	_check("on le vise (%s)" % [vu], vu.get("kind", "") == "item" and int(vu.get("id", -1)) == int(g["id"]))
	Net.world.hud.show_target(vu, false)
	_check("l'invite le dit en mots : %s" % Net.world.hud._prompt.text, (Net.world.hud._prompt.text as String).contains("à sec") and (Net.world.hud._prompt.text as String).contains("[F] Lancer"))
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	_check("reservoir vide : il ne part pas", _noticed("à sec") and not _pose("groupe")["def"]["etat"].get("marche", false))
	_donner("essence")
	await _en_main("essence")
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	g = _pose("groupe")
	_check("deux unites versees, le bidon est vide", float(g["def"]["etat"]["q"]) == 2.0 and _item("essence").is_empty() and not _item("bidon").is_empty())
	Net.request_drop(int(_item("bidon").get("uid", -1)))
	await _wait(0.2)
	_check("pas encore de courant", not (Net.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME) and not server.autonomie.has_power(Layout.PLAYER_HOME))
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.4)
	g = _pose("groupe")
	_check("il tourne", g["def"]["etat"].get("marche", false) and _noticed("le moteur prend"))
	_check("la maison a du courant, pas celle du voisin", (Net.flags.get("alimentes", []) as Array) == [Layout.PLAYER_HOME]
		and server.autonomie.has_power(Layout.PLAYER_HOME) and not server.autonomie.has_power(int(voisin["id"])))
	# Un mort sans corps, à trente mètres, l'entend et vient.
	# Un mort derrière la maison, à trente mètres, qui ne voit personne : il l'entend et vient.
	var gp: Vector3 = g["def"]["pos"]
	var sourd: Dictionary = server.pop.spawn_zombie(Vector3(gp.x, 0.0, gp.z - float(chez["dir"]) * 30.0), 0.0, "traine")
	await _wait(0.8)
	var mort: Node = Net.world.actor_node(int(sourd["id"]))
	server.autonomie._bruit = 0.0
	await _wait(0.3)
	_check("le bruit du groupe attire un mort a trente metres", (mort != null and mort._alert >= 0.9 and Vector2(mort._goal.x - gp.x, mort._goal.z - gp.z).length() < 1.0)
		or (mort == null and sourd["mode"] == "chase"))
	server.pop.actors.erase(int(sourd["id"]))
	await _wait(0.3)
	# Six heures passent : le frigo branché garde, l'autre laisse tourner.
	await _passer(6.0, 300.0)
	var ici: float = server.stores[frigo][0]["etat"]["frais"]
	var la: float = server.stores[frigo_voisin][0]["etat"]["frais"]
	_check("le frigo de la maison conserve (date repoussee de %.1f h)" % ((ici - date) / Clock.HOUR), ici > date + 4.0 * Clock.HOUR)
	_check("celui du voisin, sans courant, laisse tourner (%.1f h)" % ((la - date) / Clock.HOUR), la < date)
	g = _pose("groupe")
	_check("il a bu : %.2f unites en six heures" % (2.0 - float(g["def"]["etat"]["q"])), absf(float(g["def"]["etat"]["q"]) - (2.0 - 6.0 / Power.HEURES_PAR_UNITE)) < 0.1)
	_check("il chauffe", float(g["def"]["etat"]["chaleur"]) > 0.5)
	# La panne sèche.
	g["def"]["etat"]["q"] = 0.1
	_notices.clear()
	await _passer(3.0, 300.0, func() -> bool: return not _pose("groupe")["def"]["etat"].get("marche", false))
	await _wait(0.5)
	g = _pose("groupe")
	_check("panne seche : il s'arrete, on l'entend", not g["def"]["etat"].get("marche", false) and float(g["def"]["etat"]["q"]) == 0.0 and _noticed("s'arrête"))
	_check("plus de courant dans la maison", (Net.flags.get("alimentes", []) as Array).is_empty() and not server.autonomie.has_power(Layout.PLAYER_HOME))
	# Les gaz : le même groupe, lancé dans la maison.
	server.items[int(g["id"])]["pos"] = Vector3((chez["c"] as Vector3).x, 0.25, (chez["c"] as Vector3).z)
	g["def"]["etat"]["q"] = 3.0
	g["def"]["etat"]["chaleur"] = 0.0
	_goto((chez["c"] as Vector3) + Vector3(1.2, 0.2, 0.0))
	await _wait(0.3)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	_check("lance dans la maison : il tourne aussi", g["def"]["etat"].get("marche", false) and server.autonomie.gassed(_me().global_position))
	_notices.clear()
	await _passer(0.7, 40.0)
	_check("au bout d'une demi-heure : mal a la tete, sans autre explication", _noticed("mal à la tête") and float(corps.get("gaz", 0.0)) > Power.GAZ_TETE)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	_check("coupe", not g["def"]["etat"].get("marche", false) and not server.autonomie.gassed(_me().global_position))
	corps.erase("gaz")
	# On le ressort, et on le relance pour la suite : il restera en marche à la sauvegarde.
	server.items[int(g["id"])]["pos"] = Vector3(dehors.x, 0.25, dehors.z)
	_goto(dehors + Vector3(1.5, 0.2, 0.0))
	await _wait(0.3)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.3)
	_check("ressorti et relance", g["def"]["etat"].get("marche", false) and (Net.flags.get("alimentes", []) as Array) == [Layout.PLAYER_HOME])

	# --- Le potager ---
	var jardin := _jardin()
	_goto(jardin + Vector3(0.0, 0.2, 1.1))
	_me().rotation.y = 0.0      # on regarde vers -z : la parcelle sera en "jardin"
	await _wait(0.4)
	_donner("pelle")
	await _wait(0.2)
	Net.request("craft", [[int(_item("pelle")["uid"])], "frapper"])
	await _wait(0.4)
	var parcelle := _pose("parcelle")
	_check("becher : une parcelle derriere la maison", not parcelle.is_empty() and (parcelle["def"]["pos"] as Vector3).distance_to(jardin) < 0.6 and _crafts.back() == [true, "becher"])
	Net.request("craft", [[int(_item("pelle")["uid"])], "frapper"])
	await _wait(0.4)
	_check("pas deux parcelles au meme endroit", _noticed("la bêche ne mord pas"))
	var pid := int(parcelle["id"])
	vu = await _aim(parcelle["def"]["pos"])
	Net.world.hud.show_target(vu, false)
	_check("l'invite : %s" % Net.world.hud._prompt.text, (Net.world.hud._prompt.text as String).contains("Terre retournée"))
	Net.request_drop(int(_item("pelle")["uid"]))
	await _wait(0.2)
	_donner("haricots")
	_donner("jerrican_eau")
	await _wait(0.2)
	Net.request("use_placed", [pid])
	await _wait(0.3)
	var terre: Dictionary = Net.world_items[pid]["etat"]
	_check("semer : les haricots sont en terre", terre.get("plante", "") == "haricot" and _item("haricots").is_empty())
	var eau := float(terre["eau"])
	Net.request("use_placed", [pid])
	await _wait(0.3)
	terre = Net.world_items[pid]["etat"]
	_check("arroser : la terre boit, le jerrican se vide", float(terre["eau"]) > eau and int(_item("jerrican_eau")["etat"]["q"]) == 19)
	# Les jours passent ; on arrose quand la terre sèche.
	var jour0 := Clock.day(server.time)
	var arrosages := [0]
	await _passer(14.0 * 24.0, 3000.0, func() -> bool:
		var e: Dictionary = server.items[pid]["etat"]
		if float(e["eau"]) < 0.4 and not Garden.is_ripe(e) and not Garden.is_dead(e):
			var jerrican := _item("jerrican_eau")
			if jerrican.is_empty() or int(jerrican["etat"]["q"]) < 3:
				# On est retourné à la pompe : un jerrican plein se porte à deux mains, on pose
				# d'abord le vide.
				if not jerrican.is_empty():
					server.drop_item(1, int(jerrican["uid"]))
				_donner("jerrican_eau")
			Net.request("use_placed", [pid])
			Net.request("use_placed", [pid])
			arrosages[0] += 2
		return Garden.is_ripe(e) or Garden.is_dead(e))
	await _wait(0.3)
	terre = Net.world_items[pid]["etat"]
	var jours := Clock.day(server.time) - jour0
	_check("au bout de %d jours et %d gorgees, les haricots sont bons a prendre (%s)" % [jours, arrosages[0], Garden.describe(terre)], Garden.is_ripe(terre) and jours >= 4 and jours <= 13)
	Net.request("use_placed", [pid])
	await _wait(0.3)
	_check("recolter : des haricots (%d)" % _count("haricots"), _count("haricots") >= 1 and Net.world_items[pid]["etat"].get("plante", "") == "")
	# On ressème de quoi tenir : la parcelle restera plantée à la sauvegarde.
	Net.request("use_placed", [pid])
	await _wait(0.3)
	_check("ressemer avec sa propre recolte", Net.world_items[pid]["etat"].get("plante", "") == "haricot")
	for it: Dictionary in Net.inventory.duplicate():
		if it["type"] in ["haricots", "jerrican_eau", "vers"]:
			Net.request_drop(int(it["uid"]))
	await _wait(0.3)

	# --- Cuisiner, conserver ---
	server.time = floorf(server.time / Clock.DAY) * Clock.DAY + 10.0 * Clock.HOUR
	var foyer := jardin + Vector3(3.0, 0.0, 0.0)
	_goto(foyer + Vector3(0.0, 0.2, 1.2))
	server._add_world_item(server.next_id, "feu", foyer + Vector3(0.0, 0.12, 0.0), {"q": 240.0})
	server.next_id += 1
	for type: String in ["couteau", "carotte", "chou", "casserole_eau"]:
		_donner(type)
	await _wait(0.3)
	Net.request("craft", [[int(_item("carotte")["uid"]), int(_item("couteau")["uid"])], "tailler"])
	await _wait(0.3)
	Net.request("craft", [[int(_item("chou")["uid"]), int(_item("couteau")["uid"])], "tailler"])
	await _wait(0.3)
	_check("emincer une carotte et un chou : trois parts de legumes", _count("legumes") == 3)
	var parts := Net.inventory.filter(func(it: Dictionary) -> bool: return it["type"] == "legumes")
	var pot := int(_item("casserole_eau")["uid"])
	Net.request("craft", [[int(parts[0]["uid"]), int(parts[1]["uid"]), int(_item("casserole_eau")["uid"])], "tourner"])
	await _wait(0.4)
	var soupe := _item("soupe")
	_check("la soupe : deux parts et la casserole d'eau, pres du feu", not soupe.is_empty() and _crafts.back() == [true, "soupe"] and _count("legumes") == 1)
	_check("la soupe est dans la casserole meme : ni casserole d'eau, ni casserole vide a cote", _item("casserole_eau").is_empty() and _item("casserole").is_empty() and int(soupe.get("uid", -1)) == pot)
	_check("elle s'appelle comme elle est (« %s »)" % Items.nom("soupe"), Items.nom("soupe").contains("Casserole"))
	var bols := int(soupe["etat"]["q"])     # trois, plus ou moins selon le savoir-faire de qui cuisine
	corps["faim"] = 20.0
	corps["soif"] = 40.0
	corps.erase("crasse")      # des jours ont passé au potager : la crasse et la peine ne sont pas le sujet ici
	corps["peine"] = 0.0
	Net.request_use(int(soupe["uid"]))
	await _wait(0.3)
	_check("un bol de soupe chaude remonte le moral", _noticed("Un repas chaud"))
	_check("un bol nourrit et desaltere mieux que les legumes crus (%.0f, %.0f)" % [float(corps["faim"]), float(corps["soif"])], float(corps["faim"]) >= 30.0 and float(corps["soif"]) >= 52.0 and bols >= 2 and int(_item("soupe")["etat"]["q"]) == bols - 1)
	# On finit la casserole, part après part : à la dernière, elle est vide et ressert.
	for n in bols - 1:
		corps["faim"] = 20.0
		Net.request_use(pot)
		await _wait(0.3)
	var rendue := Grid.find(Net.inventory, pot)
	_check("la derniere part mangee, il reste la casserole vide", _item("soupe").is_empty() and rendue.get("type", "") == "casserole" and _count("casserole") == 1)
	# Une soupe oubliée tourne : on ne la mange pas pour ravoir la casserole, on la rince à la pompe.
	rendue["type"] = "soupe"
	rendue["etat"] = {"q": 2, "frais": server.time - Clock.HOUR}
	_check("une soupe tournee, a la pompe : jetee, la casserole rincee et remplie", server._fill(rendue, "puits") and rendue["type"] == "casserole_eau" and str(rendue["etat"].get("eau", "")) == "puits")
	rendue["type"] = "soupe"
	rendue["etat"] = {"q": 2, "frais": server.time + Clock.HOUR}
	_check("une bonne soupe, elle, ne se noie pas", not server._fill(rendue, "puits") and rendue["type"] == "soupe")
	rendue["type"] = "casserole"
	rendue["etat"] = {}
	server._send_status(1)
	_donner("viande")
	_donner("sel")
	await _wait(0.2)
	Net.request("craft", [[int(_item("viande")["uid"]), int(_item("sel")["uid"])], "frotter"])
	await _wait(0.3)
	var salee := _item("viande_salee")
	_check("saler la viande : elle se gardera dix jours", not salee.is_empty() and float(salee["etat"]["frais"]) - server.time > 9.5 * Clock.DAY and int(_item("sel")["etat"]["q"]) == 4)
	for it: Dictionary in Net.inventory.duplicate():
		if it["type"] in ["soupe", "viande_salee", "sel", "legumes", "casserole", "couteau"]:
			Net.request_drop(int(it["uid"]))
	await _wait(0.3)

	# --- La pêche ---
	var rx := 40.0
	var rz := Forest.river_z(rx)
	_goto(Vector3(rx, 0.3, rz - Forest.RIVER_HALF - 1.4))
	_donner("canne")
	_donner("vers")
	await _wait(0.8)
	server.time = floorf(server.time / Clock.DAY) * Clock.DAY + 7.2 * Clock.HOUR    # l'aube : la bonne heure
	_check("au bord de l'eau, canne en main", Forest.near_water(_me().global_position, Provisions.PECHE_PORTEE) and not _item("canne").is_empty())
	var prises := 0
	var lancers := 0
	while prises == 0 and lancers < 16 and not _item("canne").is_empty():
		lancers += 1
		if _item("vers").is_empty():
			_donner("vers")
		_notices.clear()
		Net.request_use(int(_item("canne")["uid"]))
		await _wait(0.3)
		if lancers == 1:
			_check("la ligne est a l'eau, un ver au bout ; il faut attendre", server.autonomie.busy(1) and _noticed("un ver au bout") and int(_item("vers")["etat"]["q"]) == 2)
			_check("l'attente est longue (%.0f s)" % float(server.autonomie._taches[1]["reste"]), float(server.autonomie._taches[1]["reste"]) >= 19.0)
		server.autonomie._taches[1]["reste"] = 1.5     # l'essai n'attend pas les vingt à quarante-cinq secondes
		await _wait(2.2)
		prises = _count("poisson")
	_check("ca mord (%d lancer(s)) : un poisson" % lancers, prises >= 1 and _noticed("Ça mord"))
	if not _item("canne").is_empty():
		Net.request_use(int(_item("canne")["uid"]))
		await _wait(0.3)
		_goto(Vector3(rx, 0.3, rz - Forest.RIVER_HALF - 6.0))
		await _wait(0.6)
		_check("s'eloigner, c'est tout perdre", not server.autonomie.busy(1) and _noticed("Tu as bougé"))
	for it: Dictionary in Net.inventory.duplicate():
		if it["type"] in ["canne", "vers", "baton"]:
			Net.request_drop(int(it["uid"]))
	await _wait(0.3)

	# --- Collet, bûches, pompe, poêle ---
	var bois := Forest.free_spot(Vector3(300.0, 0.0, -60.0))
	_goto(bois)
	_donner("collet")
	await _wait(0.6)
	_check("en foret", Forest.in_forest(_me().global_position))
	Net.request_use(int(_item("collet")["uid"]))
	await _wait(0.3)
	var collet := _pose("collet_pose")
	_check("le collet est tendu", not collet.is_empty() and _item("collet").is_empty())
	Net.request("use_placed", [int(collet["id"])])
	await _wait(0.3)
	_check("releve tout de suite : trop tot, il reste en place", _noticed("trop tôt") and not _pose("collet_pose").is_empty())
	collet["def"]["etat"]["t0"] = server.time - 24.0 * Clock.HOUR
	collet["def"]["etat"]["chance"] = 0.0
	collet["def"]["etat"]["couvert"] = true
	Net.request("use_placed", [int(collet["id"])])
	await _wait(0.3)
	_check("le lendemain : un lapin, et le collet revient", not _item("lapin").is_empty() and not _item("collet").is_empty() and not Net.world_items.has(int(collet["id"])))
	_donner("couteau")
	await _wait(0.2)
	Net.request("craft", [[int(_item("lapin")["uid"]), int(_item("couteau")["uid"])], "tailler"])
	await _wait(0.3)
	_check("depecer : deux morceaux de viande", _count("viande") == 2)
	# Un collet reste tendu pour la suite.
	Net.request_use(int(_item("collet")["uid"]))
	await _wait(0.3)
	for it: Dictionary in Net.inventory.duplicate():
		if it["type"] in ["viande", "couteau", "poisson"]:
			Net.request_drop(int(it["uid"]))
	await _wait(0.3)
	var souche := Vector3.INF
	for tr: Array in Forest.trees_near(bois.x, bois.z, 70.0):
		if int(tr[4]) == Forest.K_SOUCHE and (souche == Vector3.INF or Vector2(float(tr[0]) - bois.x, float(tr[1]) - bois.z).length() < Vector2(souche.x - bois.x, souche.z - bois.z).length()):
			souche = Vector3(float(tr[0]), 0.0, float(tr[1]))
	_check("une souche dans le bois", souche != Vector3.INF)
	for it: Dictionary in Net.inventory.duplicate():
		if it["type"] == "jerrican_eau":
			Net.request_drop(int(it["uid"]))     # la hache se tient à deux mains
	await _wait(0.3)
	_donner("hache")
	_goto(souche + Vector3(1.1, 0.3, 0.0))
	await _wait(0.6)
	Net.request_use(int(_item("hache")["uid"]))
	await _wait(0.3)
	_check("la hache attaque la souche", server.autonomie.busy(1))
	server.autonomie._taches[1]["reste"] = 1.0
	await _wait(1.6)
	_check("deux buches (l'une aux pieds si les bras n'y suffisent pas)", _count("buche") >= 1 and _noticed("deux bûches"))
	Net.request_use(int(_item("hache")["uid"]))
	await _wait(0.3)
	_check("la meme souche ne redonne rien", not server.autonomie.busy(1) and _noticed("plus rien à tirer"))
	Net.request_drop(int(_item("hache")["uid"]))
	await _wait(0.2)
	# La pompe à main du lotissement.
	var pompe := Vector3.INF
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "pompe_main" and absf((Net.world_items[id]["pos"] as Vector3).x) < 60.0:
			pompe = Net.world_items[id]["pos"]
	_goto(Vector3(pompe.x + 1.0, 0.3, pompe.z))
	while not _item("jerrican").is_empty():     # celui qu'on a vidé au potager : sinon c'est lui que la pompe remplirait
		Net.request_drop(int(_item("jerrican")["uid"]))
		await _wait(0.3)
	await _wait(0.3)
	corps["soif"] = 30.0
	Net.request("use_placed", [_find("pompe_main")])
	await _wait(0.3)
	_check("la pompe du lotissement donne a boire sans courant", float(corps["soif"]) > 50.0)
	_donner("bouteille")
	await _wait(0.2)
	Net.request("use_placed", [_find("pompe_main")])
	await _wait(0.3)
	_check("et remplit une bouteille d'eau de puits", _item("eau").get("etat", {}).get("eau", "") == "puits")
	# On s'y lave, sans savon : l'eau seule rince, sans venir à bout de tout.
	corps["souille"] = 0.9
	corps["crasse"] = 0.5
	_notices.clear()
	_me()._interact({"kind": "item", "id": _find("pompe_main")}, true)    # F devant la pompe
	await _wait(0.3)
	_check("F a la pompe : on se rince, il faudrait du savon", float(corps["souille"]) < 0.5 and float(corps["souille"]) > 0.2 and _noticed("il faudrait du savon"))
	_check("la bouteille n'y est pas passee", Items.quantity("eau", _item("eau")["etat"]) == int(Items.TYPES["eau"]["q"]))
	# Le poêle d'une maison du lotissement.
	var poele := {}
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "poele" and absf((Net.world_items[id]["pos"] as Vector3).x) < 60.0:
			poele = {"id": id, "def": Net.world_items[id]}
	_check("un poele dans une maison du lotissement", not poele.is_empty())
	var maison := Layout.building_at(poele["def"]["pos"])
	var devant: Vector3 = (poele["def"]["pos"] as Vector3).lerp(maison["c"], 0.35)
	_goto(Vector3(devant.x, 0.2, devant.z))
	await _wait(0.5)
	var froid: float = server._body_context(1, pdata)["air"]
	_donner("allumettes")
	await _wait(0.2)
	Net.request("use_placed", [int(poele["id"])])
	await _wait(0.3)
	_check("une buche, une allumette : le poele tire", float(Net.world_items[int(poele["id"])]["etat"]["q"]) >= 150.0 and int(_item("allumettes")["etat"]["q"]) == 7)
	var chaud: float = server._body_context(1, pdata)["air"]
	_check("la maison est tiede (%.0f degres au lieu de %.0f)" % [chaud, froid], chaud >= Provisions.POELE_AIR and chaud > froid + 3.0)
	_check("on y cuisine comme sur un feu", server._near_fire(_me().global_position))
	# Le groupe a tourné jusqu'à la panne sèche pendant que le potager poussait : un plein, et on relance.
	g = _pose("groupe")
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "groupe" and Power.distance_to_building(chez, Net.world_items[id]["pos"]) < Power.PORTEE:
			g = {"id": id, "def": Net.world_items[id]}
	_check("pendant ces jours, le groupe s'est arrete tout seul", not g["def"]["etat"].get("marche", false))
	g["def"]["etat"]["q"] = 4.0
	g["def"]["etat"]["chaleur"] = 0.0
	_goto(dehors + Vector3(1.5, 0.2, 0.0))
	await _wait(0.4)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.4)
	_check("un plein, et il repart", Net.world_items[int(g["id"])]["etat"].get("marche", false) and (Net.flags.get("alimentes", []) as Array) == [Layout.PLAYER_HOME])
	server.save()
	_goto(Vector3(300.0, 0.2, 20.0))      # loin du groupe : le son du moteur s'arrête avant de quitter
	await _wait(1.5)


## Après "autonomie" : chez l'hôte relancé, ou chez un joueur qui rejoint. Tout ce qui était
## installé l'est resté, dans le même état.
func _autonomie_suite() -> void:
	var chez := Layout.building(Layout.PLAYER_HOME)
	var jardin := _jardin()
	_goto(jardin + Vector3(0.0, 0.2, -1.3))
	await _wait(1.0)
	var parcelle := _pose("parcelle")
	_check("la parcelle est toujours derriere la maison, semee", not parcelle.is_empty() and (parcelle["def"]["pos"] as Vector3).distance_to(jardin) < 0.6
		and parcelle["def"]["etat"].get("plante", "") == "haricot")
	var g := {}
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "groupe" and Power.distance_to_building(chez, Net.world_items[id]["pos"]) < Power.PORTEE:
			g = {"id": id, "def": Net.world_items[id]}
	_check("le groupe est devant la maison, en marche, de l'essence dans le reservoir", not g.is_empty() and g["def"]["etat"].get("marche", false) and float(g["def"]["etat"].get("q", 0.0)) > 1.0)
	_check("la maison a toujours du courant %s" % str(Net.flags.get("alimentes", [])), (Net.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME) and not Net.flags.get("courant", true))
	var collets := 0
	var poeles := 0
	var pompes := 0
	for id in Net.world_items:
		var def: Dictionary = Net.world_items[id]
		collets += 1 if def["type"] == "collet_pose" else 0
		pompes += 1 if def["type"] == "pompe_main" else 0
		poeles += 1 if def["type"] == "poele" and float(def["etat"].get("q", 0.0)) > 0.0 else 0
	_check("un collet tendu dans le bois", collets == 1)
	_check("un poele qui brule encore", poeles == 1)
	_check("toujours cinq pompes, pas une de plus", pompes == 5)
	var vu: Dictionary = await _aim(parcelle["def"]["pos"])
	Net.world.hud.show_target(vu, false)
	_check("l'invite de la parcelle : %s" % Net.world.hud._prompt.text, vu.get("kind", "") == "item" and (Net.world.hud._prompt.text as String).contains("Semer, arroser"))
	if Net.server != null:
		var server: Node = Net.server
		_check("chez l'hote : le courant est compte pour la maison", server.autonomie.has_power(Layout.PLAYER_HOME))
		_check("les reservoirs des voitures et les souches sont retenus", server.autonomie.souches.size() == 1)
		_goto(Vector3(300.0, 0.2, 20.0))      # loin du groupe : le son du moteur s'arrête avant de quitter
		await _wait(1.5)
		return
	# Chez celui qui a rejoint : ses demandes passent par l'hôte, le résultat revient.
	var haricots := _find("haricots")
	_check("les haricots recoltes sont restes par terre", haricots >= 0)
	var jerrican := _find("jerrican_eau")
	_check("le jerrican aussi", jerrican >= 0)
	if jerrican < 0:
		return
	var p: Vector3 = Net.world_items[jerrican]["pos"]
	_goto(Vector3(p.x, 0.2, p.z + 0.8))
	await _wait(0.5)
	Net.request_pickup(jerrican)
	await _wait(0.6)
	_check("jerrican ramasse", not _item("jerrican_eau").is_empty())
	_goto(jardin + Vector3(0.0, 0.2, -1.3))
	await _wait(0.5)
	var avant := float(parcelle["def"]["etat"].get("eau", 0.0))
	var gorgees := int(_item("jerrican_eau")["etat"]["q"])
	Net.request("use_placed", [int(parcelle["id"])])
	await _wait(0.8)
	parcelle = _pose("parcelle")
	_check("arroser a distance : la terre a bu, ou elle etait detrempee", float(parcelle["def"]["etat"].get("eau", 0.0)) > avant or _noticed("détrempée"))
	# La dernière gorgée versée, le jerrican redevient vide (il change de type).
	var reste := int(_item("jerrican_eau").get("etat", {}).get("q", 0))
	_check("le jerrican a perdu une gorgee, ou rien si la terre n'en voulait pas", reste == gorgees - (0 if _noticed("détrempée") else 1))
	_goto(Layout.doorstep(chez, 3.0) + Vector3(1.5, 0.2, 0.0))
	await _wait(0.5)
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.8)
	_check("couper le groupe a distance : la maison n'a plus de courant", not Net.world_items[int(g["id"])]["etat"].get("marche", true)
		and not (Net.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME))
	Net.request("use_placed", [int(g["id"])])
	await _wait(0.8)
	_check("et le relancer", Net.world_items[int(g["id"])]["etat"].get("marche", false) and (Net.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME))
	_goto(Vector3(300.0, 0.2, 20.0))
	await _wait(1.5)


## Un potager derrière la maison : des parcelles à tous les stades.
func _vue_potager() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var jardin := _jardin() + Vector3(0.0, 0.0, -1.0)
	var etats := [
		{"plante": "", "eau": 0.2}, {"plante": "carotte", "pousse": 0.15, "eau": 0.7, "sante": 1.0}, {"plante": "pomme_de_terre", "pousse": 0.6, "eau": 0.6, "sante": 1.0},
		{"plante": "chou", "pousse": 1.05, "eau": 0.5, "sante": 1.0}, {"plante": "tomate", "pousse": 1.1, "eau": 0.6, "sante": 1.0}, {"plante": "haricot", "pousse": 1.1, "eau": 0.3, "sante": 1.0},
		{"plante": "carotte", "pousse": 1.5, "eau": 0.5, "sante": 1.0}, {"plante": "tomate", "pousse": 0.7, "eau": 0.02, "sante": 0.0}, {"plante": "chou", "pousse": 0.55, "eau": 0.95, "sante": 0.7, "malade": true},
	]
	for i in etats.size():
		var p := jardin + Vector3(-1.7 + 1.7 * float(i % 3), 0.07, -1.7 * float(i / 3))
		server._add_world_item(server.next_id, "parcelle", p, etats[i])
		server.next_id += 1
	server._add_world_item(server.next_id, "pelle", jardin + Vector3(2.9, 0.03, -1.0), {})
	server.next_id += 1
	server._add_world_item(server.next_id, "jerrican_eau", jardin + Vector3(-2.9, 0.21, -0.4), {"q": 20})
	server.next_id += 1
	_goto(jardin + Vector3(0.6, 0.2, 2.6))
	await _wait(2.0)
	await _aim(jardin + Vector3(0.0, 0.1, -1.6))
	await _wait(20.0)
	await _shot()


## Le soir, plus de courant dans la vallée : un groupe tourne devant la maison, et elle est éclairée.
func _vue_generateur() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var chez := Layout.building(Layout.PLAYER_HOME)
	server.flags["courant"] = false
	server.meteo = "clair"
	server._meteo_dans = 1.0e12
	var dehors := Layout.doorstep(chez, 2.2) + Vector3(3.2, 0.0, 0.0)
	server._add_world_item(server.next_id, "groupe", Vector3(dehors.x, 0.25, dehors.z), {"q": 4.0, "marche": true, "usure": 0.1, "chaleur": 0.2, "panne": false})
	server.next_id += 1
	server._add_world_item(server.next_id, "essence", Vector3(dehors.x + 0.7, 0.15, dehors.z + 0.2), {"q": 2})
	server.next_id += 1
	server.set_door(Layout.PLAYER_HOME, true)
	server.autonomie._survey()
	server._send_clock()
	var dir := float(chez["dir"])
	var rue := Layout.doorstep(chez, 7.5) + Vector3(5.5, 0.0, 0.0)
	_goto(Vector3(rue.x, 0.2, rue.z))
	await _wait(2.0)
	await _aim((chez["c"] as Vector3) + Vector3(1.2, 1.3, dir * float(chez["d"]) / 2.0))
	await _wait(20.0)
	await _shot()




# --- Les morts en nombre ne se confondent pas ---

## Plus petite distance entre deux corps de cette liste de fiches (ceux qui ont un corps).
func _au_plus_pres(fiches: Array) -> float:
	var places := []
	for f: Dictionary in fiches:
		var n: Node3D = Net.world.actor_node(int(f["id"]))
		if n != null:
			places.append(n.global_position)
	var dmin := INF
	for i in places.size():
		for j in range(i + 1, places.size()):
			dmin = minf(dmin, Vector2(places[i].x - places[j].x, places[i].z - places[j].z).length())
	return dmin


## Temps moyen d'une image de physique (ms), mesuré sur "secondes".
func _cout_physique(secondes: float) -> float:
	var total := 0.0
	var n := 0
	var t := 0.0
	while t < secondes:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		total += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		n += 1
	return total / float(maxi(1, n)) * 1000.0


## Devant un meuble du bâtiment, à "recul" mètres de son bord, du côté du centre de la pièce.
func _devant_meuble(b: Dictionary, f: Dictionary, recul := 0.7) -> Vector3:
	var p: Vector3 = f["pos"]
	var size: Vector3 = f["size"]
	var vers: Vector3 = (b["c"] as Vector3) - p
	if absf(vers.x) > absf(vers.z):
		return Vector3(p.x + signf(vers.x) * (size.x / 2.0 + recul), 0.2, p.z)
	return Vector3(p.x, 0.2, p.z + signf(vers.z) * (size.z / 2.0 + recul))


## Une maison du lotissement ou d'un bourg dont la cuisinière est de ce genre : {b, f}.
func _maison_a(genre: String) -> Dictionary:
	for b: Dictionary in Layout.buildings():
		if b["kind"] != "maison" or int(b["id"]) == Layout.PLAYER_HOME or Provisions.cooker_kind(int(b["id"]), Net.server.graine) != genre:
			continue
		for f: Dictionary in Layout.furniture(b):
			if Containers.genre(f) == "cuisiniere":
				return {"b": b, "f": f}
	return {}


## Fait bouillir une casserole d'eau de rivière là où l'on est. Renvoie vrai si l'eau est devenue sûre.
func _bouillir() -> bool:
	_donner("casserole_eau", {"eau": "riviere"})
	await _wait(0.3)
	var pot := _item("casserole_eau")
	Net.request("craft", [[int(pot["uid"])], "tourner"])
	await _wait(0.5)
	pot = _item("casserole_eau")
	var sure: bool = pot.get("etat", {}).get("eau", "") == "sure"
	Net.server.players[Net.my_name]["items"].erase(Net.server._find(Net.server.players[Net.my_name]["items"], int(pot["uid"])))
	Net.server._changed(1, Net.server.players[Net.my_name])
	await _wait(0.2)
	return sure


func _cuisine() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var pdata: Dictionary = srv.players[Net.my_name]
	var home := Layout.building(Layout.PLAYER_HOME)
	srv.time_factor = 0.0

	# 1. La table : on y pose ce qu'on tient, là où l'on regarde.
	var cle := Layout.store_key(Layout.PLAYER_HOME, 0)
	var table: Dictionary = Net.furniture_now(cle)["f"]
	_check("le premier meuble de la maison est sa table", table["type"] == "table" and Containers.has_top(table))
	var haut: float = (table["pos"] as Vector3).y + (table["size"] as Vector3).y / 2.0
	# Ce qui s'y trouve au début de la partie (un livre, une pomme, des allumettes) y repose déjà.
	var deja := []
	for id in Net.world_items:
		if Containers.on_top(table, Net.world_items[id]["pos"]):
			deja.append(id)
	_check("ce qui traine sur la table au debut y repose (%d objets)" % deja.size(), deja.size() >= 2)
	for id: int in deja:
		srv.items.erase(id)
		Net.broadcast_item_removed(id)
	_goto(_devant_meuble(home, table))
	await _wait(0.4)
	var point := Vector3((table["pos"] as Vector3).x - 0.45, haut, (table["pos"] as Vector3).z)
	var vise: Dictionary = await _aim(point)
	_check("on vise la table", vise.get("kind", "") == "furniture" and vise.get("type", "") == "table" and vise.has("point"))
	_check("mains vides : rien ne s'offre devant la table", not (Net.world.hud._prompt as Label).text.contains("Poser"))
	_donner("conserve")
	await _en_main("conserve")
	var boite := int(_item("conserve")["uid"])
	vise = await _aim(point)
	await _wait(0.2)
	_check("une boite en main : la table s'offre (%s)" % (Net.world.hud._prompt as Label).text, (Net.world.hud._prompt as Label).text.contains("[F] Poser dessus"))
	_me()._interact(vise, true)
	await _wait(0.4)
	var posee: Dictionary = Net.world_items.get(boite, {})
	_check("[F] : la boite quitte la main et se retrouve sur la table", _item("conserve").is_empty() and not posee.is_empty() and Containers.on_top(table, posee["pos"]))
	_check("la ou l'on visait (a %.2f m)" % (Vector2((posee["pos"] as Vector3).x - point.x, (posee["pos"] as Vector3).z - point.z).length() if not posee.is_empty() else 9.0), not posee.is_empty() and Vector2((posee["pos"] as Vector3).x - point.x, (posee["pos"] as Vector3).z - point.z).length() < 0.15)
	_check("chacun la voit : un corps a viser sur le plateau", Net.world._item_nodes.has(boite) and absf((Net.world._item_nodes[boite] as Node3D).global_position.y - haut) < 0.3)
	# Un livre visé au même endroit va à côté, sans chevaucher.
	_donner("livre")
	await _en_main("livre")
	var livre := int(_item("livre")["uid"])
	Net.request("put_on", [cle, (posee["pos"] as Vector3)])
	await _wait(0.4)
	var pose2: Dictionary = Net.world_items.get(livre, {})
	var tb: Vector3 = Items.TYPES["conserve"]["taille"]
	var tl: Vector3 = Items.TYPES["livre"]["taille"]
	_check("un livre pose au meme endroit va a cote, sans chevaucher", not pose2.is_empty() and Containers.on_top(table, pose2["pos"])
		and (absf((pose2["pos"] as Vector3).x - (posee["pos"] as Vector3).x) >= (tb.x + tl.x) / 2.0 or absf((pose2["pos"] as Vector3).z - (posee["pos"] as Vector3).z) >= (tb.z + tl.z) / 2.0))
	# Une planche (deux mains) : elle tient sur la table si le plateau est assez grand, sinon on le dit.
	_donner("planche")
	await _en_main("planche")
	var planche := int(_item("planche")["uid"])
	_notices.clear()
	Net.request("put_on", [cle, table["pos"]])
	await _wait(0.4)
	var tient: bool = (Items.TYPES["planche"]["taille"] as Vector3).x <= (table["size"] as Vector3).x and (Items.TYPES["planche"]["taille"] as Vector3).z <= (table["size"] as Vector3).z
	_check("une planche : %s" % ("elle se pose ou la table est pleine" if tient else "trop longue, elle ne tient pas dessus"), (Net.world_items.has(planche) or _noticed("plus de place")) if tient else (_noticed("ne tient pas") and not _item("planche").is_empty()))
	if not _item("planche").is_empty():
		Net.request_drop(planche)
		await _wait(0.3)
	# De trop loin, ou sur un meuble sans dessus : rien.
	_donner("pomme")
	await _en_main("pomme")
	var lit := -1
	var meubles := Layout.furniture(home)
	for i in meubles.size():
		if meubles[i]["type"] == "lit":
			lit = Layout.store_key(Layout.PLAYER_HOME, i)
	Net.request("put_on", [lit, meubles[lit % 100]["pos"]])
	await _wait(0.3)
	_check("on ne pose rien sur un lit de cette facon", not _item("pomme").is_empty())
	_goto(Layout.doorstep(home, 3.0) + Vector3(0, 0.2, 0))
	await _wait(0.3)
	Net.request("put_on", [cle, table["pos"]])
	await _wait(0.3)
	_check("ni de dehors, a travers le mur", not _item("pomme").is_empty())
	_goto(_devant_meuble(home, table))
	await _wait(0.3)
	# On reprend la boîte d'un geste, comme n'importe quel objet à vue.
	Net.request_drop(int(_item("pomme")["uid"]))
	await _wait(0.3)
	vise = await _aim(posee["pos"])
	_check("la boite posee se vise", vise.get("kind", "") == "item" and int(vise.get("id", -1)) == boite)
	_me()._interact(vise, false)
	await _wait(0.4)
	_check("[E] : on la reprend", not _item("conserve").is_empty() and not Net.world_items.has(boite))
	# La table poussée emporte ce qui est dessus.
	var avant: Vector3 = Net.world_items[livre]["pos"]
	var fait: float = srv._move_furniture(cle, Vector3(0.3, 0.0, 0.0))
	await _wait(0.3)
	var apres: Vector3 = Net.world_items[livre]["pos"]
	_check("la table poussee de %.2f m emporte le livre (%.2f m)" % [fait, apres.distance_to(avant)], fait > 0.1 and absf(apres.distance_to(avant) - fait) < 0.01 and Containers.on_top(Net.furniture_now(cle)["f"], apres))

	# 2. La cuisinière de la maison : c'est un meuble, on l'ouvre, on y cuit.
	var four := _meuble(home, "cuisiniere")
	_check("la maison des joueurs a une cuisiniere", four >= 0)
	srv.flags["courant"] = false
	srv.flags["alimentes"] = []
	var gaz := _maison_a("gaz")
	var elec := _maison_a("electrique")
	_check("des cuisinieres a gaz et des electriques dans la vallee", not gaz.is_empty() and not elec.is_empty())
	# À gaz : le courant est coupé, elle marche quand même, jusqu'à la bouteille vide.
	var gid := int(gaz["b"]["id"])
	_goto(_devant_meuble(gaz["b"], gaz["f"]))
	await _wait(0.5)
	var bouteille := Provisions.cooker_bottle(gid, srv.graine)
	_check("sans rien allumer, une cuisiniere a gaz ne rechauffe pas la piece", not srv._near_fire(_me().global_position))
	_check("courant coupe, cuisiniere a gaz : l'eau bout", await _bouillir())
	_check("la bouteille a baisse d'une cuisson (sur %d)" % bouteille, int(srv.autonomie.cuissons.get(gid, 0)) == 1)
	srv.autonomie.cuissons[gid] = bouteille - 1
	_check("la derniere cuisson de la bouteille", await _bouillir() and int(srv.autonomie.cuissons[gid]) == bouteille)
	_notices.clear()
	_check("bouteille vide : l'eau ne bout plus", not await _bouillir())
	_check("et on se dit pourquoi", _noticed("bouteille de gaz est vide"))
	var garde: Dictionary = srv.autonomie.save_data()
	_check("la sauvegarde retient les bouteilles entamees", int((garde.get("cuissons", {}) as Dictionary).get(gid, 0)) == bouteille)
	# Électrique : rien sans courant ; avec un groupe qui alimente la maison, elle chauffe.
	var eid := int(elec["b"]["id"])
	_goto(_devant_meuble(elec["b"], elec["f"]))
	await _wait(0.5)
	_notices.clear()
	_check("courant coupe, cuisiniere electrique : l'eau ne bout pas", not await _bouillir())
	_check("et on se dit pourquoi", _noticed("il n'y a pas de courant"))
	srv.flags["alimentes"] = [eid]
	_check("un groupe alimente la maison : l'eau bout", await _bouillir())
	_check("l'electrique ne touche a aucune bouteille", not srv.autonomie.cuissons.has(eid))
	srv.flags["alimentes"] = []
	srv.flags["courant"] = true
	_check("le courant du reseau revenu : elle marche aussi", await _bouillir())
	_check("le four s'ouvre comme un meuble", Layout.store_at(_meuble(elec["b"], "cuisiniere")).get("genre", "") == "cuisiniere")

	# 3. Le poêle et la pompe : on ne passe plus au travers, et les chemins les contournent.
	for type: String in ["poele", "pompe_main"]:
		var fixe := {}
		for id in Net.world_items:
			if Net.world_items[id]["type"] == type and absf((Net.world_items[id]["pos"] as Vector3).x) < 70.0:
				fixe = Net.world_items[id]
		_check("%s : il y en a au lotissement" % type, not fixe.is_empty())
		if fixe.is_empty():
			continue
		var fp: Vector3 = fixe["pos"]
		var taille: Vector3 = Items.TYPES[type]["taille"]
		# Du côté libre (vers le centre de la maison pour le poêle), on marche droit dessus.
		var b := Layout.building_at(fp)
		var vers := Vector3(1, 0, 0)
		if not b.is_empty():
			vers = ((b["c"] as Vector3) - fp)
			vers = Vector3(signf(vers.x), 0, 0) if absf(vers.x) > absf(vers.z) else Vector3(0, 0, signf(vers.z))
		var depart := Vector3(fp.x, 0.2, fp.z) + vers * 1.6
		_goto(depart)
		var me := _me()
		me.rotation.y = atan2(vers.x, vers.z)     # face à l'objet
		await _wait(0.3)
		Input.action_press("avancer")
		await _wait(1.6)
		Input.action_release("avancer")
		await _wait(0.2)
		var reste := Vector2(me.global_position.x - fp.x, me.global_position.z - fp.z).length()
		var bord := (taille.x if vers.x != 0.0 else taille.z) / 2.0
		_check("%s : on bute dessus (arrete a %.2f m du centre, parti de 1.60)" % [type, reste], reste < 1.2 and reste >= bord + 0.2 and me.global_position.distance_to(depart) > 0.3)
		var grille: RefCounted = null
		for z: Dictionary in Net.world._grids:
			if (z["rect"] as Rect2).has_point(Vector2(fp.x, fp.z)):
				grille = z["grid"]
		_check("%s : les chemins des morts le contournent" % type, grille != null and not grille.is_free(Vector3(fp.x, 0.0, fp.z)) and not grille.line_free(Vector3(fp.x, 0.0, fp.z) - vers * 1.2, Vector3(fp.x, 0.0, fp.z) + vers * 1.2) == true)
		# Il se vise et s'utilise toujours.
		_goto(depart - vers * 0.5)
		await _wait(0.3)
		vise = await _aim(fp)
		_check("%s : il se vise toujours" % type, vise.get("kind", "") == "item")
	_goto(Layout.standing_spot(home, 1) + Vector3(0, 0.2, 0))
	await _wait(0.5)

	# 4. Pour la suite (cuisine-suite) : dans la maison à la bouteille vide, de quoi cuire, poser
	# et clouer, laissé par terre devant la cuisinière. Puis on sauvegarde.
	var devant := _devant_meuble(gaz["b"], gaz["f"], 1.0)
	var k := 0
	for lot: Array in [["casserole_eau", {"eau": "riviere"}], ["conserve", {}], ["planche", {}], ["marteau", {}], ["clous", {}]]:
		var etat: Dictionary = Items.new_state(lot[0], srv.time)
		etat.merge(lot[1], true)
		srv._add_world_item(srv.next_id, lot[0], Vector3(devant.x + 0.25 * (k - 2), 0.1, devant.z + 0.25 * (k % 2)), etat)
		srv.next_id += 1
		k += 1
	srv.save()
	var relu: Variant = str_to_var(FileAccess.get_file_as_string(srv.save_file))
	_check("la sauvegarde ecrite retient la bouteille vide", int(((relu as Dictionary).get("autonomie", {}) as Dictionary).get("cuissons", {}).get(gid, -1)) == bouteille)


## Après un vrai redémarrage de l'hôte (sauvegarde de « cuisine »). Chez l'hôte : la bouteille
## de gaz vidée l'est restée. Chez un joueur qui a rejoint : la même cuisinière ne chauffe plus,
## et il pose sur la table, pose une planche, la cloue et l'arrache, par ses seules demandes.
func _cuisine_suite() -> void:
	# La maison se retrouve par ce qu'on y a laissé : une casserole d'eau de rivière.
	var marque := -1
	for id in Net.world_items:
		var def: Dictionary = Net.world_items[id]
		if def["type"] == "casserole_eau" and def.get("etat", {}).get("eau", "") == "riviere" and not Layout.building_at(def["pos"]).is_empty():
			marque = id
	_check("ce qu'on avait laisse devant la cuisiniere y est toujours", marque >= 0)
	if marque < 0:
		return
	var b := Layout.building_at(Net.world_items[marque]["pos"])
	var bid := int(b["id"])
	var four := {}
	var table := {}
	var cle := -1
	var meubles := Layout.furniture(b)
	for i in meubles.size():
		if Containers.genre(meubles[i]) == "cuisiniere":
			four = meubles[i]
		elif cle < 0 and meubles[i]["type"] == "table" and Containers.has_top(meubles[i]):
			cle = Layout.store_key(bid, i)
			table = Net.furniture_now(cle)["f"]
	_check("la maison a sa cuisiniere et une table", not four.is_empty() and cle >= 0)
	if four.is_empty() or cle < 0:
		return
	if Net.server != null:
		var srv: Node = Net.server
		srv.time_factor = 0.0
		srv.flags["courant"] = false
		srv.flags["alimentes"] = []
		var bouteille := Provisions.cooker_bottle(bid, srv.graine)
		_check("c'est bien une cuisiniere a gaz", Provisions.cooker_kind(bid, srv.graine) == "gaz")
		_check("hote relance : la bouteille videe l'est restee (%d cuissons sur %d)" % [int(srv.autonomie.cuissons.get(bid, 0)), bouteille], int(srv.autonomie.cuissons.get(bid, 0)) == bouteille)
		_goto(_devant_meuble(b, four))
		await _wait(0.5)
		_notices.clear()
		_check("l'eau n'y bout toujours pas", not await _bouillir())
		_check("et on se dit pourquoi", _noticed("bouteille de gaz est vide"))
		return

	# Chez celui qui a rejoint : tout passe par des demandes à l'hôte.
	_check("on n'est pas l'hote", Net.server == null)
	var pos: Vector3 = Net.world_items[marque]["pos"]
	_goto(Vector3(pos.x, 0.2, pos.z))
	await _wait(0.5)
	var ramasse := true
	for type: String in ["casserole_eau", "conserve", "marteau", "clous"]:
		var id := marque if type == "casserole_eau" else _find(type)
		Net.request_pickup(id)
		await _wait(0.4)
		ramasse = ramasse and not _item(type).is_empty()
	_check("le joueur qui a rejoint ramasse ce qui traine", ramasse)
	# La cuisinière à gaz vidée par l'hôte avant son redémarrage : rien n'y cuit.
	_goto(_devant_meuble(b, four))
	await _wait(0.4)
	_notices.clear()
	Net.request("craft", [[int(_item("casserole_eau")["uid"])], "tourner"])
	await _wait(0.8)
	_check("la bouteille de gaz est restee vide : l'eau ne bout pas", _item("casserole_eau").get("etat", {}).get("eau", "") == "riviere")
	_check("et l'hote dit pourquoi", _noticed("bouteille de gaz est vide"))
	# La casserole se lâche le dos tourné à la table, pour ne pas gêner la visée ensuite.
	var dos: Vector3 = _me().global_position * 2.0 - (table["pos"] as Vector3)
	await _aim(Vector3(dos.x, _me().global_position.y, dos.z))
	Net.request_drop(int(_item("casserole_eau")["uid"]))
	await _wait(0.4)

	# Poser sur la table, là où l'on regarde ; reprendre.
	_goto(_devant_meuble(b, table))
	await _wait(0.4)
	await _ranger("marteau")     # ramassé, il est resté dans une main : c'est la boîte qu'on veut poser
	await _en_main("conserve")
	_check("la boite en main, le marteau en poche", _slot("conserve") == "main" and _slot("marteau") == "poche")
	var boite := int(_item("conserve")["uid"])
	var haut: float = (table["pos"] as Vector3).y + (table["size"] as Vector3).y / 2.0
	var point := Vector3((table["pos"] as Vector3).x, haut, (table["pos"] as Vector3).z)
	var vise: Dictionary = await _aim(point)
	await _wait(0.2)
	_check("la table s'offre a qui tient une boite (%s)" % (Net.world.hud._prompt as Label).text, vise.get("kind", "") == "furniture" and (Net.world.hud._prompt as Label).text.contains("[F] Poser dessus"))
	_me()._interact(vise, true)
	await _wait(0.6)
	var posee: Dictionary = Net.world_items.get(boite, {})
	_check("[F] : la boite est sur la table, chez lui comme chez l'hote", _item("conserve").is_empty() and not posee.is_empty() and Containers.on_top(table, posee["pos"]))
	_check("elle a son corps sur le plateau", Net.world._item_nodes.has(boite) and absf((Net.world._item_nodes[boite] as Node3D).global_position.y - haut) < 0.3)
	if not posee.is_empty():
		Net.request_pickup(boite)
		await _wait(0.6)
		_check("il la reprend", not _item("conserve").is_empty() and not Net.world_items.has(boite))

	# Poser une planche contre la porte, la clouer marteau en main, l'arracher.
	await _ranger("conserve")
	await _ranger("marteau")
	if Net.doors[bid]["open"]:
		_goto(Layout.doorstep(b, -1.2) + Vector3(0, 0.2, 0))
		await _wait(0.3)
		Net.request("toggle_door", [bid])
		await _wait(0.5)
	var planche := _find("planche")
	var pp: Vector3 = Net.world_items[planche]["pos"] if planche >= 0 else Vector3.ZERO
	_goto(Vector3(pp.x, 0.2, pp.z))
	await _wait(0.3)
	Net.request_pickup(planche)
	await _wait(0.5)
	_check("la planche se prend a deux mains", _slot("planche") == "main")
	_goto(Layout.doorstep(b, -1.2) + Vector3(0, 0.2, 0))
	await _wait(0.4)
	Net.request("board", ["porte", bid])
	await _wait(0.6)
	_check("posee contre la porte fermee : elle quitte les mains", _item("planche").is_empty() and Windows.leaning(Net.doors[bid]) == 1 and int(Net.doors[bid]["planches"]) == 0)
	_check("marteau en main", await _prendre_en_main("marteau"))
	var clous := await _clouer("porte", bid)
	_check("clouee par le joueur qui a rejoint (%d clous)" % clous, clous >= Windows.CLOUS_PAR_PLANCHE and int(Net.doors[bid]["planches"]) == 1 and Windows.leaning(Net.doors[bid]) == 0)
	_notices.clear()
	Net.request("toggle_door", [bid])
	await _wait(0.5)
	_check("la porte clouee ne s'ouvre plus", Net.doors[bid]["open"] == false and _noticed("barricadée"))
	var duree := await _arracher("porte", bid, 14.0)
	_check("il arrache les clous un a un, marteau en main (%.1f s)" % duree, duree > 0.0 and int(Net.doors[bid]["planches"]) == 0)
	await _wait(0.4)
	_check("la planche lui revient", _planches_la() >= 1)


func _foule() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var pop = srv.pop
	var home := Layout.building(Layout.PLAYER_HOME)
	var rue := Vector3(-14.0, 0.0, 0.0)
	_goto(Vector3(-26.0, 0.2, 0.0))
	await _wait(0.3)

	# 1. Douze morts nés au même point. Sans la règle, ils restent l'un dans l'autre.
	Actor.separe = false
	var tas := []
	for i in 12:
		var m := _mort_simple(rue, 100.0)
		m["vue"] = 0.0
		m["ouie"] = 0.0
		tas.append(m)
	await _wait(1.6)
	var corps := 0
	for m: Dictionary in tas:
		corps += 1 if Net.world.actor_node(int(m["id"])) != null else 0
	_check("douze morts ont pris corps au meme endroit (%d)" % corps, corps == 12)
	var confondus := _au_plus_pres(tas)
	_check("sans la regle, ils se confondent (au plus pres : %.2f m)" % confondus, confondus < 0.1)
	Actor.separe = true
	await _wait(2.5)
	var ecartes := _au_plus_pres(tas)
	_check("avec elle, en deux secondes et demie plus aucun n'est dans un autre (au plus pres : %.2f m)" % ecartes, ecartes > 0.4)
	var loin := 0.0
	for m: Dictionary in tas:
		loin = maxf(loin, Vector2((m["pos"] as Vector3).x - rue.x, (m["pos"] as Vector3).z - rue.z).length())
	_check("ils restent un groupe (le plus loin a %.1f m)" % loin, loin < 5.0)
	for m: Dictionary in tas:
		pop.actors.erase(int(m["id"]))
	await _wait(0.5)

	# 2. Huit morts devant une porte fermée. Rideaux tirés : ils n'ont que le bruit, et la porte.
	var id_porte := int(home["id"])
	var porte: Vector3 = Layout.doors()[id_porte]["pos"]
	_goto(Layout.standing_spot(home, 1) + Vector3(0, 0.2, 0))
	srv.set_door(id_porte, false)
	srv.doors[id_porte]["hp"] = 100000.0    # qu'elle tienne le temps de la mesure
	for w: Dictionary in Windows.of_building(id_porte):
		srv._window_state(int(w["id"]))["rideau"] = true
		srv._window_changed(int(w["id"]))
	await _wait(0.4)
	var foule := []
	var parvis := Layout.doorstep(home, 7.0)
	for i in 8:
		foule.append(_mort_simple(parvis + Vector3(-3.5 + float(i), 0.0, float(i % 2) * 1.5), 100.0))
	await _wait(1.0)
	_actor_events.clear()
	var t := 0.0
	var premier_coup := -1.0
	var pire := INF          # la plus petite distance vue entre deux corps, une fois la porte atteinte
	while t < 40.0 and (premier_coup < 0.0 or t < premier_coup + 8.0):
		if int(t * 4.0) % 4 == 0:
			srv.noise(_me().global_position, 30.0)
		await _wait(0.25)
		t += 0.25
		if premier_coup < 0.0 and float(srv.doors[id_porte]["hp"]) < 100000.0:
			premier_coup = t
		if premier_coup >= 0.0 and t > premier_coup + 3.0:
			pire = minf(pire, _au_plus_pres(foule))
	_check("ils arrivent a la porte et cognent (%.0f s)" % premier_coup, premier_coup >= 0.0)
	var devant := 0
	var dehors := 0
	var plus_loin := 0.0
	for m: Dictionary in foule:
		var d := Vector2((m["pos"] as Vector3).x - porte.x, (m["pos"] as Vector3).z - porte.z).length()
		devant += 1 if d < 3.2 else 0
		plus_loin = maxf(plus_loin, d)
		dehors += 1 if not Layout.inside(home, m["pos"], 0.1) else 0
	_check("la porte tient, tous sont restes dehors (%d sur 8)" % dehors, dehors == 8 and Net.doors[id_porte]["open"] == false)
	_check("ils s'entassent devant elle (%d a moins de trois metres, le dernier a %.1f m)" % [devant, plus_loin], devant >= 6 and plus_loin < 6.0)
	_check("serres, pas confondus (au plus pres pendant cinq secondes : %.2f m)" % pire, pire > 0.3 and pire < 1.5)
	var cogneurs := {}
	for e: Array in _actor_events:
		if e[1] == "attaque":
			cogneurs[e[0]] = true
	var presses := 0
	for m: Dictionary in foule:
		var n: Node = Net.world.actor_node(int(m["id"]))
		if n != null:
			presses = maxi(presses, n._pressing())
	_check("ils sont plusieurs a cogner (%d), et a peser ensemble (%d)" % [cogneurs.size(), presses], cogneurs.size() >= 2 and presses >= 3)
	_check("la porte encaisse", float(srv.doors[id_porte]["hp"]) < 100000.0 - 60.0)
	for m: Dictionary in foule:
		pop.actors.erase(int(m["id"]))
	await _wait(0.5)

	# 3. Soixante-dix corps dans la rue : le coût, avec et sans la règle. D'abord en marche
	# serrée vers un bruit lointain (les deux cas marchent autant), puis entassés sur un bruit.
	_goto(Vector3(-62.0, 0.2, 0.0))
	await _wait(0.3)
	var centre := Vector3(-22.0, 0.0, 0.0)
	var masse := []
	for i in 70:
		var m := _mort_simple(centre + Vector3(-3.0 + float(i % 10) * 0.6, 0.0, -2.0 + float(i / 10) * 0.6), 100.0)
		m["vue"] = 0.0
		masse.append(m)
	await _wait(1.5)
	_check("soixante-dix morts ont pris corps (%d)" % Net.world.actor_nodes("zombie").size(), Net.world.actor_nodes("zombie").size() == 70)
	var couts := {}
	for avec: bool in [false, true]:
		Actor.separe = avec
		var loin_de_tout: Vector3 = centre + Vector3(-38.0 if avec else 38.0, 0.0, 0.0)
		srv.noise(loin_de_tout, 80.0)
		await _wait(1.5)
		srv.noise(loin_de_tout, 80.0)
		couts[avec] = await _cout_physique(4.0)
		var en_marche := 0
		for m: Dictionary in masse:
			en_marche += 1 if m["mode"] == "chase" else 0
		_check("%s la regle, ils marchent tous vers le bruit (%d sur 70)" % ["avec" if avec else "sans", en_marche], en_marche >= 60)
		if avec:
			var serres := _au_plus_pres(masse)
			_check("soixante-dix en marche serree : aucun dans un autre (au plus pres : %.2f m)" % serres, serres > 0.3)
	Actor.separe = true
	print("TEST cout de la physique, 70 corps en marche : %.2f ms par image avec la regle, %.2f ms sans" % [couts[true], couts[false]])
	_check("en marche, la regle ne degrade pas : %.2f ms par image avec, %.2f ms sans" % [couts[true], couts[false]], float(couts[true]) < float(couts[false]) * 1.5 + 1.5)
	# Entassés sur un bruit : ils arrivent, se serrent autour, et ceux de derrière s'en tiennent là.
	var tas_ici := _centre_de(masse)
	for m: Dictionary in masse:
		var n: Node = Net.world.actor_node(int(m["id"]))
		if n != null:
			n._memory = 0.0    # les grands bruits d'avant les tiendraient en éveil une demi-minute
	srv.noise(tas_ici, 16.0)
	await _wait(10.0)
	var cout_tas := await _cout_physique(3.0)
	var serres_tas := _au_plus_pres(masse)
	var encore := 0
	for m: Dictionary in masse:
		encore += 1 if m["mode"] in ["chase", "attack"] else 0
	print("TEST cout de la physique, 70 corps entasses sur un bruit : %.2f ms par image" % cout_tas)
	_check("entasses sur un bruit : aucun dans un autre (au plus pres : %.2f m)" % serres_tas, serres_tas > 0.3)
	_check("ceux de derriere ne poussent pas sans fin : %d sur 70 marchent encore au bout de dix secondes" % encore, encore < 35)
	# Le temps absolu dépend de la machine (et de sa charge) : on le rapporte, on ne le juge pas.
	for m: Dictionary in masse:
		pop.actors.erase(int(m["id"]))
	await _wait(0.3)


# --- Les mains, les barricades, le chemin des morts ---

## Vrai si le chemin (parti de "depart") passe à moins de "rayon" mètres de "point".
func _passe_pres(depart: Vector3, chemin: PackedVector3Array, point: Vector3, rayon: float) -> bool:
	var a := depart
	for b: Vector3 in chemin:
		var n := maxi(1, int(a.distance_to(b) / 0.2))
		for k in n + 1:
			var q := a.lerp(b, float(k) / float(n))
			if Vector2(q.x - point.x, q.z - point.z).length() < rayon:
				return true
		a = b
	return false


func _longueur(depart: Vector3, chemin: PackedVector3Array) -> float:
	var total := 0.0
	var a := depart
	for b: Vector3 in chemin:
		total += Vector2(b.x - a.x, b.z - a.z).length()
		a = b
	return total


## Passe cet objet dans la main droite, ou le range dans une poche. Renvoie vrai si c'est fait.
func _prendre_en_main(type: String) -> bool:
	if _item(type).is_empty():
		return false
	Net.request_move(int(_item(type)["uid"]), "main", 0, 0, false)
	await _wait(0.3)
	return _slot(type) == "main"


func _ranger(type: String) -> bool:
	var it := _item(type)
	var place := Grid.find_spot(Net.inventory, type)
	if it.is_empty() or place.is_empty():
		return false
	Net.request_move(int(it["uid"]), "poche", int(place["x"]), int(place["y"]), bool(place["rot"]), int(place["dans"]), int(place["poche"]))
	await _wait(0.3)
	return _slot(type) == "poche"


func _etat_barricade(quoi: String, id: int) -> Dictionary:
	return Net.doors[id] if quoi == "porte" else Windows.state(Net.windows, id)


## Frappe du marteau (qu'on tient) jusqu'à ce que la planche posée soit clouée. Renvoie le
## nombre de coups donnés, ou -1 si elle ne l'est toujours pas.
func _clouer(quoi: String, id: int, max_coups := 12) -> int:
	var avant := int(_etat_barricade(quoi, id)["planches"])
	var clous := Items.quantity("clous", _item("clous")["etat"]) if not _item("clous").is_empty() else 0
	for coup in max_coups:
		Net.request("nail", [quoi, id])
		await _wait(Windows.nail_delay(1.6) + 0.15)
		if int(_etat_barricade(quoi, id)["planches"]) > avant:
			var reste := Items.quantity("clous", _item("clous")["etat"]) if not _item("clous").is_empty() else 0
			return clous - reste
	return -1


## Barricade comme le fait un joueur : la planche qu'il tient posée contre, puis le marteau
## sorti de la poche, les clous, et le marteau rangé. Renvoie le nombre de clous passés, ou -1.
func _barricader(quoi: String, id: int) -> int:
	Net.request("board", [quoi, id])
	await _wait(0.4)
	if not await _prendre_en_main("marteau"):
		return -1
	var clous := await _clouer(quoi, id)
	await _ranger("marteau")
	return clous


## Arrache les clous (outil en main) jusqu'à ce qu'une planche vienne. Renvoie les secondes
## que ça a pris, ou -1.
func _arracher(quoi: String, id: int, max_secondes := 12.0) -> float:
	var avant := int(_etat_barricade(quoi, id)["planches"])
	var t0 := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < max_secondes:
		Net.request("unboard", [quoi, id])
		await _wait(0.2)
		if int(_etat_barricade(quoi, id)["planches"]) < avant:
			return float(Time.get_ticks_msec() - t0) / 1000.0
	return -1.0


func _planches_la() -> int:
	var n := _count("planche")
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "planche" and (Net.world_items[id]["pos"] as Vector3).distance_to(_me().global_position) < 4.0:
			n += 1
	return n


func _slot(type: String) -> String:
	return str(_item(type).get("slot", ""))


func _mains() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	var home := Layout.building(Layout.PLAYER_HOME)
	server._give(pdata, "sac_ecole", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.3)
	_check("le sac est sur le dos", _slot("sac_ecole") == "porte" and Net.players[moi]["vu"]["sac"] == "sac_ecole")

	# Une batte dans la main gauche frappe comme dans la droite.
	_check("batte ramassee, en main droite", await _take("batte") and _slot("batte") == "main")
	Net.request_move(int(_item("batte")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	_check("passee dans la main gauche", _slot("batte") == "main2")
	_check("l'hote sait qu'on frappe avec", Net.players[moi]["weapon"] == "batte" and Net.players[moi]["vu"]["main2"] == "batte" and Net.players[moi]["vu"]["main"] == "")
	var dehors := Layout.doorstep(home, 5.0)
	_goto(dehors)
	await _wait(0.3)
	var usure := str(_item("batte")["etat"])
	var z := _mort_simple(dehors + Vector3(4.0, 0.0, 0.0), 70.0)
	await _wait(0.5)
	var coups := await _frapper(int(z["id"]), 1.7, 30.0)
	_check("le mort tombe sous la batte tenue a gauche (%d coups)" % coups, coups > 0 and coups <= 4)
	server._send_status(moi)
	await _wait(0.3)
	_check("et c'est la batte qui s'use", str(_item("batte")["etat"]) != usure)

	# Échanger : une touche, ou glisser une main sur l'autre.
	Net.request("swap_hands")
	await _wait(0.4)
	_check("touche d'echange : la batte revient a droite", _slot("batte") == "main" and Net.players[moi]["vu"]["main"] == "batte")
	server._give(pdata, "lampe", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.3)
	Net.request_move(int(_item("lampe")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	_check("lampe dans la main gauche", _slot("lampe") == "main2")
	Net.request("light", [true])
	await _wait(0.4)
	_check("allumee de la main gauche, elle eclaire", server.light_on(moi) and Net.players[moi]["vu"]["lampe"] == true)
	Net.request_move(int(_item("batte")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	_check("glisser la batte sur la main gauche : les mains echangent", _slot("batte") == "main2" and _slot("lampe") == "main")
	_check("la lampe eclaire toujours, et l'on frappe toujours de la batte", server.light_on(moi) and Net.players[moi]["weapon"] == "batte")
	Net.request("light", [false])

	# Ce qui demande les deux mains.
	_goto(Layout.standing_spot(home, 0))
	await _wait(0.3)
	server._give(pdata, "planche", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.3)
	_check("mains prises : la planche reste par terre", _item("planche").is_empty() and _find("planche") >= 0)
	Net.request_pickup(_find("planche"))
	await _wait(0.4)
	_check("on ne la ramasse pas d'une main", _item("planche").is_empty() and _noticed("Plus de place"))
	Net.request_drop(int(_item("batte")["uid"]))
	await _wait(0.3)
	var poche := Grid.find_spot(Net.inventory, "lampe")
	_check("la lampe a une place dans le sac", not poche.is_empty())
	if not poche.is_empty():
		Net.request_move(int(_item("lampe")["uid"]), "poche", int(poche["x"]), int(poche["y"]), bool(poche["rot"]), int(poche["dans"]), int(poche["poche"]))
	await _wait(0.4)
	Net.request_pickup(_find("planche"))
	await _wait(0.4)
	_check("mains vides : la planche se prend", _slot("planche") == "main")
	Net.request_move(int(_item("lampe")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	_check("rien d'autre en main avec une planche", _slot("lampe") == "poche" and _noticed("deux mains"))
	_notices.clear()
	var avant := _attaques
	Net.request_attack()
	await _wait(0.4)
	_check("on ne frappe pas les bras charges", _noticed("Tes deux mains sont prises") and _attaques == avant)

	# Barricader avec ses deux mains : la planche se pose contre ce qu'on vise, puis se cloue
	# marteau en main. D'abord la fenêtre, puis la porte.
	server._give(pdata, "marteau", {}, moi)
	server._give(pdata, "clous", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.3)
	_check("marteau et clous dans les poches", _slot("marteau") == "poche" and _slot("clous") == "poche")
	server.set_door(Layout.PLAYER_HOME, false)
	var porte := Vector3.ZERO
	for d: Dictionary in Layout.doors():
		if int(d["id"]) == Layout.PLAYER_HOME:
			porte = d["pos"]
	var w := {}
	for f: Dictionary in Windows.of_building(Layout.PLAYER_HOME):
		if w.is_empty() or (f["pos"] as Vector3).distance_to(porte) < (w["pos"] as Vector3).distance_to(porte):
			w = f
	var idw := int(w["id"])
	var entre := (porte + (w["pos"] as Vector3)) / 2.0
	var ici := Vector3(entre.x, 0.2, entre.z - float(home["dir"]) * 1.1)
	_goto(ici)
	await _wait(0.3)
	var dp := Vector2(ici.x - porte.x, ici.z - porte.z).length()
	var dw := Vector2(ici.x - (w["pos"] as Vector3).x, ici.z - (w["pos"] as Vector3).z).length()
	_check("une porte fermee et une fenetre a portee de main (%.1f m et %.1f m)" % [dp, dw], dp < server.USE_RANGE - 0.1 and dw < server.USE_RANGE - 0.1)
	# La planche en main, le marteau n'y tient pas : c'est pour ça qu'elle se pose d'abord.
	Net.request_move(int(_item("marteau")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	_check("planche en main : le marteau reste en poche", _slot("marteau") == "poche" and _slot("planche") == "main")
	_notices.clear()
	Net.request("nail", ["fenetre", idw])
	await _wait(0.3)
	_check("rien de pose : le marteau n'a rien a clouer", int(_fen_etat(w)["planches"]) == 0 and Windows.leaning(_fen_etat(w)) == 0)
	await _aim((w["pos"] as Vector3) + Vector3(0, 1.5, 0))
	await _wait(0.3)
	var vise: Dictionary = _me()._looked()
	_check("on vise la fenetre", vise.get("kind", "") == "window" and int(vise.get("id", -1)) == idw)
	_check("l'ecran propose de poser la planche", (Net.world.hud._prompt.text as String).contains("Poser la planche"))
	_me()._interact(vise, true)    # la touche F, comme un joueur
	await _wait(0.5)
	_check("F : la planche est posee contre la fenetre, pas clouee", Windows.leaning(_fen_etat(w)) == 1 and int(_fen_etat(w)["planches"]) == 0 and int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 0)
	_check("elle a quitte les mains, qui sont libres", _item("planche").is_empty() and Grid.free_hand(Net.inventory) != "")
	_check("posee, elle ne bouche rien", not Windows.blocks_sight(_fen_etat(w)))
	_check("l'ecran dit qu'elle reste a clouer", (Net.world.hud._prompt.text as String).contains("posée contre") and (Net.world.hud._prompt.text as String).contains("Reprendre"))
	# Sans marteau en main, F la reprend ; on la repose.
	_me()._interact(vise, true)
	await _wait(0.5)
	_check("sans marteau en main, F reprend la planche", Windows.leaning(_fen_etat(w)) == 0 and _slot("planche") == "main")
	_me()._interact(vise, true)
	await _wait(0.5)
	_check("reposee", Windows.leaning(_fen_etat(w)) == 1 and _item("planche").is_empty())
	# Marteau en poche : rien. Marteau en main : un clou par coup, l'hôte donne la cadence.
	_notices.clear()
	Net.request("nail", ["fenetre", idw])
	await _wait(0.4)
	_check("marteau en poche : l'hote le refuse", int(_fen_etat(w).get("clous", 0)) == 0 and _noticed("marteau en main"))
	_check("marteau pris en main", await _prendre_en_main("marteau"))
	_check("l'ecran propose de clouer", (Net.world.hud._prompt.text as String).contains("Clouer"))
	var clous_avant := Items.quantity("clous", _item("clous")["etat"])
	var menuiserie := float(pdata["savoir"]["xp"]["menuiserie"])
	await _wait(Windows.nail_delay(1.6) + 0.2)
	_events.clear()
	_me()._interact(vise, true)
	Net.request("nail", ["fenetre", idw])    # deux demandes coup sur coup : l'hôte n'en compte qu'une
	await _wait(0.3)
	var passes := clous_avant - Items.quantity("clous", _item("clous")["etat"])
	_check("un coup de marteau, un clou, pas deux (cadence de l'hote)", passes == 1)
	_check("le coup s'entend", _events.has("clou"))
	var debut := Time.get_ticks_msec()
	var clous_mis := await _clouer("fenetre", idw)
	var duree := float(Time.get_ticks_msec() - debut) / 1000.0
	_check("la planche est clouee (%d clous de plus, %.1f s)" % [clous_mis, duree], clous_mis >= 0 and int(_fen_etat(w)["planches"]) == 1 and Windows.leaning(_fen_etat(w)) == 0 and _noticed("La planche tient"))
	_check("trois clous au moins y sont passes, a la cadence du marteau", passes + clous_mis >= Windows.CLOUS_PAR_PLANCHE and duree >= Windows.nail_delay(0.5))
	_check("clouer apprend la menuiserie", float(pdata["savoir"]["xp"]["menuiserie"]) > menuiserie)
	_check("la porte n'a rien recu", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 0 and Windows.leaning(Net.doors[Layout.PLAYER_HOME]) == 0)
	# La porte : une planche posée tombe si on ouvre ; fermée, elle se cloue.
	await _ranger("marteau")
	server._give(pdata, "planche", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.3)
	await _aim(porte + Vector3(0, 1.2, 0))
	await _wait(0.3)
	vise = _me()._looked()
	_check("on vise la porte", vise.get("kind", "") == "door" and int(vise.get("id", -1)) == Layout.PLAYER_HOME)
	_me()._interact(vise, true)
	await _wait(0.5)
	_check("tourne vers la porte : c'est contre elle que la planche est posee", Windows.leaning(Net.doors[Layout.PLAYER_HOME]) == 1 and Windows.leaning(_fen_etat(w)) == 0 and int(_fen_etat(w)["planches"]) == 1)
	_check("la planche est partie des mains", _item("planche").is_empty())
	_check("une planche seulement posee ne compte pas pour clouee", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 0)
	var au_sol := _planches_la()
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.5)
	_check("on ouvre : la porte s'ouvre et la planche tombe par terre", Net.doors[Layout.PLAYER_HOME]["open"] == true and Windows.leaning(Net.doors[Layout.PLAYER_HOME]) == 0 and _find("planche") >= 0 and _planches_la() == au_sol + 1)
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.5)
	Net.request_pickup(_find("planche"))
	await _wait(0.4)
	_check("planche reprise a deux mains", _slot("planche") == "main")
	_check("la porte reçoit sa planche, clouee marteau en main", await _barricader("porte", Layout.PLAYER_HOME) >= Windows.CLOUS_PAR_PLANCHE and int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 1 and int(_fen_etat(w)["planches"]) == 1)
	_notices.clear()
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.4)
	_check("clouee, la porte ne s'ouvre plus", Net.doors[Layout.PLAYER_HOME]["open"] == false and _noticed("barricadée"))

	# Déclouer : il faut l'outil en main, les clous viennent un à un, et ça prend du temps.
	var marteau := int(_item("marteau")["uid"])
	_notices.clear()
	Net.request("unboard", ["porte", Layout.PLAYER_HOME])
	await _wait(0.4)
	_check("marteau en poche : les clous ne viennent pas", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 1 and int(Net.doors[Layout.PLAYER_HOME].get("arrache", 0)) == 0 and _noticed("Sans marteau en main"))
	Net.request_drop(marteau)
	await _wait(0.4)
	Net.request("unboard", ["porte", Layout.PLAYER_HOME])
	await _wait(0.4)
	_check("sans marteau du tout, non plus", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 1 and int(Net.doors[Layout.PLAYER_HOME].get("arrache", 0)) == 0)
	Net.request_pickup(_find("marteau"))
	await _wait(0.4)
	_check("marteau repris, en main", not _item("marteau").is_empty() and await _prendre_en_main("marteau"))
	_check("l'ecran propose d'arracher les clous", (Net.world.hud._prompt.text as String).contains("Arracher"))
	var planches := _planches_la()
	var hp_porte := float(Net.doors[Layout.PLAYER_HOME]["hp"])
	await _wait(Windows.pry_delay("marteau", 1.6))
	_events.clear()
	Net.request("unboard", ["porte", Layout.PLAYER_HOME])
	Net.request("unboard", ["porte", Layout.PLAYER_HOME])
	await _wait(0.3)
	_check("un clou arrache, pas deux : la planche tient encore", int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 1 and int(Net.doors[Layout.PLAYER_HOME].get("arrache", 0)) == 1 and _events.has("arrache"))
	var secondes := await _arracher("porte", Layout.PLAYER_HOME)
	_check("la planche de la porte vient, clou apres clou (%.1f s), sans cogner dessus" % secondes, secondes >= Windows.pry_delay("marteau", 0.5) and int(Net.doors[Layout.PLAYER_HOME]["planches"]) == 0 and float(Net.doors[Layout.PLAYER_HOME]["hp"]) == hp_porte)
	_check("on recupere la planche", _planches_la() == planches + 1 and _noticed("La planche vient."))
	_pres(w, 1.0)
	await _wait(0.5)
	_notices.clear()
	Net.request("unboard", ["fenetre", idw])
	await _wait(0.4)
	_check("du dehors, on ne decloue pas une fenetre", int(_fen_etat(w)["planches"]) == 1 and int(_fen_etat(w).get("arrache", 0)) == 0 and _noticed("de l'intérieur"))
	_pres(w, -1.0)
	await _wait(0.5)
	if not _item("planche").is_empty():
		Net.request_drop(int(_item("planche")["uid"]))    # les mains libres pour la suivante
		await _wait(0.3)
	if _slot("marteau") != "main":
		await _prendre_en_main("marteau")
	planches = _planches_la()
	secondes = await _arracher("fenetre", idw)
	_check("de l'interieur, oui : la fenetre est degagee (%.1f s)" % secondes, secondes > 0.0 and int(_fen_etat(w)["planches"]) == 0 and _planches_la() == planches + 1)
	await _wait(Windows.pry_delay("marteau", 1.6))
	Net.request("unboard", ["fenetre", idw])
	await _wait(0.3)
	_check("plus rien a declouer : rien ne se passe", int(_fen_etat(w)["planches"]) == 0 and _planches_la() == planches + 1)

	# Le pied-de-biche : une arme, et l'outil fait pour les clous. Même planche, bien plus vite.
	var au_marteau := secondes
	_donner("pied_de_biche")
	await _wait(0.3)
	Net.request_drop(int(_item("marteau")["uid"]))
	await _wait(0.4)
	_check("pied-de-biche en main : c'est avec lui qu'on frappe", await _prendre_en_main("pied_de_biche") and Net.players[Net.my_id()]["weapon"] == "pied_de_biche")
	server._window_state(idw)["planches"] = 1
	server._window_changed(idw)
	await _aim((w["pos"] as Vector3) + Vector3(0, 1.5, 0))
	await _wait(0.3)
	_check("devant la planche clouee, l'ecran propose d'arracher", (Net.world.hud._prompt.text as String).contains("Arracher"))
	await _wait(Windows.pry_delay("marteau", 1.6))
	planches = _planches_la()
	secondes = await _arracher("fenetre", idw)
	_check("au pied-de-biche la planche vient bien plus vite (%.1f s contre %.1f)" % [secondes, au_marteau], secondes > 0.0 and secondes < au_marteau * 0.75 and int(_fen_etat(w)["planches"]) == 0 and _planches_la() == planches + 1)
	# Lâché puis repris pendant qu'il glisse encore à sa place : l'habillage de la chute s'arrête net.
	var levier := int(_item("pied_de_biche")["uid"])
	Net.request_drop(levier)
	var glisse := await _jusqua(func() -> bool: return Net.world.is_falling(levier) and Net.world._tombes[levier].has("fin"), 4.0)
	Net.request_pickup(levier)
	await _wait(0.5)
	_check("repris en pleine glissade : il est dans les mains, plus rien ne tombe", glisse and not _item("pied_de_biche").is_empty() and not Net.world.is_falling(levier))
	Net.request_drop(levier)
	await _wait(0.1)
	Net.request_pickup(levier)
	await _wait(0.5)
	_check("repris en pleine chute, aussi", not _item("pied_de_biche").is_empty() and not Net.world.is_falling(levier))
	# Lâché face à une fenêtre intacte : il ne traverse pas la vitre pour tomber de l'autre côté.
	Net.request_drop(levier)
	await _wait(0.4)
	_check("lache devant une vitre entiere, il tombe du cote ou l'on est", _fen_etat(w)["etat"] == "intacte" and server.items.has(levier)
		and Windows.side(w, server.items[levier]["pos"]) == Windows.side(w, _me().global_position))
	Net.request_pickup(levier)
	await _wait(0.4)
	_check("et se reprend", not _item("pied_de_biche").is_empty())

	# Le chemin des morts : porte fermée, fenêtre du pignon brisée de l'autre côté.
	var a := _fen("ouest")
	var ida := int(a["id"])
	var grille := _grille_de(home)
	var rue := Layout.doorstep(home, 2.5)
	var dedans := Layout.standing_spot(home, 0)
	var direct: float = _longueur(rue, grille.path(rue, dedans))
	_check("porte fermee, fenetres intactes : le mort vise la porte", not _passe_pres(rue, grille.path(rue, dedans, true), a["pos"], 0.9))
	server._window_state(ida)["etat"] = "brisee"
	server._window_changed(ida)
	await _wait(0.3)
	var par_fenetre: PackedVector3Array = grille.path(rue, dedans, true)
	_check("fenetre brisee sur le cote : il fait le tour par la fenetre (%.0f m au lieu de %.0f)" % [_longueur(rue, par_fenetre), direct], _passe_pres(rue, par_fenetre, a["pos"], 0.9) and _longueur(rue, par_fenetre) > direct + 2.0)
	_check("un vivant, lui, prend toujours la porte", not _passe_pres(rue, grille.path(rue, dedans), a["pos"], 0.9))
	server.set_door(Layout.PLAYER_HOME, true)
	await _wait(0.3)
	_check("porte ouverte : le mort entre par la porte", not _passe_pres(rue, grille.path(rue, dedans, true), a["pos"], 0.9))
	server.set_door(Layout.PLAYER_HOME, false)
	await _wait(0.3)
	_check("refermee : de nouveau la fenetre", _passe_pres(rue, grille.path(rue, dedans, true), a["pos"], 0.9))
	# En vrai : un mort devant la porte, le joueur à l'intérieur.
	_goto(dedans)
	await _wait(0.3)
	hp_porte = float(Net.doors[Layout.PLAYER_HOME]["hp"])
	var z2 := _mort_simple(rue, 100.0)
	z2["rapide"] = 1.6
	await _wait(0.6)
	var t := 0.0
	while t < 45.0 and not Layout.inside(home, z2["pos"], 0.3):
		if int(t * 5.0) % 10 == 0:
			server.noise(_me().global_position, 30.0)
		await _wait(0.2)
		t += 0.2
	_check("le mort entre dans la maison (%.0f s)" % t, Layout.inside(home, z2["pos"], 0.3))
	_check("... sans avoir touche a la porte", float(Net.doors[Layout.PLAYER_HOME]["hp"]) == hp_porte and Net.doors[Layout.PLAYER_HOME]["open"] == false)
	var nz: Node = Net.world.actor_node(int(z2["id"]))
	if nz != null:
		nz.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	await _wait(0.3)


# --- Éviers, lits, voitures, corps ; lampadaires et fenêtres éclairées ---

## Ouvre ce qui n'est pas un meuble de bâtiment (voiture, corps) en se tenant à "ou".
func _ouvrir_la(key: int, ou: Vector3, tout := true) -> Array:
	_goto(ou)
	await _wait(0.3)
	Net.request("open_store", [key])
	var t := 0.0
	while t < 12.0 and (int(Net.store.get("key", -1)) != key or (tout and Net.store.get("reste", true))):
		await _wait(0.1)
		t += 0.1
	if int(Net.store.get("key", -1)) != key:
		return []
	return Net.store.get("items", [])


## Où se tenir devant un meuble collé au mur ou pris entre d'autres (un évier dans sa rangée) :
## la première place libre de la grille des chemins, contre l'une de ses faces.
func _face_a(key: int) -> Vector3:
	var m := Layout.store_at(key)
	var b: Dictionary = m["b"]
	var size: Vector3 = m["f"]["size"]
	var p: Vector3 = m["f"]["pos"]
	var grille := _grille_de(b)
	for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		for recul: float in [0.6, 0.9, 1.2]:
			var c := p + d * ((size.x if d.x != 0.0 else size.z) / 2.0 + recul)
			if Layout.inside(b, c, -0.3) and grille != null and grille.is_free(c):
				return Vector3(c.x, 0.2, c.z)
	# Une table devant l'évier : on se glisse entre les deux, comme le ferait un joueur.
	var c0: Vector3 = b["c"]
	return Vector3(p.x + 0.3 * signf(c0.x - p.x), 0.2, p.z + signf(c0.z - p.z) * (size.z / 2.0 + 0.7))


func _fermer() -> void:
	Net.world.hud.inventory.close()
	Net.request("close_store")
	await _wait(0.4)


## Où se tenir contre un véhicule : sur son flanc, du côté de la chaussée.
func _contre(f: Dictionary) -> Vector3:
	var p: Vector3 = f["pos"]
	var size: Vector3 = f["size"]
	if size.x >= size.z:
		return Vector3(p.x, 0.2, p.z + (-1.0 if p.z > 0.0 else 1.0) * (size.z / 2.0 + 0.7))
	return Vector3(p.x + size.x / 2.0 + 0.7, 0.2, p.z)


func _table_de(quoi: String) -> Array:
	var out := []
	for e: Array in Containers.CORPS[quoi][1]:
		out.append(e[0])
	return out


func _finitions() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var Lights: GDScript = load("res://scripts/sim/lights.gd")

	# Sous l'évier et sous le lit d'un voisin : cela se fouille, et il y a parfois quelque chose.
	var evier := -1
	var lit := -1
	var garnis := 0
	for key: int in server.stores:
		if key >= Layout.VEHICULES or (server.stores[key] as Array).is_empty():
			continue
		var m := Layout.store_at(key)
		if m.is_empty() or absf((m["f"]["pos"] as Vector3).x) > 90.0:
			continue
		if m["genre"] == "evier":
			garnis += 1
			if evier < 0 and Containers.distance(m["f"], _face_a(key)) < Containers.PORTEE - 0.3:
				evier = key
		elif m["genre"] == "lit":
			garnis += 1
			if lit < 0:
				lit = key
	_check("au lotissement, des dessous d'evier ou de lit ne sont pas vides (%d)" % garnis, garnis >= 1)
	var evier_garni := evier >= 0
	var lit_garni := lit >= 0
	# Le butin change d'une partie à l'autre : à défaut, on ouvre ceux d'un voisin, même vides.
	for b: Dictionary in Layout.buildings():
		if int(b["id"]) == Layout.PLAYER_HOME or absf((b["c"] as Vector3).x) > 90.0:
			continue
		if evier < 0 and _meuble(b, "evier") >= 0 and Containers.distance(Layout.store_at(_meuble(b, "evier"))["f"], _face_a(_meuble(b, "evier"))) < Containers.PORTEE - 0.3:
			evier = _meuble(b, "evier")
		if lit < 0 and _meuble(b, "lit") >= 0:
			lit = _meuble(b, "lit")
	_check("un evier et un lit chez un voisin", evier >= 0 and lit >= 0)
	var chez_soi := Layout.building(Layout.PLAYER_HOME)
	_check("chez soi, rien de cache sous l'evier", not server.stores.has(_meuble(chez_soi, "evier")) or (server.stores[_meuble(chez_soi, "evier")] as Array).is_empty())
	if evier >= 0:
		server.set_door(int(Layout.store_at(evier)["b"]["id"]), true)
		var vus := await _ouvrir_la(evier, _face_a(evier))
		_check("sous l'evier : ouvert%s" % (", on y trouve quelque chose" if evier_garni else ""), Net.store.get("genre", "") == "evier" and (vus.size() >= 1 or not evier_garni))
		_check("les portes sous l'evier se voient ouvertes", Net.world.is_shown_open(evier) and Net.players[moi]["vu"]["fouille"] == evier)
		var f: Dictionary = Layout.store_at(evier)["f"]
		await _aim(f["pos"])
		_me()._crouch = true
		var vise: Dictionary = _me()._looked()
		_check("accroupi devant l'evier, c'est son dessous qu'on vise", vise.get("kind", "") == "furniture" and vise.get("accroupi", false) == true and int(vise.get("cle", -1)) == evier)
		_me()._crouch = false
		if vus.size() >= 1:
			var type: String = vus[0]["type"]
			var n := _count(type)
			Net.request("store_take", [int(vus[0]["uid"]), "auto", 0, 0, false, Grid.PANTALON, 0])
			await _wait(0.5)
			_check("on prend ce qu'il y a (%s)" % type, _count(type) == n + 1)
		await _fermer()
		_check("referme : les portes ne sont plus montrees ouvertes", not Net.world.is_shown_open(evier) and Net.players[moi]["vu"]["fouille"] == -1)
	if lit >= 0:
		server.set_door(int(Layout.store_at(lit)["b"]["id"]), true)
		var sous := await _open(lit)
		_check("sous le lit : ouvert", Net.store.get("genre", "") == "lit" and (sous.size() >= 1 or not lit_garni))
		await _fermer()

	# L'épave du lotissement : elle n'est pas fermée.
	var epave: Dictionary = Layout.vehicles()[Layout.VEHICULES]
	await _ouvrir_la(Layout.VEHICULES, _contre(epave))
	_check("l'epave se fouille telle quelle", int(Net.store.get("key", -1)) == Layout.VEHICULES and Net.store.get("genre", "") == "epave")
	_check("son coffre se voit ouvert", Net.world.is_shown_open(Layout.VEHICULES))
	var vise_epave := await _aim(epave["pos"])
	_check("on la vise comme un meuble", vise_epave.get("kind", "") == "furniture" and int(vise_epave.get("cle", -1)) == Layout.VEHICULES)
	await _fermer()

	# En ville : une voiture fermée à clé, une autre non.
	var fermee := -1
	var libre := -1
	for key: int in Layout.vehicles():
		var v: Dictionary = Layout.vehicles()[key]
		if v["type"] != "voiture":
			continue
		if Containers.car_locked("voiture", key, server.graine):
			if fermee < 0:
				fermee = key
		elif libre < 0:
			libre = key
	_check("il y a des voitures fermees et d'autres non", fermee >= 0 and libre >= 0)
	if fermee >= 0:
		var auto: Dictionary = Layout.vehicles()[fermee]
		_notices.clear()
		await _ouvrir_la(fermee, _contre(auto), false)
		_check("fermee a cle : elle ne s'ouvre pas", int(Net.store.get("key", -1)) != fermee and _noticed("fermée à clé"))
		# Une autre, fermée aussi, forcée au pied-de-biche : plus long, bien moins bruyant.
		var autre := -1
		for key: int in Layout.vehicles():
			if key != fermee and Layout.vehicles()[key]["type"] == "voiture" and Containers.car_locked("voiture", key, server.graine):
				autre = key
				# Sans alarme, pour juger le bruit du levier seul (une voiture sur quelques-unes en a
				# une, selon la partie : elle hurlerait au moment où la serrure cède).
				if not Vehicles.has_alarm(key, server.graine):
					break
		_check("une seconde voiture fermee", autre >= 0)
		if autre >= 0:
			var auto2: Dictionary = Layout.vehicles()[autre]
			_goto(_contre(auto2))
			await _wait(0.3)
			Net.request("force_car", [autre])
			await _wait(0.3)
			_check("sans levier en main, on ne force rien", not server.cars.has(autre) and int(server._forces.get(autre, 0)) == 0)
			_donner("pied_de_biche")
			await _wait(0.3)
			await _prendre_en_main("pied_de_biche")
			await _aim((auto2["pos"] as Vector3) + Vector3(0, 0.3, 0))
			await _wait(0.2)
			_check("l'ecran propose de forcer la portiere", (Net.world.hud._prompt.text as String).contains("Forcer la portière"))
			var temoin := _mort_simple((auto2["pos"] as Vector3) + Vector3(18.0, 0.0, 0.0), 100.0)
			await _wait(0.8)
			var n_temoin: Node = Net.world.actor_node(int(temoin["id"]))
			_events.clear()
			await _wait(Containers.lever_delay("pied_de_biche", 1.6))
			Net.request("force_car", [autre])
			Net.request("force_car", [autre])
			await _wait(0.3)
			_check("un effort a la fois : elle resiste encore", int(server._forces.get(autre, 0)) == 1 and not server.cars.has(autre) and _events.has("force"))
			var t0 := Time.get_ticks_msec()
			while not server.cars.has(autre) and Time.get_ticks_msec() - t0 < 14000:
				_me()._lever_work(autre)    # la touche tenue : l'hôte donne la cadence
				await _wait(0.2)
			var duree := float(Time.get_ticks_msec() - t0) / 1000.0
			_check("la serrure cede au bout de quelques efforts (%.1f s)" % duree, server.cars.has(autre) and duree >= Containers.lever_delay("pied_de_biche", 0.5) * 2.0 and _noticed("La serrure cède"))
			_check("personne n'a entendu a dix-huit metres", n_temoin != null and n_temoin._alert < 1.0 and not _events.has("vitre"))
			if n_temoin != null:
				n_temoin.hurt(999.0, _me().global_position, 0.0, moi, "tete")
			await _ouvrir_la(autre, _contre(auto2))
			_check("portiere forcee : on fouille la voiture", int(Net.store.get("key", -1)) == autre and Net.store.get("genre", "") == "voiture")
			await _fermer()
			_notices.clear()
			await _wait(Containers.lever_delay("pied_de_biche", 1.6))
			Net.request("force_car", [autre])
			await _wait(0.3)
			_check("deja ouverte : il n'y a plus rien a forcer", _noticed("Elle n'est pas fermée."))
			Net.request_drop(int(_item("pied_de_biche")["uid"]))
			await _wait(0.4)
			_goto(_contre(auto))
			await _wait(0.3)
		var loin := _mort_simple((auto["pos"] as Vector3) + Vector3(18.0, 0.0, 0.0), 100.0)
		await _wait(0.8)
		var n_loin: Node = Net.world.actor_node(int(loin["id"]))
		var calme: bool = n_loin != null and n_loin._alert < 1.0
		await _aim((auto["pos"] as Vector3) + Vector3(0, 0.3, 0))
		_events.clear()
		_me()._try_attack()
		await _wait(0.7)
		_check("un coup dans la vitre : elle cede, et ca s'entend", server.cars.has(fermee) and _events.has("vitre") and (_noticed("La vitre vole en éclats.") or _noticed("La vitre cède")))
		_check("le bruit attire un mort a dix-huit metres", calme and n_loin._alert >= 1.0)
		if n_loin != null:
			n_loin.hurt(999.0, _me().global_position, 0.0, moi, "tete")
		await _ouvrir_la(fermee, _contre(auto))
		_check("vitre brisee : on fouille la voiture", int(Net.store.get("key", -1)) == fermee and Net.store.get("genre", "") == "voiture")
		await _fermer()
		# Le corps du mort qu'on vient d'abattre : un soignant de l'hôpital.
		var hopital := Layout.nearest_building("hopital", auto["pos"])
		var mort := _mort_simple(_contre(auto) + Vector3(2.5, 0.0, 0.0), 30.0)
		mort["home"] = int(hopital["id"])
		await _wait(0.6)
		var nm: Node = Net.world.actor_node(int(mort["id"]))
		if nm != null:
			nm.hurt(999.0, _me().global_position, 0.0, moi, "tete")
		await _wait(0.8)
		var cle := Layout.CORPS + int(mort["id"])
		var gisant: Vector3 = mort["pos"]
		var sur_lui := await _ouvrir_la(cle, Vector3(gisant.x - 0.9, 0.2, gisant.z))
		var bon := sur_lui.size() >= 1 and sur_lui.size() <= 3
		for e: Dictionary in sur_lui:
			if not _table_de("soignant").has(e["type"]):
				bon = false
		_check("le corps d'un soignant se fouille : ce qu'il avait sur lui (%d objets)" % sur_lui.size(), Net.store.get("genre", "") == "corps" and bon)
		if sur_lui.size() >= 1:
			var pris: String = sur_lui[0]["type"]
			var n2 := _count(pris)
			Net.request("store_take", [int(sur_lui[0]["uid"]), "auto", 0, 0, false, Grid.PANTALON, 0])
			await _wait(0.5)
			_check("on lui prend quelque chose (%s)" % pris, _count(pris) == n2 + 1)
		await _fermer()
		var vise_corps := await _aim(Vector3(gisant.x, 0.25, gisant.z))
		_check("on vise le corps a terre", vise_corps.get("kind", "") == "actor" and int(vise_corps.get("id", -1)) == int(mort["id"]))
		var debout := _mort_simple(_contre(auto) + Vector3(-4.0, 0.0, 0.0), 100.0)
		await _wait(0.5)
		Net.request("open_store", [Layout.CORPS + int(debout["id"])])
		await _wait(0.5)
		_check("un mort debout ne se fouille pas", int(Net.store.get("key", -1)) != Layout.CORPS + int(debout["id"]))
		var nd: Node = Net.world.actor_node(int(debout["id"]))
		if nd != null:
			nd.hurt(999.0, _me().global_position, 0.0, moi, "tete")
		else:
			server.pop.hurt_zombie(int(debout["id"]), 999.0)
	if libre >= 0:
		var autre: Dictionary = Layout.vehicles()[libre]
		await _ouvrir_la(libre, _contre(autre))
		_check("une voiture restee ouverte se fouille sans rien casser", int(Net.store.get("key", -1)) == libre and not server.cars.has(libre))
		await _fermer()

	# Le frigo d'un logement d'immeuble.
	var ici := _me().global_position
	var immeuble := Layout.nearest_building("immeuble", ici)
	_check("un immeuble en ville", not immeuble.is_empty())
	if not immeuble.is_empty():
		var frigo := _meuble(immeuble, "frigo")
		_check("il a un frigo", frigo >= 0)
		server.set_door(int(immeuble["id"]), true)
		await _open(frigo)
		_check("le frigo de l'immeuble s'ouvre", int(Net.store.get("key", -1)) == frigo and Net.store.get("genre", "") == "frigo")
		await _fermer()

	# Les lumières : le soir, avec du courant ; plus rien à la coupure.
	var lumieres: Node = Net.world.eclairage
	_check("le scenario se joue le soir (--heure=20)", Lights.is_evening(Clock.hour(Net.time)))
	var rue: Vector3 = Lights.street_lamps()[0]
	_goto(Vector3(rue.x, 0.2, rue.z * 0.3))
	await _wait(1.5)
	_check("du courant, le soir : les lampadaires sont allumes", lumieres.lampadaires_allumes())
	_check("des fenetres sont eclairees (%d)" % lumieres.fenetres_allumees(), lumieres.fenetres_allumees() == Lampes.lit_windows(Net.lampes, Net.flags, Net.windows, Net.ruins).size() and lumieres.fenetres_allumees() > 5)
	_check("pres de soi, quelques vraies lumieres (%d)" % lumieres.lumieres_actives(), lumieres.lumieres_actives() >= 1 and lumieres.lumieres_actives() <= 12)
	server.flags["courant"] = false
	server._send_clock()
	await _wait(1.5)
	_check("coupure : tout s'eteint", not lumieres.lampadaires_allumes() and lumieres.fenetres_allumees() == 0 and lumieres.lumieres_actives() == 0)
	server.flags["courant"] = true
	server._send_clock()
	await _wait(1.5)
	_check("le courant revient : tout se rallume", lumieres.lampadaires_allumes() and lumieres.fenetres_allumees() > 5)
	if Net.world.decor != null:
		_check("la lune suit le temps qu'il fait (%s)" % Net.meteo, absf(float(Net.world.decor._lune) - Lights.moonlight(Net.meteo, load("res://scripts/sim/temps.gd").moon(Net.time))) < 0.02)


# --- Ce que voient les autres joueurs ---

## Attend qu'une condition devienne vraie (au plus "max" secondes).
func _jusqua(condition: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if condition.call():
			return true
		await _wait(0.25)
		t += 0.25
	return condition.call()


## L'hôte s'équipe : sac sur le dos, batte à droite, lampe allumée à gauche.
func _equiper() -> void:
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	server._give(pdata, "sac_ecole", {}, moi)
	server._give(pdata, "batte", {}, moi)
	server._give(pdata, "lampe", {}, moi)
	server._changed(moi, pdata)
	await _wait(0.4)
	Net.request_move(int(_item("lampe")["uid"]), "main2", 0, 0, false)
	await _wait(0.4)
	Net.request("light", [true])
	await _wait(0.4)


func _montre() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	var home := Layout.building(Layout.PLAYER_HOME)
	_goto(Layout.standing_spot(home, 1))
	await _equiper()
	_check("l'hote porte sac, batte et lampe allumee", Net.players[moi]["vu"] == {"main": "batte", "main2": "lampe", "sac": "sac_ecole", "lampe": true, "boite": 0.0, "fouille": -1})
	_check("un second joueur a rejoint", await _jusqua(func() -> bool: return Net.players.size() == 2, 60.0))
	if Net.players.size() < 2:
		return
	var ami := 0
	for id in Net.players:
		if id != moi:
			ami = id
	# Ce que tient l'autre, l'hôte le voit aussi.
	var chez_lui: Dictionary = server.players[Net.players[ami]["name"]]
	server._give(chez_lui, "seau", {}, ami)
	server._changed(ami, chez_lui)
	var marionnette: Node3D = Net.world.player_node(ami)
	_check("l'hote voit le seau que l'autre tient", marionnette != null and await _jusqua(func() -> bool: return marionnette.shows("main2") == "seau" or marionnette.shows("main") == "seau", 8.0))
	_check("l'autre n'a ni sac ni lampe : rien de tel sur lui", marionnette != null and marionnette.shows("sac") == "" and marionnette.shows("lampe") == "")
	await _wait(7.0)
	# On fouille le placard, sous ses yeux.
	var placard := _meuble(home, "placard")
	await _open(placard, false)
	_check("l'hote fouille son placard", Net.players[moi]["vu"]["fouille"] == placard)
	await _wait(7.0)
	await _fermer()
	await _wait(4.0)
	# Puis une jambe cassée : on boite.
	Wounds.add(pdata["corps"], "jambe_g", "fracture", 0.8, pdata["profil"])
	server._send_status(moi)
	_check("jambe cassee : l'hote boite aux yeux de tous", await _jusqua(func() -> bool: return float(Net.players[moi]["vu"]["boite"]) > 0.0, 6.0))
	Net.request("light", [false])
	await _jusqua(func() -> bool: return Net.players.size() < 2, 40.0)


func _regarde() -> void:
	_check("on n'est pas l'hote", Net.server == null)
	var hote: Node3D = Net.world.player_node(1)
	_check("l'hote est la", hote != null)
	if hote == null:
		return
	_check("on voit son sac sur son dos", await _jusqua(func() -> bool: return hote.shows("sac") == "sac_ecole", 12.0))
	_check("sa batte dans la main droite", hote.shows("main") == "batte" and hote._model.batte_visible)
	_check("sa lampe dans la main gauche", hote.shows("main2") == "lampe")
	_check("et la lampe est allumee : un faisceau et un point de lumiere", hote.shows("lampe") == "oui" and hote._lampe.visible and hote._halo.visible)
	_check("les objets suivent son corps", (hote._porte["sac"] as Node3D).global_position.distance_to(hote.global_position + Vector3(0, 1.2, 0)) < 0.8 and (hote._porte["main2"] as Node3D).global_position.distance_to(hote.global_position + Vector3(0, 1.0, 0)) < 1.0)
	_check("il ne boite pas, il ne fouille rien", float(hote._model.boiterie) == 0.0 and float(hote._model.penche) == 0.0)
	_check("on a recu un seau, tenu a la main", await _jusqua(func() -> bool: return Grid.MAINS.has(str(_item("seau").get("slot", ""))), 8.0))
	var placard := _meuble(Layout.building(Layout.PLAYER_HOME), "placard")
	_check("il ouvre son placard : on voit les portes ouvertes", await _jusqua(func() -> bool: return Net.world.is_shown_open(placard), 25.0))
	_check("et lui penche dessus", float(hote._model.penche) == 1.0)
	_check("il referme : les portes aussi", await _jusqua(func() -> bool: return not Net.world.is_shown_open(placard), 25.0) and float(hote._model.penche) == 0.0)
	_check("puis il boite", await _jusqua(func() -> bool: return float(hote._model.boiterie) > 0.0, 25.0))
	_check("lampe eteinte : plus de lumiere", await _jusqua(func() -> bool: return hote.shows("lampe") == "", 10.0) and hote.shows("main2") == "lampe")


# --- Captures ---

## Une rue de ville le soir, sous les lampadaires (à lancer avec --heure=21 et --cam).
func _vue_soir() -> void:
	await _wait(25.0)
	await _shot()


## À deux, pour une capture : l'hôte attend l'autre, qui vient se planter devant lui avec son sac
## et sa lampe ; la capture est prise chez l'hôte.
func _vue_joueur() -> void:
	if not _host_only():
		return
	var home := Layout.building(Layout.PLAYER_HOME)
	var p := Layout.doorstep(home, 3.0)
	_goto(p)
	_me().rotation.y = PI if float(home["dir"]) > 0.0 else 0.0
	await _jusqua(func() -> bool: return Net.players.size() == 2, 600.0)
	var server: Node = Net.server
	var ami := 0
	for id in Net.players:
		if id != Net.my_id():
			ami = id
	var chez_lui: Dictionary = server.players[Net.players[ami]["name"]]
	server._give(chez_lui, "sac_rando", {}, ami)
	server._give(chez_lui, "batte", {}, ami)
	server._give(chez_lui, "lampe", {}, ami)
	server._changed(ami, chez_lui)
	await _wait(40.0)
	await _shot()


func _vue_porteur() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	var p := Layout.doorstep(home, 6.5)
	_goto(Vector3(p.x + 0.8, 0.2, p.z))
	_me().rotation.y = (0.0 if float(home["dir"]) > 0.0 else PI) + 2.0    # de trois quarts dos : on voit le sac
	await _jusqua(func() -> bool: return not _item("lampe").is_empty(), 60.0)
	Net.request_move(int(_item("lampe")["uid"]), "main2", 0, 0, false)
	await _wait(0.5)
	Net.request("light", [true])
	await _wait(900.0)


# --- Physique : corps qui tombent, meubles qu'on pousse, objets qu'on lance ---

## Abat un mort d'un coup venu de "de" et attend que sa chute soit figée. Renvoie son corps.
func _abattre(z: Dictionary, de: Vector3, zone := "torse") -> Node:
	var node: Node = Net.world.actor_node(int(z["id"]))
	z["sonne"] = true      # sinon, trois fois sur dix, un coup au corps ne fait que le sonner
	if node != null:
		node.hurt(1000.0, de, 0.0, 1, zone)
	return node


## Pousse (ou tire) un meuble pendant "secondes", comme un joueur qui tient la touche : il se
## tient à "recul" mètres de la face du meuble, regarde dans le sens "sens" et suit le meuble.
## Renvoie le chemin fait par le meuble.
func _pousser(key: int, sens: Vector3, secondes: float, tirer := false) -> float:
	var me := _me()
	var depart: Vector3 = Net.furniture_now(key)["f"]["pos"]
	var t := 0.0
	while t < secondes:
		var f: Dictionary = Net.furniture_now(key)["f"]
		var size: Vector3 = f["size"]
		var p: Vector3 = f["pos"]
		var demi := (size.x if absf(sens.x) > 0.5 else size.z) / 2.0
		# En poussant on est derrière lui ; en tirant, devant, et l'on recule à mesure.
		var ou := p - sens * (demi + 0.75) if not tirer else p + sens * (demi + 0.9)
		_goto(Vector3(ou.x, 0.2, ou.z))
		var regard := sens if not tirer else -sens
		me.rotation.y = atan2(-regard.x, -regard.z)
		await get_tree().physics_frame
		await get_tree().physics_frame
		Net.request("push_furniture", [key, tirer])
		await _wait(0.1)
		t += 0.1 + 2.0 * get_physics_process_delta_time()
	return ((Net.furniture_now(key)["f"]["pos"] as Vector3) - depart).length()


func _physique() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var pop = server.pop
	var me := _me()
	server.meteo = "couvert"
	var home := Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = home["c"]
	var dir: float = home["dir"]
	_check("le moteur physique est Jolt (%s)" % get_viewport().get_world_3d().direct_space_state.get_class(), get_viewport().get_world_3d().direct_space_state.get_class().begins_with("Jolt"))

	# --- 1. Un mort abattu tombe pour de bon, près de là où l'hôte le dit, et se fouille ---
	_goto(Vector3(0, 0.2, 0))
	var z: Dictionary = _mort_simple(Vector3(3, 0, 0), 30.0)
	z["yaw"] = PI / 2.0
	await _wait(1.0)
	var p0: Vector3 = z["pos"]
	var node: Node = _abattre(z, me.global_position)
	_check("le mort a un corps", node != null)
	if node == null:
		return
	await _wait(0.25)
	_check("il est mort pour l'hote", z["mode"] == "dead")
	_check("sa chute est jouee par le moteur physique", node._chute != null and Chute.actives == 1 and node._perso.desarticule)
	var haut: float = (node._perso.os()[M.TETE] as Transform3D).origin.y
	var elan: float = (node._chute._bassin as RigidBody3D).linear_velocity.x if node._chute != null and node._chute._bassin != null else 0.0
	var parti: float = (node._perso.os()[M.TETE] as Transform3D).origin.x - p0.x
	var t := 0.0
	while t < 6.0 and node._chute != null and not node._chute.fige:
		await _wait(0.1)
		t += 0.1
	_check("la chute se fige en quelques secondes (%.1f s)" % t, node._chute != null and node._chute.fige and t <= Physique.CHUTE_SECONDES + 0.5)
	_check("plus rien ne se calcule ensuite", Chute.actives == 0 and node._chute.get_child_count() == 0)
	var tete: Vector3 = (node._perso.os()[M.TETE] as Transform3D).origin
	var bassin: Vector3 = node.corps_vu()
	_check("il est au sol : la tete de %.2f m a %.2f m, le bassin a %.2f m" % [haut, tete.y, bassin.y], haut > 0.9 and tete.y < 0.55 and bassin.y < 0.45 and tete.y > -0.1)
	var ecart := Vector2(bassin.x - (z["pos"] as Vector3).x, bassin.z - (z["pos"] as Vector3).z).length()
	_check("pres de l'endroit decide par l'hote (%.2f m)" % ecart, ecart <= Physique.CHUTE_LAISSE + 0.05)
	_check("pousse par le coup, il part du cote oppose au joueur (tete a %.2f m, bassin a %.2f m/s, un quart de seconde apres)" % [parti, elan], parti > 0.0 or elan > 0.0)
	_check("l'hote n'a pas bouge son corps", (z["pos"] as Vector3).distance_to(p0) < 0.05)
	_goto(Vector3(2.0, 0.2, 0.8))
	await _wait(0.3)
	var vise: Dictionary = await _aim((z["pos"] as Vector3) + Vector3(0, 0.3, 0))
	_check("on le vise la ou l'hote l'a dit (%s)" % [vise], vise.get("kind", "") == "actor" and int(vise.get("id", -1)) == int(z["id"]))
	Net.request("open_store", [Layout.CORPS + int(z["id"])])
	await _wait(1.2)
	_check("le corps se fouille", int(Net.store.get("key", -1)) == Layout.CORPS + int(z["id"]))
	await _fermer()

	# Contre un mur : le corps bute dessus, il ne le traverse pas.
	var mur_z := c.z + dir * (float(home["d"]) / 2.0 + Layout.WALL / 2.0)      # face extérieure de la façade
	var pres := Vector3(c.x + 2.5, 0, mur_z + dir * 0.55)
	var z2: Dictionary = _mort_simple(pres, 30.0)
	_goto(Vector3(pres.x, 0.2, pres.z + dir * 4.0))
	await _wait(1.0)
	var node2: Node = _abattre(z2, me.global_position, "tete")       # le coup le jette vers le mur
	t = 0.0
	while t < 6.0 and (node2 == null or node2._chute == null or not node2._chute.fige):
		await _wait(0.1)
		t += 0.1
	var dans_le_mur := 0
	if node2 != null:
		for os: Transform3D in node2._perso.os().slice(0, M.BATTE):
			if (os.origin.z - mur_z) * dir < -0.12:
				dans_le_mur += 1
		var b2: Vector3 = node2.corps_vu()
		_check("jete contre un mur, le corps s'affale devant (%d os de l'autre cote, bassin a %.2f m du mur, a %.2f m de haut%s)" % [dans_le_mur, (b2.z - mur_z) * dir, b2.y, ", couche d'un bloc" if node2._chute != null and node2._chute.ratee else ""], dans_le_mur == 0 and b2.y < 0.7)

	# Un mort sonné tombe aussi, puis se relève : la chute s'efface.
	var z3: Dictionary = _mort_simple(Vector3(-4, 0, 0.5), 500.0)
	_goto(Vector3(-9, 0.2, 0.5))
	await _wait(1.0)
	z3["mode"] = "down"
	z3["terre"] = 2.5
	await _wait(0.6)
	var node3: Node = Net.world.actor_node(int(z3["id"]))
	_check("sonne, il tombe pour de bon", node3 != null and node3._chute != null and node3._perso.desarticule)
	await _wait(3.2)
	_check("il se releve : sa chute est effacee, il remarche", node3 != null and z3["mode"] != "down" and node3._chute == null and not node3._perso.desarticule and Chute.actives == 0)
	pop.hurt_zombie(int(z3["id"]), 100000.0)

	# Pas plus d'une douzaine de chutes à la fois.
	var groupe := []
	for i in 15:
		groupe.append(_mort_simple(Vector3(-14.0 + float(i % 5) * 1.2, 0, -1.5 + float(i / 5) * 1.5), 30.0))
	_goto(Vector3(-20, 0.2, 0))
	await _wait(1.2)
	for g: Dictionary in groupe:
		_abattre(g, me.global_position)
	await _wait(0.3)
	var couches := 0
	for g: Dictionary in groupe:
		var n: Node = Net.world.actor_node(int(g["id"]))
		if n != null and n._lying:
			couches += 1
	_check("quinze morts abattus d'un coup : %d chutes calculees, les autres se couchent d'un bloc (%d a terre)" % [Chute.actives, couches], Chute.actives == Physique.CHUTES_MAX and couches == 15)
	await _wait(Physique.CHUTE_SECONDES + 0.6)
	_check("toutes figees ensuite", Chute.actives == 0)
	for g: Dictionary in groupe:
		pop.actors.erase(int(g["id"]))
	for autre: Dictionary in [z, z2, z3]:
		pop.actors.erase(int(autre["id"]))
	await _wait(0.5)

	# --- 2. Pousser la table contre la porte ---
	var table := Layout.store_key(int(home["id"]), 0)
	var frigo := _meuble(home, "frigo")
	var porte: Vector3 = Layout.doors()[int(home["id"])]["pos"]
	var t0: Vector3 = Layout.furniture(home)[0]["pos"]
	_check("la table a son volume, qu'on vise", Net.world.furniture_node(table) != null and Physique.movable(Layout.furniture(home)[0]))
	server.set_door(int(home["id"]), false)
	var dessus := []
	for id in Net.world_items:
		var ip: Vector3 = Net.world_items[id]["pos"]
		if absf(ip.x - t0.x) < 0.8 and absf(ip.z - t0.z) < 0.4 and ip.y > 0.75 and ip.y < 1.3:
			dessus.append([id, ip - t0])
	_events.clear()
	var avant_ms := Time.get_ticks_msec()
	var fait := await _pousser(table, Vector3(1, 0, 0), 2.0)
	var duree := float(Time.get_ticks_msec() - avant_ms) / 1000.0
	var v_table := Physique.push_speed(Physique.weight(Layout.furniture(home)[0]))
	_check("la table avance quand on la pousse (%.2f m en %.1f s, soit %.2f m/s pour %.2f attendus)" % [fait, duree, fait / duree, v_table], fait > 0.5 and fait / duree < v_table * 1.15 and fait / duree > v_table * 0.45)
	_check("l'hote retient ou elle est", server.meubles.has(table) and Net.meubles.has(table))
	_check("son volume a suivi", (Net.world.furniture_node(table) as Node3D).position.distance_to(Net.meubles[table]["pos"]) < 0.02)
	_check("ca racle : le bruit s'entend", _events.has("racle"))
	var suivent := true
	for d: Array in dessus:
		suivent = suivent and Net.world_items.has(d[0]) and ((Net.world_items[d[0]]["pos"] as Vector3) - (Net.meubles[table]["pos"] as Vector3)).distance_to(d[1]) < 0.02
	_check("ce qui etait pose dessus a suivi (%d objets)" % dessus.size(), suivent)
	var vise_table: Dictionary = await _aim((Net.meubles[table]["pos"] as Vector3) + Vector3(-0.5, 0.35, 0))
	_check("on la vise la ou elle est maintenant (%s)" % [vise_table.get("cle", -1)], int(vise_table.get("cle", -1)) == table)
	# Jusqu'à la porte : d'abord dans l'axe, puis vers la façade.
	var reste: float = c.x - (Net.meubles[table]["pos"] as Vector3).x
	if absf(reste) > 0.05:
		await _pousser(table, Vector3(signf(reste), 0, 0), absf(reste) / v_table + 0.3)
	# Elle a pu dépasser un peu : on la recentre en la tirant.
	reste = c.x - (Net.meubles[table]["pos"] as Vector3).x
	if absf(reste) > 0.25:
		await _pousser(table, Vector3(signf(reste), 0, 0), absf(reste) / v_table)
	await _pousser(table, Vector3(0, 0, dir), 6.0 / v_table + 1.0)
	var tp: Vector3 = Net.meubles[table]["pos"]
	_check("poussee jusqu'a la facade, elle s'arrete contre le mur (a %.2f m de la porte, decalee de %.2f m)" % [absf(tp.z - porte.z), tp.x - porte.x], absf(absf(tp.z - porte.z) - 0.5) < 0.05)
	_check("elle n'est pas sortie de la maison", Layout.inside(home, tp, -0.4))
	_check("la porte est calee", server.door_blocked(int(home["id"])) > 0.0)
	_notices.clear()
	_goto(Vector3(tp.x - 1.6, 0.2, tp.z - dir * 0.3))
	await _wait(0.3)
	Net.request("toggle_door", [int(home["id"])])
	await _wait(0.3)
	_check("elle ne s'ouvre plus : « Un meuble la bloque. »", Net.doors[int(home["id"])]["open"] == false and _noticed("Un meuble la bloque"))
	var grille := _grille_de(home)
	var seuil := Layout.doorstep(home, 2.0)
	var dedans := Vector3(c.x, 0, c.z)
	_check("pour un vivant, plus de chemin par la porte", grille.path(seuil, dedans).is_empty())
	_check("pour un mort, il en reste un : il faudra enfoncer la porte et repousser la table", not grille.path(seuil, dedans, true).is_empty())

	# Le frigo : trop lourd seul ; à deux, il vient. Ce qu'il contient le suit.
	_donner("montre")
	var f0: Vector3 = Layout.furniture_at(frigo)["f"]["pos"]
	var contenu_avant: Array = await _open(frigo)
	Net.request("store_put", [int(_item("montre")["uid"]), -1, 0, 0, false])
	await _settle()
	_check("une montre rangee au frigo", not _stored("montre").is_empty())
	var combien := (Net.store.get("items", []) as Array).size()
	await _fermer()
	_notices.clear()
	var seul := await _pousser(frigo, Vector3(-1, 0, 0), 0.6, true)
	_check("seul, le frigo ne vient pas : « C'est trop lourd pour toi seul. »", seul < 0.01 and not server.meubles.has(frigo) and _noticed("trop lourd"))
	# Un second joueur qui tire en même temps (l'hôte tient le compte de ceux qui poussent).
	var aide := func() -> void:
		var qui: Dictionary = server.manutention._pousses.get(frigo, {})
		qui[99] = {"t": Time.get_ticks_msec(), "dir": Vector3(-1, 0, 0)}
		server.manutention._pousses[frigo] = qui
	var ensemble := 0.0
	for i in 12:
		aide.call()
		ensemble += await _pousser(frigo, Vector3(-1, 0, 0), 0.12, true)
	_check("a deux, il vient (%.2f m)" % ensemble, ensemble > 0.25 and server.meubles.has(frigo))
	var f1: Vector3 = Net.furniture_now(frigo)["f"]["pos"]
	_check("tire, il est venu vers celui qui tire", f1.x < f0.x - 0.2 and absf(f1.z - f0.z) < 0.02)
	_goto(Vector3(f1.x - 0.9, 0.2, f1.z))
	await _wait(0.3)
	Net.request("open_store", [frigo])
	await _wait(1.0)
	_check("il s'ouvre la ou il est, avec ce qu'il contenait (%d objets, %d avant la montre)" % [(Net.store.get("items", []) as Array).size(), contenu_avant.size()], int(Net.store.get("key", -1)) == frigo and (Net.store.get("items", []) as Array).size() == combien and not _stored("montre").is_empty())
	await _fermer()

	# --- 3. Un mort devant la porte calée : il met plus longtemps à entrer ---
	_goto(Vector3(c.x, 0.2, c.z - dir * 2.8))     # dans l'axe de la porte, hors de vue des fenêtres
	var z4: Dictionary = _mort_simple(Layout.doorstep(home, 5.0), 400.0)
	await _wait(1.0)
	t = 0.0
	var debut := -1.0
	var cede := -1.0
	var entre := -1.0
	var hp_porte := float(Net.doors[int(home["id"])]["hp"])
	var table_avant: Vector3 = Net.meubles[table]["pos"]
	while t < 75.0 and entre < 0.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 10 == 0:
			server.noise(me.global_position, 30.0)
		if debut < 0.0 and float(Net.doors[int(home["id"])]["hp"]) < hp_porte:
			debut = t
		if cede < 0.0 and float(Net.doors[int(home["id"])]["hp"]) <= 0.0:
			cede = t
		if cede >= 0.0 and Layout.inside(home, z4["pos"], -0.9):
			entre = t
		# Le joueur ne se laisse pas approcher.
		if (z4["pos"] as Vector3).distance_to(me.global_position) < 2.5:
			break
	var nominal := ceilf(server.DOOR_HP / 12.0) * 1.3
	_check("il cogne a la porte (%.1f s)" % debut, debut >= 0.0)
	_check("calee, la porte tient plus longtemps : %.1f s contre %.1f s sans meuble" % [cede - debut, nominal], cede > 0.0 and cede - debut > nominal * 1.25)
	var table_apres: Vector3 = Net.meubles[table]["pos"]
	_check("la porte tombee, il repousse la table (%.2f m) ou la brise" % table_avant.distance_to(table_apres), table_avant.distance_to(table_apres) > 0.2 or Net.meubles[table].get("casse", false))
	_check("repousser la table lui prend encore du temps : entre %.1f s apres la porte" % (entre - cede), entre > 0.0 and entre - cede >= 2.0)
	_check("ca s'entend", _events.has("cogne_meuble"))
	pop.hurt_zombie(int(z4["id"]), 100000.0)
	pop.actors.erase(int(z4["id"]))
	await _wait(0.5)

	# --- 4. Lancer : une bouteille de verre éclate, les morts vont vers le bruit ---
	_goto(Vector3(0, 0.2, 0))
	var loin := [_mort_simple(Vector3(25, 0, 0), 60.0), _mort_simple(Vector3(27, 0, 1.5), 60.0)]
	for l: Dictionary in loin:
		l["yaw"] = -PI / 2.0     # ils regardent ailleurs
	_donner("alcool")
	await _en_main("alcool")
	await _wait(1.0)
	me.rotation.y = -PI / 2.0     # vers +x
	me._head.rotation.x = 0.3
	await get_tree().physics_frame
	await get_tree().physics_frame
	_events.clear()
	var avant_lancer := []
	for l: Dictionary in loin:
		avant_lancer.append(l["pos"])
	var impacts := []
	var ecoute := func(what: String, pos: Vector3, _d: Dictionary) -> void:
		if what == "impact":
			impacts.append(pos)
	Net.world_event.connect(ecoute)
	var bouteille := int(_item("alcool")["uid"])
	me.throw_held()
	await _wait(0.3)
	_check("la bouteille a quitte la main", _item("alcool").is_empty())
	_check("elle vole : l'hote la fait tomber pour de bon", _events.has("lance") and server.manutention._vols.size() == 1)
	t = 0.0
	while t < 5.0 and impacts.is_empty():
		await _wait(0.1)
		t += 0.1
	_check("elle touche le sol (%.1f s)" % t, not impacts.is_empty())
	if not impacts.is_empty():
		var imp: Vector3 = impacts[0]
		var portee := Vector2(imp.x, imp.z).length()
		var prevu := Physique.throw_range(Physique.throw_speed(Items.weight("alcool")), 0.42, 1.5)
		_check("a une dizaine de metres, devant (%.1f m, %.1f prevus)" % [portee, prevu], imp.x > 5.0 and absf(imp.z) < 2.0 and absf(portee - prevu) < 3.5)
		await _wait(0.4)
		_check("le verre eclate : il n'en reste rien", _events.has("lance_fin") and _count("alcool") == 0 and not Net.world_items.has(bouteille) and server.manutention._vols.is_empty())
		await _wait(5.0)
		var approche := 0
		for i in loin.size():
			var d0: float = (avant_lancer[i] as Vector3).distance_to(imp)
			var d1: float = (loin[i]["pos"] as Vector3).distance_to(imp)
			if d1 < d0 - 1.5:
				approche += 1
		_check("les morts, a plus de quinze metres et le dos tourne, l'entendent et marchent vers le bruit (%d sur 2)" % approche, approche == 2)
	for l: Dictionary in loin:
		pop.hurt_zombie(int(l["id"]), 100000.0)
		pop.actors.erase(int(l["id"]))

	# Une boîte vide : elle tinte, roule, et reste là où l'hôte l'a vue s'arrêter.
	_donner("boite_vide")
	await _en_main("boite_vide")
	var boite := int(_item("boite_vide")["uid"])
	me.rotation.y = PI / 2.0      # vers -x
	me._head.rotation.x = 0.2
	await get_tree().physics_frame
	await get_tree().physics_frame
	impacts.clear()
	_events.clear()
	me.throw_held()
	t = 0.0
	while t < 8.0 and not Net.world_items.has(boite):
		await _wait(0.1)
		t += 0.1
	_check("la boite lancee retombe et redevient un objet pose (%.1f s)" % t, Net.world_items.has(boite) and _events.has("impact") and _events.has("lance_fin"))
	if Net.world_items.has(boite):
		var bp: Vector3 = Net.world_items[boite]["pos"]
		_check("loin devant, au sol (%.1f m, a %.2f m de haut)" % [absf(bp.x), bp.y], bp.x < -4.0 and bp.x > -30.0 and bp.y < 0.35 and bp.y > -0.1)
		_check("on peut aller la reprendre", Net.world_items[boite]["type"] == "boite_vide")
	Net.world_event.disconnect(ecoute)

	# Un marteau lancé sur un mort le blesse un peu.
	var cible: Dictionary = _mort_simple(Vector3(-4.0, 0, 0), 300.0)
	cible["yaw"] = PI / 2.0
	_donner("marteau")
	await _en_main("marteau")
	await _wait(0.9)
	me.rotation.y = PI / 2.0
	me._head.rotation.x = -0.12
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hp_cible := float(cible["hp"])
	me.throw_held()
	await _wait(1.2)
	_check("un marteau lance sur un mort le blesse un peu (%.0f de moins)" % (hp_cible - float(cible["hp"])), float(cible["hp"]) < hp_cible and float(cible["hp"]) > hp_cible - 30.0)
	pop.hurt_zombie(int(cible["id"]), 100000.0)
	pop.actors.erase(int(cible["id"]))

	# Lâcher un objet : on le voit tomber, mais il est déjà là où l'hôte l'a mis.
	_goto(Vector3(4, 0.2, 2.5))
	await _wait(0.3)
	_donner("conserve")
	await _wait(0.3)
	var conserve := int(_item("conserve")["uid"])
	Net.request_drop(conserve)
	await _wait(0.15)
	_check("lachee, la conserve tombe (habillage), et l'objet est deja a sa place", Net.world.is_falling(conserve) and Net.world_items.has(conserve) and (Net.world_items[conserve]["pos"] as Vector3).y < 0.3)
	await _wait(3.0)
	var noeud: Node3D = Net.world._item_nodes.get(conserve)
	_check("puis elle se fige la ou l'hote l'a dit", not Net.world.is_falling(conserve) and noeud != null and noeud.get_child_count() == 2 and noeud.get_child(0) is MeshInstance3D)
	Net.request_pickup(conserve)
	await _wait(0.4)
	_check("et se ramasse", not _item("conserve").is_empty())

	server.save()
	_check("sauvegarde", true)


## Après relance de l'hôte, ou chez un joueur qui rejoint : les meubles sont restés déplacés.
func _physique_suite() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	var table := Layout.store_key(int(home["id"]), 0)
	var frigo := _meuble(home, "frigo")
	_check("la table est restee deplacee", Net.meubles.has(table))
	_check("le frigo aussi", Net.meubles.has(frigo))
	if not Net.meubles.has(table) or not Net.meubles.has(frigo):
		return
	var tp: Vector3 = Net.meubles[table]["pos"]
	var t0: Vector3 = Layout.furniture(home)[0]["pos"]
	_check("loin de sa place d'origine (%.1f m)" % tp.distance_to(t0), tp.distance_to(t0) > 1.5)
	var volume: Node3D = Net.world.furniture_node(table)
	_check("son volume est la ou elle est", volume != null and volume.position.distance_to(tp) < 0.05)
	if not Net.meubles[table].get("casse", false):
		var vise: Dictionary = await _aim(tp + Vector3(0, 0.3, 0))
		_goto(Vector3(tp.x - 1.5, 0.2, tp.z - float(home["dir"]) * 1.2))
		await _wait(0.3)
		vise = await _aim(tp + Vector3(-0.4, 0.38, -float(home["dir"]) * 0.2))
		_check("on la vise a sa nouvelle place (%s)" % [vise.get("cle", -1)], int(vise.get("cle", -1)) == table)
		# On la pousse encore : vers le fond de la pièce.
		var fait := await _pousser(table, Vector3(0, 0, -float(home["dir"])), 1.5)
		_check("on peut encore la pousser (%.2f m)" % fait, fait > 0.3)
		await _wait(0.3)
		_check("son volume a suivi", volume.position.distance_to(Net.meubles[table]["pos"]) < 0.05)
	if Net.server != null:
		_check("la grille de chemins de l'hote la connait deplacee", _grille_de(home).furniture_moved(table))
	# Le frigo, tiré, a gardé ce qu'on y avait rangé.
	var fp: Vector3 = Net.meubles[frigo]["pos"]
	_goto(Vector3(fp.x - 0.9, 0.2, fp.z))
	await _wait(0.3)
	Net.request("open_store", [frigo])
	var t := 0.0
	while t < 12.0 and (int(Net.store.get("key", -1)) != frigo or Net.store.get("reste", true)):
		await _wait(0.1)
		t += 0.1
	_check("le frigo s'ouvre la ou il a ete tire, la montre y est toujours", int(Net.store.get("key", -1)) == frigo and not _stored("montre").is_empty())
	await _fermer()


## Capture : un mort abattu, effondré contre le mur d'une maison.
func _vue_chute() -> void:
	if Net.server == null:
		return
	var home := Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = home["c"]
	var dir: float = home["dir"]
	Net.server.set_door(Layout.PLAYER_HOME, false)
	var mur_z := c.z + dir * (float(home["d"]) / 2.0 + Layout.WALL / 2.0)
	var places := [Vector3(c.x + 2.2, 0, mur_z + dir * 0.4), Vector3(c.x + 3.6, 0, mur_z + dir * 1.6)]
	var morts := []
	for p: Vector3 in places:
		var z: Dictionary = _mort_simple(p, 30.0)
		z["yaw"] = 0.0 if dir < 0.0 else PI
		morts.append(z)
	_goto(Vector3(c.x + 1.4, 0.2, mur_z + dir * 3.0))
	await _wait(0.8)
	# Le premier, frappé de face à la tête, part en arrière contre le mur ; l'autre est fauché de côté.
	_abattre(morts[0], (morts[0]["pos"] as Vector3) + Vector3(0, 0, dir * 2.0), "tete")
	_abattre(morts[1], (morts[1]["pos"] as Vector3) + Vector3(-2.0, 0, 0), "jambes")
	await _wait(Physique.CHUTE_SECONDES + 1.0)
	await _aim(Vector3(c.x + 2.6, 0.3, mur_z + dir * 0.7))
	await _shot()


## Capture : de l'intérieur, la porte de la maison calée par une armoire et une table.
func _vue_barrage() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	# Une maison de ville qui a une armoire.
	var maison := {}
	var armoire := -1
	for b: Dictionary in Layout.buildings():
		if not b.has("plan"):
			continue
		var meubles := Layout.furniture(b)
		for i in meubles.size():
			if Physique.genre(meubles[i]) == "armoire" and armoire < 0:
				maison = b
				armoire = Layout.store_key(int(b["id"]), i)
	if armoire < 0:
		return
	var c: Vector3 = maison["c"]
	var dir: float = maison["dir"]
	var porte: Vector3 = Layout.doors()[int(maison["id"])]["pos"]
	server.set_door(int(maison["id"]), false)
	var f: Dictionary = Layout.furniture_at(armoire)["f"]
	var size: Vector3 = f["size"]
	# L'hôte pose l'armoire contre la porte (comme si on l'y avait poussée).
	var but := Vector3(porte.x, (f["pos"] as Vector3).y, porte.z - dir * (Layout.WALL / 2.0 + size.z / 2.0 + 0.02))
	server.meubles[armoire] = {"pos": but, "tenue": Physique.solidity(Physique.weight(f)), "casse": false}
	Net.broadcast_furniture(armoire, server.meubles[armoire])
	var ici := Vector3(porte.x - 1.3, 0.2, porte.z - dir * 3.3)
	_goto(ici)
	var z: Dictionary = _mort_simple(Layout.doorstep(maison, 1.0), 30.0)
	z["yaw"] = 0.0 if dir > 0.0 else PI
	await _wait(1.5)
	print("TEST vue-barrage : porte calee par %.0f kg" % server.door_blocked(int(maison["id"])))
	await _aim(Vector3(porte.x, 1.1, porte.z))
	await _shot()


# --- Serrures, clés, alarmes ---

## La porte d'un bâtiment : {id, pos, dir}.
func _porte_de(id: int) -> Dictionary:
	for d: Dictionary in Layout.doors():
		if int(d["id"]) == id:
			return d
	return {}


## Se tient devant une porte (dedans ou dehors) et la vise. Renvoie ce qu'on regarde.
func _devant_porte(id: int, dedans: bool, recul := 1.1) -> Dictionary:
	var b := Layout.building(id)
	var pos: Vector3 = _porte_de(id)["pos"]
	var vers := signf(pos.z - (b["c"] as Vector3).z)    # du centre du bâtiment vers sa porte
	_goto(Vector3(pos.x, 0.2, pos.z + vers * (-recul if dedans else recul)))
	await _wait(0.3)
	return await _aim(pos + Vector3(0, 1.1, 0))


func _invite() -> String:
	return Net.world.hud._prompt.text


func _serrures() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var chez := Layout.PLAYER_HOME
	await _wait(3.0)    # le temps d'une minute de jeu : chacun a tourné sa clé
	# La nuit : commerces et maisons sont fermés à clé.
	var compte: Array = server._residents()
	var maisons := 0
	var fermees := 0
	var commerces := 0
	var rideaux := 0
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if int(compte[0].get(id, 0)) == 0:
			continue
		if Locks.kind(b) == "logement":
			maisons += 1
			fermees += 1 if Locks.locked(Net.doors[id]) else 0
		elif Locks.kind(b) == "commerce":
			commerces += 1
			rideaux += 1 if Locks.locked(Net.doors[id]) else 0
	_check("la nuit, les maisons habitees sont fermees a cle (%d sur %d)" % [fermees, maisons], maisons > 10 and fermees >= maisons - 2)
	_check("les commerces aussi (%d sur %d)" % [rideaux, commerces], commerces > 3 and rideaux >= commerces - 1)
	_check("la maison des joueurs ne se ferme pas toute seule", not Locks.locked(Net.doors[chez]))
	for b: Dictionary in Layout.buildings():
		if Layout.BATIMENTS_CLES.has(b["kind"]):
			_check("les lieux du remede restent ouverts (%s)" % b["kind"], not Locks.locked(Net.doors[int(b["id"])]))
	# Une maison habitée dont un joueur ouvre la serrure : personne ne revient la fermer à
	# chaque minute. Les gens ne tournent leur clé que lorsqu'ils le décident.
	var ouverte := -1
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if Locks.kind(b) == "logement" and int(compte[1].get(id, 0)) > 0 and Locks.locked(Net.doors[id]) and not Net.doors[id]["open"]:
			ouverte = id
			break
	_check("une maison fermee a cle, ses gens dedans", ouverte >= 0)
	if ouverte >= 0:
		Locks.turn(server.doors[ouverte], false)
		for i in 3:
			server._update_locks()
		_check("la serrure ouverte par un joueur n'est pas refermee a chaque minute", not Locks.locked(server.doors[ouverte]))
		server._serrures.erase(ouverte)    # comme lorsqu'un habitant vient de passer la porte
		server._update_locks()
		_check("quand ses gens le decident (l'un d'eux vient de passer), elle est refermee", Locks.locked(server.doors[ouverte]))

	# Chez soi : de l'intérieur, le verrou se tourne sans clé.
	server.set_door(chez, false)
	var vise := await _devant_porte(chez, true)
	_check("on vise sa porte, de l'interieur", vise.get("kind", "") == "door" and int(vise.get("id", -1)) == chez)
	await _wait(0.2)
	_check("l'ecran propose de verrouiller", _invite().contains("Verrouiller"))
	_events.clear()
	_me()._interact(vise, true)
	await _wait(0.4)
	_check("F : la porte est fermee a cle, chez tous", Locks.locked(Net.doors[chez]) and _noticed("fermes à clé") and _events.has("serrure"))
	_check("l'ecran propose de deverrouiller", _invite().contains("Déverrouiller"))
	# Du dehors, sans la clé : elle résiste.
	vise = await _devant_porte(chez, false)
	_notices.clear()
	_events.clear()
	await _wait(0.2)
	_check("dehors et sans cle, l'ecran ne propose rien de plus", not _invite().contains("[F]"))
	_me()._interact(vise, false)
	await _wait(0.4)
	_check("E : elle est fermee a cle", not Net.doors[chez]["open"] and _noticed("fermée à clé") and _events.has("poignee"))
	_me()._interact(vise, true)
	await _wait(0.4)
	_check("F sans la cle ne la deverrouille pas", Locks.locked(Net.doors[chez]))
	# La clé pend près de la porte, à l'intérieur.
	var cle := -1
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "cle" and (Net.world_items[id]["pos"] as Vector3).distance_to(Locks.home_key_spot()) < 0.5:
			cle = id
	_check("la cle de la maison pend pres de la porte", cle >= 0)
	await _devant_porte(chez, true)
	if cle >= 0:
		var vise_cle := await _aim(Net.world_items[cle]["pos"])
		_check("on la vise", vise_cle.get("kind", "") == "item" and int(vise_cle.get("id", -1)) == cle)
		await _wait(0.2)
		_check("elle a un nom, sans numero (%s)" % _invite(), _invite().contains("Clé") and not _invite().contains("4"))
		Net.request_pickup(cle)
		await _wait(0.4)
	_check("la cle est dans la poche", Locks.has_key(Net.inventory, chez))
	vise = await _devant_porte(chez, false)
	await _wait(0.2)
	_check("dehors avec la cle : l'ecran propose de deverrouiller", _invite().contains("Déverrouiller"))
	_me()._interact(vise, true)
	await _wait(0.4)
	_check("F : la cle ouvre la serrure", not Locks.locked(Net.doors[chez]) and not Net.doors[chez]["open"])
	_me()._interact(vise, true)
	await _wait(0.4)
	_check("F encore : on referme a cle en partant", Locks.locked(Net.doors[chez]))
	_me()._interact(vise, false)
	await _wait(0.4)
	_check("E avec la cle : la porte s'ouvre", Net.doors[chez]["open"] and not Net.doors[chez].get("verrou", false))
	_me()._interact(vise, true)
	await _wait(0.3)
	_check("une porte ouverte ne se ferme pas a cle", not Net.doors[chez].get("verrou", false))

	# La maison d'un autre : fermée, ses habitants dedans.
	var autre := -1
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if b["zone"] == Layout.building(chez)["zone"] and Locks.kind(b) == "logement" and Locks.locked(Net.doors[id]) and int(compte[1].get(id, 0)) > 0:
			autre = id
			break
	_check("une maison voisine fermee a cle, ses habitants dedans", autre >= 0)
	if autre < 0:
		return
	vise = await _devant_porte(autre, false)
	_notices.clear()
	_me()._interact(vise, false)
	await _wait(0.4)
	_check("la porte des autres ne s'ouvre pas", not Net.doors[autre]["open"] and _noticed("fermée à clé"))
	_check("la cle de chez soi n'y fait rien", not Locks.has_key(Net.inventory, autre))
	# À la batte : chaque coup l'entame.
	_donner("batte")
	await _wait(0.2)
	await _prendre_en_main("batte")
	vise = await _devant_porte(autre, false, 0.9)
	var hp0 := float(Net.doors[autre]["hp"])
	Net.request_attack()
	await _wait(1.0)
	var hp1 := float(Net.doors[autre]["hp"])
	_check("un coup de batte entame la porte (%.0f -> %.0f)" % [hp0, hp1], hp1 < hp0 and hp1 > 0.0 and Locks.locked(Net.doors[autre]))
	_check("il en faudrait beaucoup", (hp0 - hp1) * 4.0 < hp0)
	# Au pied-de-biche : long, et ça s'entend.
	await _ranger("batte")
	_donner("pied_de_biche")
	await _wait(0.2)
	await _prendre_en_main("pied_de_biche")
	vise = await _devant_porte(autre, false, 0.9)
	await _wait(0.2)
	_check("l'ecran propose de forcer la porte", _invite().contains("Forcer la porte"))
	var ppos: Vector3 = _porte_de(autre)["pos"]
	var dehors := signf(ppos.z - (Layout.building(autre)["c"] as Vector3).z)
	var temoin := _mort_simple(ppos + Vector3(0.0, 0.0, dehors * 7.5), 100.0)    # sous la pluie, on entend moins loin
	await _wait(0.8)
	var n_temoin: Node = Net.world.actor_node(int(temoin["id"]))
	if n_temoin != null:
		n_temoin._alert = 0.0
		n_temoin.set_physics_process(false)    # il écoute, il ne vient pas
	_events.clear()
	_notices.clear()
	var t0 := Time.get_ticks_msec()
	var premier := 0
	while not Net.doors[autre].get("force", false) and Time.get_ticks_msec() - t0 < 40000:
		_me()._lock_work(autre)    # la touche tenue : l'hôte donne la cadence
		await _wait(0.2)
		if premier == 0 and int(server._forces_portes.get(autre, 0)) >= 1:
			premier = Time.get_ticks_msec()
			_check("un effort ne suffit pas", Locks.locked(Net.doors[autre]) and _events.has("force"))
	var duree := float(Time.get_ticks_msec() - t0) / 1000.0
	_check("la serrure cede, apres un long moment (%.1f s)" % duree, Net.doors[autre].get("force", false) and duree > 6.0 and _noticed("serrure"))
	_check("le mort, a huit metres, a entendu", n_temoin != null and n_temoin._alert >= 1.0)
	if n_temoin != null:
		n_temoin.set_physics_process(true)
		n_temoin.hurt(999.0, _me().global_position, 0.0, moi, "tete")
	# La serrure forcée ne ferme plus.
	server.set_door(autre, false)
	await _ranger("pied_de_biche")
	vise = await _devant_porte(autre, true)
	_notices.clear()
	Net.request("lock_door", [autre])
	await _wait(0.4)
	_check("la serrure forcee ne ferme plus", not Locks.locked(Net.doors[autre]) and _noticed("cassée"))
	await _wait(2.5)
	_check("ses habitants ne la referment pas non plus", not Locks.locked(Net.doors[autre]))

	# La clé dans la poche d'un habitant.
	var porteur := {}
	for id in server.pop.actors:
		var a: Dictionary = server.pop.actors[id]
		if a["kind"] == "civil" and a["mode"] != "dead" and int(a["home"]) != autre and not Locks.corpse_key(a, server.graine).is_empty():
			porteur = a
			break
	_check("un habitant qui a sa cle sur lui", not porteur.is_empty())
	if not porteur.is_empty():
		var vivait: String = porteur["mode"]
		porteur["mode"] = "dead"    # le temps de regarder dans ses poches
		server._fill_corpse(Layout.CORPS + int(porteur["id"]))
		porteur["mode"] = vivait
		var poches: Array = server.stores.get(Layout.CORPS + int(porteur["id"]), [])
		var trouvee := false
		for it: Dictionary in poches:
			if it["type"] == "cle" and int(it["etat"].get("porte", -1)) == int(porteur["home"]):
				trouvee = true
		_check("sa cle est dans ses poches : celle de chez lui", trouvee)
		server.stores.erase(Layout.CORPS + int(porteur["id"]))
	# Le double, dans un meuble de la maison.
	var doubles := 0
	for key: int in server.stores:
		if key < Layout.VEHICULES:
			for it: Dictionary in server.stores[key]:
				if it["type"] == "cle" and int(it["etat"].get("porte", -1)) == key / 100:
					doubles += 1
	_check("des doubles de cles sont ranges dans les maisons et les commerces (%d)" % doubles, doubles > 10)

	# L'alarme d'un commerce : tant qu'il y a du courant.
	var boutique := -1
	var muette := -1
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if Locks.kind(b) == "commerce" and Locks.locked(Net.doors[id]):
			if Locks.has_alarm(b, server.graine) and boutique < 0:
				boutique = id
			elif not Locks.has_alarm(b, server.graine) and muette < 0:
				muette = id
	_check("un commerce ferme qui a une alarme, un autre qui n'en a pas", boutique >= 0 and muette >= 0)
	if boutique >= 0 and muette >= 0:
		_check("il y a du courant", server.flags.get("courant", false))
		server.break_in(muette)
		await _wait(0.3)
		# (Ceux qui dorment dedans peuvent la repousser aussitôt : on ne regarde que la serrure.)
		_check("sans alarme, la porte forcee ne declenche rien", Net.doors[muette].get("force", false) and not Net.doors[muette].has("alarme"))
		await _prendre_en_main("pied_de_biche")
		vise = await _devant_porte(boutique, false, 0.9)
		var bpos: Vector3 = _porte_de(boutique)["pos"]
		var cote := signf(bpos.z - (Layout.building(boutique)["c"] as Vector3).z)
		var loin := _mort_simple(bpos + Vector3(0.0, 0.0, cote * 60.0) if absf(bpos.z + cote * 60.0) < 30.0 else bpos + Vector3(60.0, 0.0, cote * 3.0), 100.0)
		await _wait(0.8)
		var n_loin: Node = Net.world.actor_node(int(loin["id"]))
		if n_loin != null:
			n_loin._alert = 0.0
			n_loin.set_physics_process(false)
		server._forces_portes[boutique] = Locks.FORCE_EFFORTS - 2
		_events.clear()
		t0 = Time.get_ticks_msec()
		while not Net.doors[boutique].get("force", false) and Time.get_ticks_msec() - t0 < 12000:
			if n_loin != null and int(server._forces_portes.get(boutique, 0)) == Locks.FORCE_EFFORTS - 1 and premier >= 0:
				premier = -1
				_check("a soixante metres, on n'entend pas le pied-de-biche", n_loin._alert < 1.0)
			_me()._lock_work(boutique)
			await _wait(0.2)
		await _wait(2.0)
		_check("la porte forcee, l'alarme part", Net.doors[boutique].get("force", false) and Net.doors[boutique].has("alarme") and _events.has("alarme"))
		_check("a soixante metres, le mort l'entend", (n_loin != null and n_loin._alert >= 1.0) or loin["mode"] == "chase")
		# Le courant coupé la fait taire.
		server.flags["courant"] = false
		await _wait(2.2)
		_check("le courant coupe, elle se tait", not Net.doors[boutique].has("alarme"))
		server.flags["courant"] = true
		server._trip_alarm(boutique)
		await _wait(0.3)
		_check("elle ne repart pas une seconde fois", not Net.doors[boutique].has("alarme"))
		if n_loin != null:
			n_loin.set_physics_process(true)
			n_loin.hurt(999.0, _me().global_position, 0.0, moi, "tete")

	# Les morts, eux, enfoncent une porte fermée à clé comme une autre.
	var troisieme := -1
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if Locks.kind(b) == "logement" and Locks.locked(Net.doors[id]) and id != autre:
			troisieme = id
			break
	if troisieme >= 0:
		var solide := float(Net.doors[troisieme]["hp"])
		server.bash_door(troisieme, solide * 0.5)
		_check("un mort l'entame comme une autre", float(Net.doors[troisieme]["hp"]) < solide and Locks.locked(Net.doors[troisieme]))
		_check("elle cede sous les coups", server.bash_door(troisieme, solide) and not Locks.locked(Net.doors[troisieme]) and not Net.doors[troisieme].has("verrou"))

	# Le matin : les commerces rouvrent ; à l'annonce, une partie baisse le rideau.
	_goto(Vector3((Layout.building(chez)["c"] as Vector3).x, 0.2, 0.0))
	server.time += (11.0 - Clock.hour(server.time) + 24.0) * Clock.HOUR if Clock.hour(server.time) > 11.0 else (11.0 - Clock.hour(server.time)) * Clock.HOUR
	await _wait(3.0)
	rideaux = 0
	commerces = 0
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if Locks.kind(b) == "commerce" and float(Net.doors[id]["hp"]) > 0.0 and not Net.doors[id].get("force", false):
			commerces += 1
			rideaux += 1 if Locks.locked(Net.doors[id]) else 0
	_check("a onze heures, les commerces sont ouverts (%d fermes sur %d)" % [rideaux, commerces], commerces > 3 and rideaux == 0)
	server._lock_shops()
	await _wait(0.3)
	rideaux = 0
	for b: Dictionary in Layout.buildings():
		if Locks.kind(b) == "commerce" and Locks.locked(Net.doors[int(b["id"])]):
			rideaux += 1
	_check("a l'annonce, une partie des commercants baissent le rideau (%d sur %d)" % [rideaux, commerces], rideaux > 0 and rideaux < commerces)


# --- Voitures ---

## La grille de chemins de la zone où se trouve ce point, ou null.
func _grille_a(pos: Vector3) -> Object:
	for z: Dictionary in Net.world._grids:
		if (z["rect"] as Rect2).has_point(Vector2(pos.x, pos.z)):
			return z["grid"]
	return null


## Une voiture garée qui a de la chaussée libre devant elle (trente-cinq mètres) : son numéro,
## ou -1. "fermee" : on la veut fermée à clé.
func _voiture_libre(fermee: bool) -> int:
	var server: Node = Net.server
	for key: int in Layout.vehicles():
		var f: Dictionary = Layout.vehicles()[key]
		if f["type"] != "voiture" or Containers.car_locked("voiture", key, server.graine) != fermee:
			continue
		var p: Vector3 = f["pos"]
		var devant := Vehicles.forward(float(f["yaw"]))
		var cote := devant.cross(Vector3.UP)
		var libre := true
		for ecart: float in [-1.0, 0.0, 1.0]:
			var a := p + devant * 2.6 + cote * ecart
			if not Net.world.line_clear(Vector3(a.x, 0.7, a.z), Vector3(a.x, 0.7, a.z) + devant * 35.0):
				libre = false
		# … et qui reste, au bout de sa course, dans la même grille de chemins (il n'y en a pas entre les lieux).
		if libre and absf(devant.x) > 0.95 and _grille_a(p) != null and _grille_a(p + devant * 50.0) == _grille_a(p):
			return key
	return -1


## Tient les commandes pendant "secondes", comme le ferait la touche tenue.
func _conduire(gaz: float, volant: float, frein: bool, secondes: float) -> void:
	var touches: Array[String] = []
	if gaz > 0.0:
		touches.append("avancer")
	elif gaz < 0.0:
		touches.append("reculer")
	if volant > 0.0:
		touches.append("droite")
	elif volant < 0.0:
		touches.append("gauche")
	if frein:
		touches.append("sauter")
	for touche: String in touches:
		Input.action_press(touche)
	await _wait(secondes)
	for touche: String in touches:
		Input.action_release(touche)


## Insiste sur le contact (F tenu) jusqu'à ce que "fini" soit vrai. Renvoie les secondes passées.
func _contact(fini: Callable, max_seconds: float) -> float:
	var t0 := Time.get_ticks_msec()
	while not fini.call() and Time.get_ticks_msec() - t0 < int(max_seconds * 1000.0):
		Net.request("car_ignite")
		await _wait(0.3)
	return float(Time.get_ticks_msec() - t0) / 1000.0


func _voiture() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	var key := _voiture_libre(true)
	_check("une voiture fermee a cle, la rue libre devant elle", key >= 0)
	if key < 0:
		return
	var f: Dictionary = Layout.vehicles()[key]
	var depart: Vector3 = f["pos"]
	var cap := float(f["yaw"])
	# Du plan au monde : elle a son volume à elle, que les chemins contournent.
	var corps_auto: Node3D = Net.world.car_node(key)
	_check("la voiture a son propre volume, la ou le plan la gare", corps_auto != null and corps_auto.position.distance_to(depart) < 0.05)
	var grille := _grille_a(depart)
	_check("les chemins la contournent", grille != null and not grille.is_free(depart))
	_goto(_contre(f))
	await _wait(0.4)
	var vise := await _aim(depart + Vector3(0, 0.2, 0))
	_check("on la vise", vise.get("kind", "") == "furniture" and int(vise.get("cle", -1)) == key)
	await _wait(0.2)
	_check("l'ecran propose d'y monter", _invite().contains("Monter"))
	# Fermée à clé : on n'y monte pas.
	_notices.clear()
	_me()._interact(vise, true)
	await _wait(0.4)
	_check("fermee a cle : on ne monte pas", Net.seat_of(moi).is_empty() and _noticed("fermée à clé"))
	# La vitre brisée : on entre, et l'alarme hurle si elle en a une.
	var car: Dictionary = server._car(key)
	car["etat"] = 1.0
	car["batterie"] = 1.0
	server.autonomie.reservoirs[str(key)] = 3.0
	var alarme := Vehicles.has_alarm(key, server.graine)
	_events.clear()
	server._smash_car(moi, pdata, key)
	await _wait(2.0)
	_check("vitre brisee : l'alarme part si elle en a une (%s)" % ("oui" if alarme else "non"), car.has("alarme") == alarme and _events.has("alarme") == alarme)
	_me()._interact(vise, true)
	await _wait(0.5)
	var siege: Dictionary = Net.seat_of(moi)
	_check("F : on est au volant", int(siege.get("key", -1)) == key and int(siege.get("siege", -1)) == 0 and _events.has("portiere"))
	await _wait(0.3)
	_check("le joueur est a sa place, dans la voiture", Vehicles.covers(car, _me().global_position) and _me().global_position.distance_to(Vehicles.seat_pos(car, 0)) < 0.1)
	_check("l'hote le sait assis", int(server.look_of(moi, pdata).get("voiture", -1)) == key and (Net.states[moi]["pos"] as Vector3).distance_to(Vehicles.seat_pos(car, 0)) < 0.2)
	_check("a bord, l'ecran dit le contact et l'aiguille, en mots (%s)" % _invite(), _invite().contains("Descendre") and _invite().contains("Contact") and not _invite().contains("3"))
	# Sans clé ni lame : rien.
	_notices.clear()
	Net.request("car_ignite")
	await _wait(0.5)
	_check("sans cle ni lame, pas de contact", not car["marche"] and not car["fils"] and _noticed("clé"))
	# Les fils : affaire de savoir-faire. Un novice y passe du temps ; on donne ici la main d'un mécanicien.
	_donner("couteau")
	await _wait(0.3)
	_check("un novice n'a presque aucune chance aux fils", Vehicles.hotwire_chance(Skills.level(server._skills(pdata), "mecanique")) < 0.15)
	var avant_meca := float(server._skills(pdata)["xp"]["mecanique"])
	await _wait(3.2)
	Net.request("car_ignite")
	await _wait(0.5)
	_check("chercher les fils apprend la mecanique", float(server._skills(pdata)["xp"]["mecanique"]) > avant_meca)
	server._skills(pdata)["xp"]["mecanique"] = 100000.0
	car["ancienne"] = true
	var duree := await _contact(func() -> bool: return car["fils"], 45.0)
	_check("les fils trouves (%.1f s)" % duree, car["fils"] and not car["marche"])
	_events.clear()
	duree = await _contact(func() -> bool: return car["marche"], 20.0)
	_check("le moteur demarre", car["marche"] and _events.has("demarreur") and _noticed("démarre"))
	_check("demarrer a tire sur la batterie", float(car["batterie"]) < 1.0)
	_check("moteur en marche, l'alarme s'est tue", not car.has("alarme") or not Vehicles.rings(car, server.time))
	await _wait(1.0)
	_check("la main qui insistait ne coupe pas le contact", car["marche"])
	_check("l'ecran propose de couper le contact", _invite().contains("Couper le contact"))
	# Rouler : l'hôte décide de la position.
	var devant := Vehicles.forward(cap)
	var temoin := _mort_simple(depart - devant * 22.0, 100.0)
	await _wait(0.8)
	var n_temoin: Node = Net.world.actor_node(int(temoin["id"]))
	if n_temoin != null:
		n_temoin._alert = 0.0
		n_temoin.set_physics_process(false)
	var essence0: float = server.car_fuel(key)
	await _conduire(1.0, 0.0, false, 3.0)
	var parcouru := ((car["pos"] as Vector3) - depart).dot(devant)
	_check("trois secondes de gaz : elle a avance (%.1f m, %.1f m/s)" % [parcouru, float(car["v"])], parcouru > 8.0 and float(car["v"]) > 6.0)
	_check("elle est restee sur sa file", absf(((car["pos"] as Vector3) - depart).dot(devant.cross(Vector3.UP))) < 0.5)
	_check("son volume l'a suivie", corps_auto.position.distance_to(car["pos"]) < 0.3)
	_check("le conducteur aussi", _me().global_position.distance_to(Vehicles.seat_pos(car, 0)) < 0.6 and (Net.states[moi]["pos"] as Vector3).distance_to(car["pos"]) < 2.5)
	_check("l'essence baisse", server.car_fuel(key) < essence0)
	_check("le moteur s'entend de loin : le mort, loin derriere, a entendu", n_temoin != null and n_temoin._alert >= 1.0)
	_check("tant qu'elle roule, les chemins ne la comptent plus", grille != null and grille.is_free(depart))
	# Le volant.
	var cap0 := float(car["yaw"])
	await _conduire(1.0, 1.0, false, 0.6)
	_check("volant a droite : son cap tourne", angle_difference(cap0, float(car["yaw"])) < -0.05)
	await _conduire(0.0, -1.0, false, 0.5)
	# Le frein.
	await _conduire(0.0, 0.0, true, 2.5)
	await _wait(0.5)
	_check("au frein, elle s'arrete", absf(float(car["v"])) < 0.01)
	_check("on ne saute pas en marche, mais a l'arret on peut couper", car["marche"])
	var arret: Vector3 = car["pos"]
	Net.request("car_ignite")
	await _wait(0.6)
	_check("F : contact coupe", not car["marche"])
	await _wait(0.5)
	var grille2 := _grille_a(arret)
	_check("garee ailleurs, les chemins la contournent la ou elle est (%s, depart libre : %s, a %.1f m)" % ["hors grille" if grille2 == null else ("prise" if not grille2.is_free(arret) else "libre"), grille.is_free(depart), arret.distance_to(depart)], grille2 != null and not grille2.is_free(arret) and grille.is_free(depart))
	_check("son coffre se fouille la ou elle est", (Net.car_now(key)["pos"] as Vector3).distance_to(arret) < 0.01)
	if n_temoin != null:
		n_temoin.set_physics_process(true)
		n_temoin.hurt(999.0, _me().global_position, 0.0, moi, "tete")

	# Le mur : droit dans une maison, d'une place d'où rien ne gêne l'élan.
	var mur := {}
	var elan := Vector3.ZERO
	var vers := Vector3.ZERO
	for b: Dictionary in Layout.buildings():
		if not mur.is_empty():
			break
		if b["kind"] != "maison" or int(b["id"]) == Layout.PLAYER_HOME or b["zone"] != Layout.building(Layout.PLAYER_HOME)["zone"]:
			continue
		var bc: Vector3 = b["c"]
		for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var demi: float = (float(b["w"]) if d.x != 0.0 else float(b["d"])) / 2.0
			var place := Vector3(bc.x, 0.0, bc.z) + d * (demi + 13.0)
			var travers := d.cross(Vector3.UP)
			var libre := true
			for ecart: float in [-1.1, 0.0, 1.1]:
				for haut: float in [0.35, 1.0]:
					var a := place + travers * ecart + Vector3(0, haut, 0)
					if not Net.world.line_clear(a + d * 2.3, a - d * 12.0) or Net.world.line_clear(a, a - d * 15.0):
						libre = false
			if libre:
				mur = b
				elan = place
				vers = -d
				break
	_check("une maison devant laquelle prendre de l'elan", not mur.is_empty())
	if mur.is_empty():
		return
	car["pos"] = Vector3(elan.x, Vehicles.HAUT / 2.0, elan.z)
	car["yaw"] = atan2(-vers.x, -vers.z)
	_check("elle regarde le mur", Vehicles.forward(float(car["yaw"])).dot(vers) > 0.99)
	car["v"] = 0.0
	car["marche"] = true
	server._car_changed(key)
	await _wait(0.3)
	pdata["hp"] = 100.0
	_events.clear()
	_notices.clear()
	var t := 0.0
	var vmax := 0.0
	Input.action_press("avancer")
	while t < 6.0 and not _events.has("choc"):
		vmax = maxf(vmax, float(car["v"]))
		await _wait(0.05)
		t += 0.05
	Input.action_release("avancer")
	await _wait(0.4)
	_check("lancee contre un mur (%.1f m/s) : le choc" % vmax, _events.has("choc") and vmax > 6.5 and absf(float(car["v"])) < 0.5)
	_check("elle n'est pas entree dans la maison", not Layout.inside(mur, car["pos"], 0.5))
	_check("la tole a paye (etat %.2f)" % float(car["etat"]), float(car["etat"]) < 0.95)
	_check("le conducteur aussi (%.0f)" % float(pdata["hp"]), float(pdata["hp"]) < 97.0 and _noticed("choc"))
	_check("l'ecran le dit en mots", Vehicles.describe(car) != "")

	# Le mort fauché : il faut de l'élan.
	pdata["hp"] = 100.0
	pdata["corps"]["blessures"] = []
	car["pos"] = depart
	car["yaw"] = cap
	car["v"] = 0.0
	car["etat"] = 1.0
	car["marche"] = true
	server._car_changed(key)
	await _wait(0.3)
	var pieton := _mort_simple(depart + devant * 16.0, 100.0)
	await _wait(0.8)
	var n_pieton: Node = Net.world.actor_node(int(pieton["id"]))
	if n_pieton != null:
		n_pieton.set_physics_process(false)
	_events.clear()
	await _conduire(1.0, 0.0, false, 3.6)
	await _conduire(0.0, 0.0, true, 2.5)
	parcouru = ((car["pos"] as Vector3) - depart).dot(devant)
	_check("le mort sur la chaussee est fauche (%s, %.0f)" % [pieton["mode"], float(pieton["hp"])], _events.has("choc") and (pieton["mode"] in ["dead", "down"] or float(pieton["hp"]) < 100.0))
	_check("elle lui est passee dessus (%.1f m)" % parcouru, parcouru > 18.0)
	_check("la voiture en garde la trace", float(car["etat"]) < 1.0 and float(car["etat"]) > 0.9)
	if n_pieton != null:
		n_pieton.set_physics_process(true)
		if not n_pieton.is_dead():
			n_pieton.hurt(999.0, _me().global_position, 0.0, moi, "tete")

	# La panne sèche, et le bidon.
	server.autonomie.reservoirs[str(key)] = 0.0005
	_notices.clear()
	await _conduire(1.0, 0.0, false, 1.5)
	await _conduire(0.0, 0.0, true, 2.0)
	_check("panne seche : le moteur s'arrete", not car["marche"] and _noticed("essence"))
	_notices.clear()
	await _wait(1.3)
	Net.request("car_ignite")
	await _wait(0.5)
	_check("sans essence, il ne repart pas", not car["marche"] and _noticed("essence"))
	# Descendre.
	Net.request("car_leave")
	await _wait(0.8)
	_check("E : on descend, a cote de la portiere", Net.seat_of(moi).is_empty() and not Vehicles.covers(car, _me().global_position) and Vehicles.distance(car, _me().global_position) < 1.5)
	_check("l'hote ne le voit plus assis", not server.look_of(moi, pdata).has("voiture"))
	_donner("essence")
	await _wait(0.3)
	await _prendre_en_main("essence")
	var bidon := Items.quantity("essence", _item("essence")["etat"])
	vise = await _aim((car["pos"] as Vector3) + Vector3(0, 0.2, 0))
	await _wait(0.2)
	_check("bidon en main, l'ecran propose de verser", vise.get("kind", "") == "furniture" and _invite().contains("Verser"))
	_me()._interact(vise, true)
	await _wait(0.5)
	_check("le bidon passe dans le reservoir (%.1f)" % server.car_fuel(key), server.car_fuel(key) >= float(bidon) - 0.01 and _item("essence").is_empty() or Items.quantity("essence", _item("essence").get("etat", {})) < bidon)
	_check("l'aiguille remonte", int(car["jauge"]) >= 1)

	# Une autre voiture : son alarme, tant qu'il y a de la batterie.
	var sirene := -1
	for k: int in Layout.vehicles():
		if k != key and Layout.vehicles()[k]["type"] == "voiture" and Vehicles.has_alarm(k, server.graine) and Containers.car_locked("voiture", k, server.graine):
			sirene = k
			break
	_check("une voiture fermee qui a une alarme", sirene >= 0)
	if sirene >= 0:
		var autre: Dictionary = server._car(sirene)
		autre["batterie"] = 0.9
		var ou: Vector3 = autre["pos"]
		_goto(_contre(Layout.vehicles()[sirene]))
		await _wait(0.5)
		var loin := _mort_simple(ou + Vector3(40.0 if ou.x < 0.0 else -40.0, 0.0, -ou.z), 100.0)    # sous la pluie, on entend moins loin
		await _wait(0.8)
		var n_loin: Node = Net.world.actor_node(int(loin["id"]))
		if n_loin != null:
			n_loin._alert = 0.0
			n_loin.set_physics_process(false)
		_events.clear()
		server._smash_car(moi, pdata, sirene)
		await _wait(2.2)
		_check("la vitre brisee, elle hurle", autre.has("alarme") and _events.has("alarme"))
		_check("a quarante metres, le mort l'entend", (n_loin != null and n_loin._alert >= 1.0) or loin["mode"] == "chase")
		_check("elle mange la batterie", float(autre["batterie"]) < 0.9)
		autre["batterie"] = 0.0
		await _wait(2.0)
		_check("batterie a plat : elle se tait", not autre.has("alarme"))
		if n_loin != null:
			n_loin.set_physics_process(true)
			n_loin.hurt(999.0, _me().global_position, 0.0, moi, "tete")

	# Pour la suite : la voiture est ramenée devant chez elle, moteur coupé ; une porte fermée
	# à clé, une autre forcée.
	car["pos"] = depart + devant * 6.0
	car["yaw"] = cap
	car["v"] = 0.0
	car["marche"] = false
	server._car_changed(key)
	var chez := Layout.PLAYER_HOME
	server.set_door(chez, false)
	await _devant_porte(chez, true)
	Net.request("lock_door", [chez])
	await _wait(0.4)
	_check("la maison est fermee a cle de l'interieur", Locks.locked(Net.doors[chez]))
	var voisine := int(mur["id"])
	server.set_door(voisine, false)
	Locks.turn(server.doors[voisine], true)
	server.break_in(voisine)
	_check("la porte du voisin est forcee", Net.doors[voisine].get("force", false) and Net.doors[voisine]["open"])
	server.save()
	await _wait(0.5)


func _voiture_suite() -> void:
	var moi := Net.my_id()
	# Les serrures sont restées en l'état.
	_check("la maison est restee fermee a cle", Locks.locked(Net.doors.get(Layout.PLAYER_HOME, {})))
	var forcees := 0
	for id: int in Net.doors:
		forcees += 1 if Net.doors[id].get("force", false) else 0
	_check("la serrure forcee l'est restee", forcees == 1)
	# La voiture est là où on l'a laissée.
	var key := -1
	for k: int in Net.autos:
		if Net.autos[k].get("fils", false):
			key = k
	_check("la voiture dont on a trouve les fils est connue", key >= 0)
	if key < 0:
		return
	var car: Dictionary = Net.autos[key]
	var f: Dictionary = Layout.vehicles()[key]
	var devant := Vehicles.forward(float(f["yaw"]))
	var ecart: Vector3 = (car["pos"] as Vector3) - (f["pos"] as Vector3)
	_check("elle est restee ou on l'a laissee, plus loin dans sa rue (%.1f m)" % ecart.dot(devant), ecart.dot(devant) > 5.8 and absf(ecart.dot(devant.cross(Vector3.UP))) < 1.5)
	_check("moteur coupe, personne a bord", not car["marche"] and (car["occ"] as Dictionary).is_empty())
	var corps_auto: Node3D = Net.world.car_node(key)
	_check("son volume est la aussi", corps_auto != null and corps_auto.position.distance_to(car["pos"]) < 0.3)
	_check("l'aiguille n'est pas au fond", int(car.get("jauge", 0)) >= 1)
	if Net.server != null:
		var grille := _grille_a(car["pos"])
		_check("les chemins la contournent la ou elle est, plus la ou elle etait", grille != null and not grille.is_free(car["pos"]) and grille.is_free((f["pos"] as Vector3) - devant * 1.5))
		_check("l'essence versee y est encore", Net.server.car_fuel(key) >= 1.0)
	# On y monte et on roule : chez celui qui a rejoint, tout passe par l'hôte.
	_goto(_contre(Net.car_now(key)))
	await _wait(0.5)
	var vise := await _aim((car["pos"] as Vector3) + Vector3(0, 0.2, 0))
	_check("on la vise la ou elle est", vise.get("kind", "") == "furniture" and int(vise.get("cle", -1)) == key)
	await _wait(0.2)
	_check("l'ecran propose d'y monter", _invite().contains("Monter"))
	_me()._interact(vise, true)
	await _wait(0.8)
	_check("au volant", int(Net.seat_of(moi).get("key", -1)) == key and int(Net.seat_of(moi).get("siege", -1)) == 0)
	await _wait(0.3)
	_check("assis dedans", _me().global_position.distance_to(Vehicles.seat_pos(car, 0)) < 0.3)
	var duree := await _contact(func() -> bool: return Net.autos[key]["marche"], 25.0)
	_check("les fils sont restes trouves : le moteur demarre (%.1f s)" % duree, Net.autos[key]["marche"])
	await _wait(1.0)
	var depart: Vector3 = Net.autos[key]["pos"]
	await _conduire(1.0, 0.0, false, 2.5)
	var parcouru := ((Net.autos[key]["pos"] as Vector3) - depart).dot(devant)
	_check("elle roule (%.1f m)" % parcouru, parcouru > 5.0)
	_check("son volume et le conducteur la suivent", corps_auto.position.distance_to(Net.autos[key]["pos"]) < 2.5 and _me().global_position.distance_to(corps_auto.position) < 2.5)
	await _conduire(0.0, 0.0, true, 2.5)
	await _wait(0.6)
	_check("elle s'arrete", absf(float(Net.autos[key]["v"])) < 0.05)
	_check("arretee, son volume est ou l'hote la dit", corps_auto.position.distance_to(Net.autos[key]["pos"]) < 0.3)
	Net.request("car_ignite")
	await _wait(1.0)
	_check("contact coupe", not Net.autos[key]["marche"])
	Net.request("car_leave")
	await _wait(1.0)
	_check("on descend a cote", Net.seat_of(moi).is_empty() and not Vehicles.covers(Net.autos[key], _me().global_position) and Vehicles.distance(Net.autos[key], _me().global_position) < 1.6)



# --- La faune sauvage : fuir, tirer, dépecer, s'envoler ---

## Pose une bête ici ; « calme », elle ne réfléchit plus d'elle-même (une peur la réveille).
func _bete_proche(calme: bool, kind: String, pos: Vector3) -> Dictionary:
	var a: Dictionary = Net.server.pop.add_wild(kind, pos)
	a["pense"] = 1e9 if calme else 0.0
	return a


func _faune() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var pop = server.pop
	pop.faune = true
	if pop.actors.values().filter(func(a: Dictionary) -> bool: return Faune.is_wild(a["kind"])).is_empty():
		pop.populate_wild(server.graine)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Un coin de bois loin des murs de la vallée, d'où l'on voit à dix mètres devant soi (-z côté
	# route, +z côté montagne : on regarde vers le milieu du bois).
	var ici := Vector3.INF
	for essai in 60:
		var p := Faune.forest_spot(rng)
		if p == Vector3.INF or absf(p.z) > Forest.LIMIT_Z - 30.0 or absf(p.z) < Forest.VERGE + 15.0:
			continue
		var y := Forest.ground_y(p.x, p.z)
		var loin := p + Vector3(0.0, 0.0, -10.0)
		if Net.world.line_clear(Vector3(p.x, y + 1.6, p.z), Vector3(loin.x, Forest.ground_y(loin.x, loin.z) + 0.6, loin.z)) \
				and Net.world.line_clear(Vector3(p.x, y + 1.6, p.z), Vector3(p.x, y + 0.3, p.z - 1.0)):
			ici = p
			break
	_check("un coin de bois pour l'essai", ici != Vector3.INF)
	if ici == Vector3.INF:
		return
	_goto(Vector3(ici.x, Forest.ground_y(ici.x, ici.z) + 0.2, ici.z))
	await _wait(0.8)
	ici = _me().global_position
	var coin := ici
	var pdata: Dictionary = server.players[Net.my_name]
	server._skills(pdata)["xp"]["tir"] = 100000.0
	pdata["corps"]["panique"] = 0.0

	# Un chevreuil à vingt mètres : il lève la tête et détale.
	var vif := _bete_proche(false, "chevreuil", ici + Vector3(20.0, 0.0, 0.0))
	await _wait(1.0)
	_check("la bete a un corps pres du joueur", Net.world.actor_node(int(vif["id"])) != null)
	var t := 0.0
	while vif["mode"] != "flee" and t < 6.0:
		await _wait(0.2)
		t += 0.2
	_check("un chevreuil a vingt metres s'enfuit (%s)" % vif["mode"], vif["mode"] == "flee")
	_check("on l'entend detaler", _actor_events.has([int(vif["id"]), "fuit"]))
	var depart: Vector3 = vif["pos"]
	await _wait(2.0)
	_check("il s'eloigne du joueur", Vector2(vif["pos"].x - ici.x, vif["pos"].z - ici.z).length() > Vector2(depart.x - ici.x, depart.z - ici.z).length() + 2.0)
	pop.remove(int(vif["id"]))

	# Un chevreuil immobile à dix mètres et un lapin plus loin : le coup de fusil.
	var cible := _bete_proche(true, "chevreuil", ici + Vector3(0.0, 0.0, -10.0))
	var lapin := _bete_proche(true, "lapin", ici + Vector3(-18.0, 0.0, 6.0))
	_donner("fusil", {"charge": 2})
	_donner("cartouches")
	await _wait(0.3)
	await _prendre_en_main("fusil")
	await _wait(0.8)
	# La gerbe tremble avec la main : il arrive que tout passe à côté, et la bête détale sans
	# une égratignure. On en reprend alors une autre : c'est ce qui suit une touche qu'on vérifie.
	var pc: Vector3 = cible["pos"]
	var cid := int(cible["id"])
	for essai in 6:
		await _aim(Vector3(pc.x, Forest.ground_y(pc.x, pc.z) + 0.75, pc.z))
		await _tirer_net(1.2)
		if not pop.actors.has(cid) or float(cible["hp"]) < 45.0:
			break
		print("TEST (le coup est passe a cote : on recommence avec une autre bete)")
		pop.remove(cid)
		_arme_tenue()["etat"]["charge"] = 2
		cible = _bete_proche(true, "chevreuil", pc)
		cid = int(cible["id"])
		await _wait(0.3)
	# Touché sans être tué, il détale et saigne : il tombe plus loin, on suit sa trace. À peine
	# touché (un tiers de sa vie), il tient une quarantaine de secondes.
	var blesse: bool = pop.actors.has(cid)
	var t_tombe := 0.0
	while pop.actors.has(cid) and t_tombe < 60.0:
		await _wait(0.5)
		t_tombe += 0.5
	print("TEST (chevreuil %s, tombe en %.1f s)" % ["blesse puis tombe plus loin" if blesse else "abattu sur place", t_tombe])
	_check("le chevreuil abattu n'est plus une bete", not pop.actors.has(cid))
	_check("l'annonce de sa mort", _actor_events.has([cid, "meurt"]))
	var carcasse := _find("chevreuil")
	_check("il reste couche la ou il est tombe", carcasse >= 0 and (Net.world_items[carcasse]["pos"] as Vector3).distance_to(pc) < (90.0 if blesse else 1.5))
	_check("le coup de feu a fait fuir le lapin", float(lapin["pense"]) < 1e8)

	# Le dépecer : sans lame, non ; avec un couteau, six morceaux et du sang.
	if carcasse >= 0:
		var cp: Vector3 = Net.world_items[carcasse]["pos"]
		_goto(cp + Vector3(0.0, 0.2, 1.0))
		await _wait(0.5)
		Net.request_drop(int(_item("fusil")["uid"]))    # trop long pour une poche
		await _wait(0.3)
		_notices.clear()
		Net.request("use_placed", [carcasse])
		await _wait(0.5)
		_check("sans lame, on ne le depece pas", Net.world_items.has(carcasse) and _noticed("lame"))
		var au_sol := func() -> int:
			return Net.world_items.values().filter(func(d: Dictionary) -> bool: return d["type"] == "viande" and (d["pos"] as Vector3).distance_to(_me().global_position) < 4.0).size()
		var avant: int = _count("viande") + au_sol.call()
		_donner("couteau")
		await _wait(0.3)
		Net.request("use_placed", [carcasse])
		await _wait(0.4)
		_check("c'est long : la carcasse est encore la", server.autonomie.busy(1) and Net.world_items.has(carcasse))
		server.autonomie._taches[1]["reste"] = 0.3
		await _wait(1.0)
		_check("avec un couteau : six morceaux de viande (dans les poches ou a ses pieds)", _count("viande") + au_sol.call() - avant == Faune.VIANDE_CHEVREUIL)
		_check("la carcasse est partie", not Net.world_items.has(carcasse))

	# Retour au coin dégagé : là où le chevreuil est tombé, un tronc peut arrêter le couteau.
	_goto(coin + Vector3(0.0, 0.2, 0.0))
	await _wait(0.5)
	# Un corbeau à six mètres s'envole ; un rat dans les jambes se tue au couteau.
	ici = _me().global_position
	var corbeau := _bete_proche(false, "corbeau", ici + Vector3(6.0, 0.0, 0.0))
	t = 0.0
	while corbeau["mode"] != "fly" and t < 6.0:
		await _wait(0.2)
		t += 0.2
	_check("le corbeau s'envole quand on approche", corbeau["mode"] == "fly")
	await _wait(1.0)
	var nc: Node = Net.world.actor_node(int(corbeau["id"]))
	_check("on le voit en l'air", nc != null and float(nc._alt) > 0.5)
	pop.remove(int(corbeau["id"]))

	_check("le couteau en main", await _prendre_en_main("couteau"))
	var avant_rat := _find("rat")
	var rat := _bete_proche(true, "rat", ici + Vector3(0.0, 0.0, -1.0))
	var rid := int(rat["id"])
	await _wait(0.5)
	await _aim(Vector3(ici.x, Forest.ground_y(ici.x, ici.z - 1.0) + 0.05, ici.z - 1.0))
	for coup in 4:
		if pop.actors.has(rid):
			Net.request_attack()
			await _wait(0.8)
	_check("un rat dans les jambes se tue d'un coup", not pop.actors.has(rid))
	_check("il reste par terre, a ramasser", _find("rat") >= 0 and _find("rat") != avant_rat)

	# Ailleurs, loin des joueurs, la vallée reste peuplée.
	var compte := {}
	for id in pop.actors:
		var k: String = pop.actors[id]["kind"]
		if Faune.is_wild(k):
			compte[k] = int(compte.get(k, 0)) + 1
	_check("des chevreuils et des lapins dans la vallee (%s)" % str(compte), int(compte.get("chevreuil", 0)) >= 10 and int(compte.get("lapin", 0)) >= 10)

# --- Armes à feu ---

## Presse la détente et attend que l'arme soit prête pour le coup suivant.
func _tirer(attente := 0.75) -> void:
	Net.request_attack()
	await _wait(attente)


## Presse la détente pour un coup qui doit partir : une arme, même neuve et bien tenue,
## s'enraye de loin en loin (Firearms.jam_chance) ; si le sort en décide ici, on la dégage sans
## perdre de munition et l'on recommence. L'enrayement, lui, est vérifié à part.
func _tirer_net(attente := 0.75) -> void:
	for essai in 4:
		var etat: Dictionary = _arme_tenue().get("etat", {})
		var avait: bool = etat.get("enraye", false)
		Net.request_attack()
		await _wait(attente)
		if avait or not etat.get("enraye", false):
			return
		etat.erase("enraye")
		_events.erase("clic")
		print("TEST (enrayement tire au sort : on recommence le coup)")


## L'arme tenue, telle que l'hôte la connaît.
func _arme_tenue() -> Dictionary:
	return Grid.striking(Net.server.players[Net.my_name]["items"])


func _armes() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	# Où l'on en trouve : la caserne, le poste de police, de rares maisons.
	var ou := {}
	for key: int in server.stores:
		if key >= Layout.VEHICULES:
			continue
		for it: Dictionary in server.stores[key]:
			if Firearms.is_gun(it["type"]):
				var genre: String = Layout.building(key / 100)["kind"]
				ou[genre] = int(ou.get(genre, 0)) + 1
	var total := 0
	for genre: String in ou:
		total += int(ou[genre])
		_check("des armes seulement la ou on en garde (%s)" % genre, genre in ["police", "caserne", "maison"])
	_check("la caserne et le poste de police en ont, les maisons rarement (%s)" % str(ou), int(ou.get("caserne", 0)) >= 2 and int(ou.get("police", 0)) >= 1 and total < 40)
	_check("on n'en a pas en commencant", _item("pistolet").is_empty() and _item("fusil").is_empty())

	# Un pistolet, trois balles dedans, une boîte.
	_goto(Vector3((Layout.building(Layout.PLAYER_HOME)["c"] as Vector3).x, 0.2, 0.0))
	await _wait(0.3)
	var ici := _me().global_position
	_donner("pistolet", {"charge": 3})
	_donner("balles")
	await _wait(0.3)
	await _prendre_en_main("pistolet")
	_check("le pistolet est en main, et se voit", _slot("pistolet") == "main" and _me()._weapon == "pistolet")
	_check("son etiquette dit s'il est charge, sans chiffre a l'ecran d'etat", Items.label("pistolet", _item("pistolet")["etat"], Net.time) != Items.label("pistolet", {"charge": 0, "usure": 0.0}, Net.time))
	server._skills(pdata)["xp"]["tir"] = 100000.0
	pdata["corps"]["panique"] = 0.0
	# Une balle dans la tête, à cinq mètres.
	var cible := _mort_simple(ici + Vector3(5.0, 0.0, 0.0), 100.0)
	var loin := _mort_simple(ici + Vector3(-150.0, 0.0, 1.0), 100.0)
	await _wait(0.8)
	var n_cible: Node = Net.world.actor_node(int(cible["id"]))
	if n_cible != null:
		n_cible.set_physics_process(false)
	await _aim(ici + Vector3(5.0, 1.68, 0.0))
	_events.clear()
	_attaques = 0
	await _tirer_net()
	_check("le coup part", _events.has("tir") and _attaques == 1)
	_check("une balle de moins", int(_arme_tenue()["etat"]["charge"]) == 2)
	_check("une balle dans la tete couche le mort", cible["mode"] == "dead")
	await _wait(0.5)
	var n_loin: Node = Net.world.actor_node(int(loin["id"]))
	_check("a cent cinquante metres, un mort l'a entendu", (n_loin != null and n_loin._alert >= 1.0) or loin["mode"] == "chase" or loin.get("appel", false))
	if n_loin != null:
		n_loin.hurt(999.0, ici, 0.0, moi, "tete")
	else:
		server.pop.hurt_zombie(int(loin["id"]), 9999.0)
	_check("tirer apprend a tirer", float(server._skills(pdata)["xp"]["tir"]) > 100000.0)
	# Vider le chargeur : le clic.
	await _aim(ici + Vector3(5.0, 8.0, 0.0))
	await _tirer_net()
	await _tirer_net()
	_check("le chargeur est vide", int(_arme_tenue()["etat"]["charge"]) == 0)
	_events.clear()
	await _tirer()
	_check("a vide : un clic, pas de coup", _events.has("clic") and not _events.has("tir"))
	var assomme := _mort_simple(_me().global_position + Vector3(1.2, 0.0, 0.0), 100.0)
	await _wait(0.6)
	Net.world.actor_node(int(assomme["id"])).set_physics_process(false)
	await _aim((assomme["pos"] as Vector3) + Vector3(0, 1.2, 0))
	Net.request_attack()
	await _wait(0.4)
	_check("vide, elle sert de massue", float(assomme["hp"]) < 100.0 and not _events.has("tir"))
	Net.world.actor_node(int(assomme["id"])).hurt(9999.0, ici, 0.0, moi, "tete")
	# Recharger : le geste qui lance sert ici à recharger.
	_notices.clear()
	_me().throw_held()
	await _wait(0.3)
	_check("on ne jette pas son arme : on la recharge", _slot("pistolet") == "main" and _noticed("recharges"))
	_check("les balles se glissent une a une", int(_arme_tenue()["etat"]["charge"]) in [1, 2])
	_events.clear()
	Net.request_attack()
	await _wait(0.4)
	_check("pendant qu'on recharge, on ne tire pas", not _events.has("tir"))
	var garni := int(_arme_tenue()["etat"]["charge"])
	await _wait(2.5)
	_check("presser la detente a interrompu le geste", int(_arme_tenue()["etat"]["charge"]) == garni)
	_me().throw_held()
	await _jusqua(func() -> bool: return int(_arme_tenue()["etat"]["charge"]) == 8, 14.0)
	_check("le chargeur est plein, la boite entamee", int(_arme_tenue()["etat"]["charge"]) == 8 and Items.quantity("balles", _item("balles")["etat"]) == 4)
	await _wait(2.0)
	await _tirer_net()
	_check("apres, si", _events.has("tir") and int(_arme_tenue()["etat"]["charge"]) == 7)
	_me().throw_held()
	await _wait(2.2)
	_check("on complete avec ce qui reste dans la boite", int(_arme_tenue()["etat"]["charge"]) == 8 and Items.quantity("balles", _item("balles").get("etat", {"q": 0})) == 3)
	# L'enrayement.
	_arme_tenue()["etat"]["enraye"] = true
	server._send_status(moi)
	await _wait(0.3)
	_check("enrayee : son etiquette le dit", Items.label("pistolet", _item("pistolet")["etat"], Net.time).contains("enray"))
	_events.clear()
	await _tirer()
	_check("enrayee : le coup ne part pas", not _events.has("tir") and _events.has("clic") and int(_arme_tenue()["etat"]["charge"]) == 8)
	_notices.clear()
	_me().throw_held()
	await _wait(0.4)
	_check("le meme geste la degage, et la munition coincee est perdue", not _arme_tenue()["etat"].has("enraye") and int(_arme_tenue()["etat"]["charge"]) == 7 and _noticed("dégages"))
	await _wait(2.2)
	_events.clear()
	await _tirer_net()
	_check("elle tire de nouveau", _events.has("tir"))

	# La main qui tremble : calme et exercé, on touche à quinze mètres ; novice et affolé, guère.
	# Un mort neuf à chaque coup : celui qu'une balle jette à terre ne se vise plus debout.
	var calme := 0
	var affole := 0
	for serie in 2:
		for i in 8:
			var mannequin := _mort_simple(ici + Vector3(15.0, 0.0, 0.0), 100000.0)
			var n_man: Node = null
			var attente := 0.0
			while n_man == null and attente < 3.0:
				await _wait(0.1)
				attente += 0.1
				n_man = Net.world.actor_node(int(mannequin["id"]))
			if n_man != null:
				n_man.set_physics_process(false)
			_arme_tenue()["etat"]["charge"] = 8
			_arme_tenue()["etat"].erase("enraye")
			_arme_tenue()["etat"]["usure"] = 0.0
			server._skills(pdata)["xp"]["tir"] = 100000.0 if serie == 0 else 0.0
			pdata["corps"]["panique"] = 0.0 if serie == 0 else 100.0
			pdata["corps"]["fatigue"] = 0.0 if serie == 0 else 100.0
			await _aim(ici + Vector3(15.0, 1.1, 0.0))
			await _wait(0.3)    # le temps que l'hôte connaisse la visée
			var hp := float(mannequin["hp"])
			await _tirer(0.6)
			if float(mannequin["hp"]) < hp or mannequin["mode"] in ["dead", "down"]:
				if serie == 0:
					calme += 1
				else:
					affole += 1
			server.pop.actors.erase(int(mannequin["id"]))    # le monde retire son corps de lui-même
			await _wait(0.4)
	_check("a quinze metres : %d touches sur 8 pour une main calme et exercee, %d pour un novice affole" % [calme, affole], calme >= 4 and affole <= 3 and calme > affole)
	pdata["corps"]["panique"] = 0.0
	pdata["corps"]["fatigue"] = 0.0
	server._skills(pdata)["xp"]["tir"] = 100000.0

	# Le fusil de chasse : deux coups, terrible de près, une cartouche à la fois.
	await _ranger("pistolet")
	_donner("fusil", {"charge": 2})
	_donner("cartouches")
	await _wait(0.3)
	await _prendre_en_main("fusil")
	_check("le fusil se tient a deux mains", _slot("fusil") == "main" and Grid.both_hands_taken(Net.inventory) or _arme_tenue().get("type", "") == "fusil")
	var gros := _mort_simple(ici + Vector3(4.0, 0.0, 0.0), 150.0)
	await _wait(0.8)
	var n_gros: Node = Net.world.actor_node(int(gros["id"]))
	if n_gros != null:
		n_gros.set_physics_process(false)
	await _aim(ici + Vector3(4.0, 1.15, 0.0))
	_events.clear()
	await _tirer_net(1.0)
	_check("a quatre metres, la gerbe couche un mort solide (%s, %.0f)" % [gros["mode"], float(gros["hp"])], _events.has("tir") and (gros["mode"] in ["dead", "down"] or float(gros["hp"]) < 60.0))
	_check("une cartouche de moins", int(_arme_tenue()["etat"]["charge"]) == 1)
	if n_gros != null and not n_gros.is_dead():
		n_gros.set_physics_process(true)
		n_gros.hurt(9999.0, ici, 0.0, moi, "tete")
	await _aim(ici + Vector3(4.0, 8.0, 0.0))
	await _tirer_net(1.0)
	_events.clear()
	await _tirer(1.0)
	_check("deux coups, pas trois", int(_arme_tenue()["etat"]["charge"]) == 0 and _events.has("clic") and not _events.has("tir"))
	_me().throw_held()
	await _jusqua(func() -> bool: return int(_arme_tenue()["etat"]["charge"]) == 2, 8.0)
	_check("deux cartouches glissees dans le fusil", int(_arme_tenue()["etat"]["charge"]) == 2 and Items.quantity("cartouches", _item("cartouches")["etat"]) == int(Items.TYPES["cartouches"]["q"]) - 2)
	_check("les balles du pistolet ne vont pas dans le fusil", Items.quantity("balles", _item("balles")["etat"]) == 3)
	server.save()
	await _wait(0.3)


# --- Ce qui se croise entre deux systèmes ---

## Une maison contre laquelle lancer une voiture, d'une place d'où rien ne gêne l'élan :
## {mur (le bâtiment), elan (où poser la voiture), vers (direction du mur)}, ou {}.
func _mur_devant() -> Dictionary:
	for b: Dictionary in Layout.buildings():
		if b["kind"] != "maison" or int(b["id"]) == Layout.PLAYER_HOME or b["zone"] != Layout.building(Layout.PLAYER_HOME)["zone"]:
			continue
		var bc: Vector3 = b["c"]
		for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var demi: float = (float(b["w"]) if d.x != 0.0 else float(b["d"])) / 2.0
			var place := Vector3(bc.x, 0.0, bc.z) + d * (demi + 13.0)
			var travers := d.cross(Vector3.UP)
			var libre := true
			for ecart: float in [-1.1, 0.0, 1.1]:
				for haut: float in [0.35, 1.0]:
					var a := place + travers * ecart + Vector3(0, haut, 0)
					if not Net.world.line_clear(a + d * 2.3, a - d * 12.0) or Net.world.line_clear(a, a - d * 15.0):
						libre = false
			if libre:
				return {"mur": b, "elan": place, "vers": -d}
	return {}


## Les croisements que les scénarios d'un seul système ne voient pas : presser la détente en
## dormant, défoncer une porte à la fois fermée à clé et barricadée, ramasser un groupe
## électrogène qui tourne, sauvegarder pendant qu'un objet lancé vole encore, siphonner une
## voiture qui s'en va, sauvegarder assis dans une voiture, et le choc qui tue le conducteur
## à côté d'un passager.
func _interactions() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	var home := Layout.building(Layout.PLAYER_HOME)
	_goto(Vector3((home["c"] as Vector3).x, 0.2, 0.0))
	await _wait(0.3)

	# Endormi, on ne tire pas.
	_donner("pistolet", {"charge": 3})
	await _wait(0.3)
	await _prendre_en_main("pistolet")
	pdata["dort"] = true
	_events.clear()
	Net.request_attack()
	await _wait(0.5)
	_check("endormi, on ne presse pas la detente", not _events.has("tir") and int(_arme_tenue()["etat"]["charge"]) == 3)
	pdata["dort"] = false
	server._send_status(moi)
	_check("le pistolet range", await _ranger("pistolet"))

	# Une porte fermée à clé ET barricadée : les coups font d'abord sauter les planches.
	var voisine := -1
	for b: Dictionary in Layout.buildings():
		if b["kind"] == "maison" and int(b["id"]) != Layout.PLAYER_HOME and b["zone"] == home["zone"]:
			voisine = int(b["id"])
			break
	var porte: Dictionary = server.doors[voisine]
	porte.merge({"open": false, "verrou": true, "planches": 2, "arrache": 2, "hp": server.DOOR_HP}, true)
	server._hit_door(moi, pdata, voisine, {"degats": 30.0})
	_check("porte fermee a cle et barricadee : le premier coup ne touche pas au battant", float(porte["hp"]) == server.DOOR_HP and not porte["open"])
	for i in 60:
		if int(porte["planches"]) < 2:
			break
		server._hit_door(moi, pdata, voisine, {"degats": 30.0})
	_check("une planche saute sous les coups ; ses clous deja arraches ne comptent pas pour la suivante", int(porte["planches"]) == 1 and int(porte.get("arrache", 0)) == 0 and float(porte["hp"]) == server.DOOR_HP)
	for i in 60:
		if int(porte["planches"]) == 0:
			break
		server._hit_door(moi, pdata, voisine, {"degats": 30.0})
	server._hit_door(moi, pdata, voisine, {"degats": 30.0})
	_check("les planches tombees, c'est la porte qui encaisse", int(porte["planches"]) == 0 and float(porte["hp"]) < server.DOOR_HP)
	porte.merge({"hp": server.DOOR_HP}, true)
	porte.erase("verrou")
	Net.broadcast_door(voisine, porte)
	pdata["corps"]["plaies"] = []
	pdata["hp"] = 100.0

	# Un groupe électrogène qui tourne, ramassé : il cale, et la maison n'a plus son courant.
	var seuil := Layout.doorstep(home, 2.0)
	var etat_groupe: Dictionary = Power.repair(Items.new_state("groupe", server.time))
	etat_groupe["q"] = 2.0
	etat_groupe["marche"] = true
	var gid: int = server.next_id
	server.next_id += 1
	server._add_world_item(gid, "groupe", Vector3(seuil.x, float(Items.TYPES["groupe"]["taille"].y) / 2.0, seuil.z), etat_groupe)
	server.autonomie._survey()
	_check("le groupe pose devant la maison l'alimente", (server.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME))
	_goto(Vector3(seuil.x + 0.9, 0.2, seuil.z))
	await _wait(0.4)
	Net.request_pickup(gid)
	await _wait(0.5)
	var porte_groupe := _item("groupe")
	_check("on l'emporte", not porte_groupe.is_empty() and not server.items.has(gid))
	_check("ramasse en marche, il a cale", not porte_groupe.is_empty() and not porte_groupe["etat"].get("marche", false))
	_check("la maison n'a plus son courant", not (server.flags.get("alimentes", []) as Array).has(Layout.PLAYER_HOME))
	if not porte_groupe.is_empty():
		Net.request_drop(int(porte_groupe["uid"]))
		await _wait(0.4)

	# Un objet lancé vole encore quand la partie se sauvegarde : il n'est pas perdu.
	_donner("conserve")
	await _wait(0.3)
	await _prendre_en_main("conserve")
	var lance := int(_item("conserve").get("uid", -1))
	await _aim(_me().global_position + Vector3(0.0, 4.0, 8.0))
	await _wait(0.3)
	Net.request("throw_item", [lance])
	await get_tree().physics_frame
	_check("lance : il n'est plus en main, pas encore pose", server._find(pdata["items"], lance).is_empty() and not server.items.has(lance))
	_check("la sauvegarde le retient pendant qu'il vole", (server._items_to_save() as Dictionary).has(lance) and not server.items.has(lance))
	server.save()
	_check("retombe, il est pose", await _jusqua(func() -> bool: return server.items.has(lance), 8.0))

	await _interactions_etats(home)

	# La voiture : une ouverte, la rue libre devant.
	var key := _voiture_libre(false)
	_check("une voiture ouverte, la rue libre devant elle", key >= 0)
	if key < 0:
		return
	var f: Dictionary = Layout.vehicles()[key]
	var depart: Vector3 = f["pos"]
	var car: Dictionary = server._car(key)
	car["etat"] = 1.0
	car["batterie"] = 1.0
	car["fils"] = true
	server.autonomie.reservoirs[str(key)] = 3.0
	_goto(_contre(f))
	await _wait(0.4)

	# Le siphon : la voiture s'en va pendant que le tuyau est amorcé. Rien ne coule de loin.
	_donner("tuyau")
	_donner("bidon")
	await _wait(0.3)
	_notices.clear()
	Net.request_use(int(_item("tuyau")["uid"]))
	await _wait(0.3)
	_check("le tuyau est amorce", server.autonomie.busy(moi))
	car["pos"] = depart + Vehicles.forward(float(car["yaw"])) * 30.0
	server._car_changed(key)
	await _wait(Provisions.SIPHON_SECONDES + 0.8)
	_check("la voiture partie, rien n'est venu dans le bidon", server.car_fuel(key) == 3.0 and _item("essence").is_empty() and not _item("bidon").is_empty() and _noticed("désamorce"))
	car["pos"] = depart
	server._car_changed(key)
	await _wait(0.3)
	# Le tuyau lâché pendant qu'il coule : plus rien ne se fait tout seul.
	_notices.clear()
	Net.request_use(int(_item("tuyau")["uid"]))
	await _wait(0.3)
	var amorce: bool = server.autonomie.busy(moi)
	Net.request_drop(int(_item("tuyau")["uid"]))
	await _wait(0.5)
	_check("le tuyau lache, le siphon s'arrete", amorce and not server.autonomie.busy(moi) and _noticed("Sans le tuyau"))
	await _wait(Provisions.SIPHON_SECONDES * 0.2)
	_check("et rien n'est venu dans le bidon", server.car_fuel(key) == 3.0 and _item("essence").is_empty())

	# Assis au moment où la partie se sauvegarde (ou quand on la quitte) : la place retenue est
	# à côté de la portière, pas dans la carrosserie.
	Net.request("car_enter", [key])
	await _wait(0.6)
	_check("on est au volant", int(Net.seat_of(moi).get("siege", -1)) == 0)
	server.save()
	var retenue: Vector3 = pdata["pos"]
	_check("assis : la sauvegarde retient une place a cote de la portiere (%.1f m de la carrosserie)" % Vehicles.distance(car, retenue), not Vehicles.covers(car, retenue, 0.15) and Vehicles.distance(car, retenue) < 1.5)
	# Assis sous une fenêtre, on ne l'enjambe pas sans descendre.
	var fen: Dictionary = Windows.near(car["pos"], 400.0)[0] if not Windows.near(car["pos"], 400.0).is_empty() else {}
	if not fen.is_empty():
		var etat_fen: Dictionary = server._window_state(int(fen["id"]))
		var etait: String = etat_fen["etat"]
		etat_fen["etat"] = "ouverte"
		var vraie: Vector3 = Net.states[moi]["pos"]
		_climbs = 0
		Net.states[moi]["pos"] = Windows.landing(fen, 1.0)
		server.climb_window(moi, int(fen["id"]))
		Net.states[moi]["pos"] = vraie
		etat_fen["etat"] = etait
		await _wait(0.3)
		_check("assis, on n'enjambe pas une fenetre", _climbs == 0 and int(Net.seat_of(moi).get("siege", -1)) == 0)
	await _interactions_assis(key, car)

	# Un passager monte. Le choc contre un mur tue le conducteur : le passager est blessé lui
	# aussi, le mort quitte son siège, la voiture s'arrête, son corps reste là.
	var fantome := 77
	Net.players[fantome] = {"name": "Passager", "weapon": "", "dead": false, "vu": {}}
	var fdata: Dictionary = server.player_data("Passager")
	Net.states[fantome] = {"pos": Vehicles.exit_pos(car, 1), "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
	server.car_enter(fantome, key)
	_check("un passager est monte a cote", Vehicles.seat_of(car, fantome) == 1 and int(server.look_of(fantome, fdata).get("voiture", -1)) == key)
	var ou := _mur_devant()
	_check("une maison devant laquelle prendre de l'elan", not ou.is_empty())
	if ou.is_empty():
		return
	var vers: Vector3 = ou["vers"]
	car["pos"] = Vector3((ou["elan"] as Vector3).x, Vehicles.HAUT / 2.0, (ou["elan"] as Vector3).z)
	car["yaw"] = atan2(-vers.x, -vers.z)
	car["v"] = 0.0
	car["marche"] = true
	server._car_changed(key)
	await _wait(0.3)
	pdata["hp"] = 1.0
	fdata["hp"] = 100.0
	_events.clear()
	var t := 0.0
	Input.action_press("avancer")
	while t < 6.0 and not _events.has("choc"):
		await _wait(0.05)
		t += 0.05
	Input.action_release("avancer")
	await _wait(0.5)
	_check("le choc tue le conducteur", _events.has("choc") and Net.players[moi]["dead"] and float(pdata["hp"]) <= 0.0)
	_check("le passager est blesse lui aussi (%.0f)" % float(fdata["hp"]), float(fdata["hp"]) < 100.0 and float(fdata["hp"]) > 0.0)
	_check("le mort a quitte son siege, le passager y est toujours", Vehicles.seat_of(car, moi) < 0 and Net.seat_of(moi).is_empty() and Vehicles.seat_of(car, fantome) == 1 and not server.look_of(moi, pdata).has("voiture"))
	var depouille := -1
	for id in server.pop.actors:
		var a: Dictionary = server.pop.actors[id]
		if a.get("joueur", false) and a.get("nom", "") == Net.my_name:
			depouille = int(id)
	_check("son corps est reste, avec ce qu'il avait en poche", depouille >= 0 and server.stores.has(Layout.CORPS + depouille)
		and (server.stores.get(Layout.CORPS + depouille, []) as Array).any(func(e: Dictionary) -> bool: return e["type"] == "pistolet"))
	if depouille >= 0:
		var gisant: Vector3 = server.pop.actors[depouille]["pos"]
		_check("mort au volant, son corps est tombe a cote de la portiere, pas dans la carrosserie (%.1f m)" % Vehicles.distance(car, gisant),
			not Vehicles.covers(car, gisant) and Vehicles.distance(car, gisant) < 2.0)
	# Mort : plus aucune demande ne passe, et l'écran dit de quoi, même sans l'annonce (revenu déjà mort).
	var tenait: int = (pdata["items"] as Array).size()
	Net.request("car_enter", [key])
	await _wait(0.3)
	_check("mort, on ne remonte pas en voiture", Net.seat_of(moi).is_empty() and (pdata["items"] as Array).size() == tenait)
	Net.world.hud._death_cause.text = ""
	server._send_status(moi)
	await _wait(0.3)
	_check("revenu deja mort : l'ecran dit de quoi, et plus rien de son corps", Net.world.hud._death_cause.text != "" and Net.world.hud._state.text == "" and Net.world.hud._death.visible)
	# Ce qu'on retenait du passager pour un instant s'oublie quand il quitte la partie.
	server._last_attack[fantome] = 1.0
	server.manutention._lancers[fantome] = 1
	server._recharges[fantome] = 1
	server._ouvrage[fantome] = 1
	server.manutention._trop_lourd[fantome] = 1
	await _wait(2.5)
	_check("sans personne au volant, la voiture s'arrete", absf(float(car["v"])) < 0.05)
	server.car_leave(fantome)
	_check("le passager descend a cote", Vehicles.seat_of(car, fantome) < 0 and not Vehicles.covers(car, Net.states[fantome]["pos"]))
	server.player_left(fantome)
	_check("parti, plus rien ne traine de lui chez l'hote", not server._last_attack.has(fantome) and not server.manutention._lancers.has(fantome) and not server._recharges.has(fantome)
		and not server._ouvrage.has(fantome) and not server.manutention._trop_lourd.has(fantome))
	Net.players.erase(fantome)
	Net.states.erase(fantome)
	Net.broadcast_players()
	Net.request_respawn()
	await _wait(0.8)
	_check("on revient, les mains vides, hors de la voiture", not Net.players[moi]["dead"] and Net.health == 100 and Net.inventory.is_empty() and Net.seat_of(moi).is_empty()
		and not Vehicles.covers(car, _me().global_position, 1.0))
	server.save()
	await _wait(0.3)


## Seconde passe : ce que l'hôte refusait mal (à travers un mur, endormi, meuble brisé, boîte
## de clous trop pleine, contenant vidé sans place où le mettre).
func _interactions_etats(home: Dictionary) -> void:
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]

	# Un contenant vidé qui ne tient plus nulle part (torche consumée devenue bâton, les deux
	# mains prises) tombe aux pieds : il ne disparaît pas.
	var vrai: Array = pdata["items"]
	var torche: Dictionary = server._new_entry("torche", {"q": 1})
	torche.merge({"slot": "poche", "dans": Grid.PANTALON, "poche": 0, "x": 0, "y": 0, "rot": false}, true)
	var m1: Dictionary = server._new_entry("marteau", {})
	m1["slot"] = "main"
	var m2: Dictionary = server._new_entry("couteau", {})
	m2["slot"] = "main2"
	var faux := [torche, m1, m2]
	pdata["items"] = faux
	server._consume(faux, torche)
	_check("torche consumee, ni poche ni main pour le baton : il tombe par terre", not faux.has(torche) and server.items.has(int(torche["uid"]))
		and server.items.get(int(torche["uid"]), {}).get("type", "") == "baton")
	_check("... aux pieds du joueur", server.items.has(int(torche["uid"])) and (server.items[int(torche["uid"])]["pos"] as Vector3).distance_to(_me().global_position) < 2.5)
	pdata["items"] = vrai
	server._send_status(moi)

	# À travers un mur, la main ne passe pas.
	var centre: Vector3 = home["c"]
	var dedans := Vector3.INF
	var dehors := Vector3.INF
	for dir: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var d := 0.5
		while d < 30.0 and Layout.inside(home, Vector3(centre.x, 0.0, centre.z) + dir * d):
			d += 0.1
		var a := Vector3(centre.x, 0.2, centre.z) + dir * (d - 1.0)
		var b := Vector3(centre.x, 0.0, centre.z) + dir * (d + 0.8)
		if d < 30.0 and Layout.building_at(b).is_empty() and not Net.world.line_clear(a + Vector3(0, 1.5, 0), b + Vector3(0, 0.15, 0), true) \
				and Net.world.line_clear(b + Vector3(0, 1.5, 0) + dir * 1.0, b + Vector3(0, 0.15, 0), true):
			dedans = a
			dehors = b
			break
	_check("un mur de la maison, avec de la place des deux cotes", dedans != Vector3.INF)
	if dedans != Vector3.INF:
		var pomme: int = server.next_id
		server.next_id += 1
		server._add_world_item(pomme, "pomme", dehors + Vector3(0, 0.05, 0), Items.new_state("pomme", server.time))
		_goto(dedans)
		await _wait(0.4)
		var ecart: float = (Net.states[moi]["pos"] as Vector3).distance_to(server.items[pomme]["pos"])
		Net.request_pickup(pomme)
		await _wait(0.4)
		_check("a %.1f m mais derriere le mur : on ne ramasse pas" % ecart, ecart < server.PICKUP_RANGE and server.items.has(pomme))
		_goto(dehors + (dehors - dedans).normalized() * 1.0)
		await _wait(0.4)
		# Endormi, on ne ramasse rien non plus (aucune demande ne passe, sauf se réveiller).
		pdata["dort"] = true
		Net.request_pickup(pomme)
		await _wait(0.3)
		_check("endormi, on ne ramasse pas", server.items.has(pomme))
		Net.request("drop_item", [int(_item("pistolet").get("uid", -1))])
		await _wait(0.3)
		_check("endormi, on ne pose rien", not _item("pistolet").is_empty())
		pdata["dort"] = false
		server._send_status(moi)
		Net.request_pickup(pomme)
		await _wait(0.4)
		_check("du bon cote du mur, eveille : on la ramasse", not server.items.has(pomme) and not _item("pomme").is_empty())

	# Une boîte de clous pleine ne déborde pas quand on en arrache d'autres.
	var seuil := Layout.doorstep(home, -0.9)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.4)
	var porte: Dictionary = server.doors[Layout.PLAYER_HOME]
	var avant_porte := porte.duplicate(true)
	porte.merge({"open": false, "planches": 3, "arrache": 0}, true)
	var compte := func() -> int:
		var n := 0
		for it: Dictionary in pdata["items"]:
			n += Items.quantity("clous", it["etat"]) if it["type"] == "clous" else 0
		for id in server.items:
			n += Items.quantity("clous", server.items[id].get("etat", {})) if server.items[id]["type"] == "clous" else 0
		return n
	_donner("clous")
	_donner("marteau")
	await _wait(0.3)
	await _prendre_en_main("marteau")
	var clous_avant: int = compte.call()
	for i in 9:
		server._ouvrage.erase(moi)
		server.unboard(moi, "porte", Layout.PLAYER_HOME)
	await _wait(0.3)
	var trop := false
	for it: Dictionary in pdata["items"]:
		trop = trop or (it["type"] == "clous" and Items.quantity("clous", it["etat"]) > int(Items.TYPES["clous"]["q"]))
	_check("neuf clous arraches, boite deja pleine : aucune boite ne deborde (%d clous de plus)" % (int(compte.call()) - clous_avant),
		int(porte["planches"]) == 0 and not trop and int(compte.call()) > clous_avant)
	porte.clear()
	porte.merge(avant_porte)
	Net.broadcast_door(Layout.PLAYER_HOME, porte)

	# Un meuble brisé par les morts : ce qu'il contenait est par terre, il ne s'ouvre plus.
	var cle := -1
	for k: int in server.stores:
		if k < Layout.CORPS and (server.stores[k] as Array).size() >= 2 and not Layout.furniture_at(k).is_empty() \
				and int((Layout.furniture_at(k)["b"] as Dictionary).get("id", -1)) == Layout.PLAYER_HOME:
			cle = k
			break
	_check("un meuble plein dans la maison", cle >= 0)
	if cle >= 0:
		var uids := []
		for e: Dictionary in server.stores[cle]:
			uids.append(int(e["uid"]))
		server._move_furniture(cle, Vector3(0.01, 0.0, 0.0))
		_check("le meuble a sa fiche", server.meubles.has(cle))
		if server.meubles.has(cle):
			server.meubles[cle]["tenue"] = 0.01
			var cede := false
			for i in 400:
				if server.shove_furniture(cle, Vector3(1, 0, 0), 8):
					cede = true
					break
			_check("pousse contre le mur par les morts, il cede", cede and server.meubles[cle].get("casse", false))
			var par_terre := true
			for uid: int in uids:
				par_terre = par_terre and server.items.has(uid)
			_check("ce qu'il contenait (%d objets) est par terre, rien n'y reste enferme" % uids.size(), par_terre and (server.stores[cle] as Array).is_empty())
			var f: Dictionary = Net.furniture_now(cle)["f"]
			_goto(_contre(f))
			await _wait(0.4)
			_notices.clear()
			Net.request("open_store", [cle])
			await _wait(0.4)
			_check("en morceaux, il ne s'ouvre plus", not server._sessions.has(moi) and _noticed("morceaux"))
	for type: String in ["marteau", "clous"]:
		while not _item(type).is_empty():
			Net.request_drop(int(_item(type)["uid"]))
			await _wait(0.3)


## Seconde passe : assis dans une voiture. Ce qui demande d'être debout dehors est refusé ; un
## coup de poing ne part pas ; les morts s'en prennent aux vitres, puis à ceux qui sont dedans.
func _interactions_assis(key: int, car: Dictionary) -> void:
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server.players[Net.my_name]
	var pomme: int = server.next_id
	server.next_id += 1
	server._add_world_item(pomme, "pomme", Vehicles.exit_pos(car, 0) + Vector3(0, 0.05, 0), Items.new_state("pomme", server.time))
	Net.request_pickup(pomme)
	await _wait(0.4)
	_check("assis, on ne ramasse pas ce qui est par terre dehors", server.items.has(pomme))
	# L'établi refusé répond quand même : sinon il n'accepterait plus aucun geste ensuite.
	Net.world.hud.inventory._sent = true
	Net.request("craft", [[], "tourner"])
	await _wait(0.3)
	_check("assis, l'etabli est refuse, et le dit", not Net.world.hud.inventory._sent)
	server.items.erase(pomme)
	Net.broadcast_item_removed(pomme)
	# Frapper du poing, assis : l'hôte le refuse ; ni geste ni souffle perdu.
	while not _arme_tenue().is_empty():
		Net.request_drop(int(_arme_tenue()["uid"]))
		await _wait(0.3)
	_me().stamina = 100.0
	_me()._next_attack = 0.0
	_me()._try_attack()
	await _wait(0.5)
	_check("assis, le coup de poing ne part pas et ne coute pas de souffle", _me().stamina >= 99.0)
	# Un mort contre la portière : les vitres d'abord, puis celui qui est au volant.
	pdata["hp"] = 100.0
	pdata["corps"]["plaies"] = []
	server._send_status(moi)
	var z: Dictionary = server.pop.spawn_zombie(Vehicles.exit_pos(car, 1) + (Vehicles.exit_pos(car, 1) - (car["pos"] as Vector3)).normalized() * 1.5, 0.0)
	var t := 0.0
	while t < 30.0 and float(car.get("vitres", Vehicles.VITRES)) >= Vehicles.VITRES:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 15 == 5:
			server.noise(car["pos"], 20.0)
	_check("le mort cogne aux vitres (%.0f s), sans toucher encore celui qui est dedans" % t, float(car.get("vitres", Vehicles.VITRES)) < Vehicles.VITRES and float(pdata["hp"]) == 100.0)
	t = 0.0
	while t < 30.0 and float(car.get("vitres", Vehicles.VITRES)) > 0.0:
		await _wait(0.2)
		t += 0.2
	_check("les vitres cedent (%.0f s de plus), et il n'a toujours rien" % t, float(car.get("vitres", 1.0)) <= 0.0 and float(pdata["hp"]) == 100.0)
	t = 0.0
	while t < 30.0 and float(pdata["hp"]) >= 100.0 and (pdata["corps"]["plaies"] as Array).is_empty():
		await _wait(0.2)
		t += 0.2
	_check("vitres brisees, le mort atteint celui qui est assis (%.0f s de plus)" % t, float(pdata["hp"]) < 100.0 or not (pdata["corps"]["plaies"] as Array).is_empty())
	_check("... sans qu'il ait quitte son siege", int(Net.seat_of(moi).get("siege", -1)) == 0)
	server.pop.actors.erase(int(z["id"]))
	await _wait(0.5)
	pdata["hp"] = 100.0
	pdata["corps"]["plaies"] = []
	server._send_status(moi)
	await _wait(0.3)


# --- Planches-contact des formes (scripts/autotest_vues.gd) ---

var _vues_outil: RefCounted

func _vues() -> RefCounted:
	if _vues_outil == null:
		_vues_outil = (load("res://scripts/autotest_vues.gd") as Script).new()
		_vues_outil.test = self
	return _vues_outil


# --- Les survivants ---

const Survivors := preload("res://scripts/sim/survivors.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
const Quotidien := preload("res://scripts/sim/quotidien.gd")
const Gens := preload("res://scripts/sim/gens.gd")
const Lights := preload("res://scripts/sim/lights.gd")
const Timeline := preload("res://scripts/sim/timeline.gd")

## Les maisons du scénario « survivants », toujours les mêmes (la suite les retrouve).
const SV_ALINE := 1     # serviable, seule
const SV_BRUNO := 3     # méfiant, avec Chloé (apeurée)
const SV_DENIS := 2     # apeuré, seul depuis longtemps : il ira chez Fanny
const SV_FANNY := 5     # serviable
const SV_EMILE := 0     # à bout : il meurt


func _sv_habitant(nom: String, temp: String, maison: int, rang: int, plus := {}) -> Dictionary:
	var server: Node = Net.server
	var a: Dictionary = server.pop._new_actor("civil", Layout.standing_spot(Layout.building(maison), rang))
	a.merge({"nom": nom, "home": maison, "etat": "cache", "mode": "hide", "caractere": "casanier", "temp": temp, "faim": 90.0, "soif": 90.0}, true)
	a.merge(plus, true)
	return a


func _sv_nomme(nom: String) -> Dictionary:
	for id in Net.server.pop.actors:
		if Net.server.pop.actors[id].get("nom", "") == nom:
			return Net.server.pop.actors[id]
	return {}


## Vide les meubles d'une maison, puis y range ceci.
func _sv_a_mes_pieds() -> Vector3:
	return _me().global_position + Vector3(0.3, 0.05, 0.0)


func _sv_garnir(maison: int, types: Array) -> void:
	var server: Node = Net.server
	for key: int in server._store_keys(maison):
		server.stores[key] = []
	var cles: Array = server.habitants._home_keys(maison)
	for type: String in types:
		for key: int in cles:
			if server._stow(key, type):
				break


func _sv_compte(maison: int, type: String) -> int:
	var n := 0
	for key: int in Net.server._store_keys(maison):
		for e: Dictionary in Net.server.stores[key]:
			if e["type"] == type:
				n += 1
	return n


func _sv_parts(maison: int) -> int:
	var objets := []
	for key: int in Net.server._store_keys(maison):
		objets.append_array(Net.server.stores[key])
	var s := Survivors.stock(objets, Net.server.time)
	return int(s["manger"]) + int(s["boire"])


## Vrai si ce personnage vient de dire une phrase de cette catégorie (depuis le rang "depuis" des messages).
func _sv_dit(nom: String, categorie: String, depuis := 0) -> bool:
	var listes: Array = (Survivors.PHRASES[categorie] as Dictionary).values() if Survivors.PHRASES[categorie] is Dictionary else [Survivors.PHRASES[categorie]]
	for i in range(depuis, _notices.size()):
		var n: String = _notices[i]
		if not n.begins_with(nom + " : « "):
			continue
		var phrase := n.trim_prefix(nom + " : « ").trim_suffix(" »")
		for liste: Array in listes:
			if liste.has(phrase):
				return true
	return false


func _sv_parle(nom: String, depuis := 0) -> bool:
	for i in range(depuis, _notices.size()):
		if (_notices[i] as String).begins_with(nom + " : « "):
			return true
	return false


## Vrai si ce qu'un habitant vient de dire est vrai dans le monde.
func _sv_vrai(info: Dictionary) -> bool:
	var server: Node = Net.server
	match info.get("type", ""):
		"cle", "arme":
			for e: Dictionary in server.stores.get(int(info["meuble_cle"]), []):
				if int(e["uid"]) == int(info["uid"]):
					return Layout.store_at(int(info["meuble_cle"]))["b"]["id"] == int(info["batiment"])
			return false
		"commerce":
			return Layout.is_shop(Layout.building(int(info["batiment"]))) and _sv_parts(int(info["batiment"])) >= 5
		"voiture":
			return Layout.vehicles().has(int(info["voiture"])) and server.autonomie.fuel(str(int(info["voiture"]))) > 0.0
		"remede":
			return Survivors.REMEDE.has(info["lieu_cle"]) and not Layout.nearest_building(info["lieu_cle"], Vector3.ZERO).is_empty()
	return false


func _survivants() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var pop: RefCounted = server.pop
	var moi: String = Net.my_name
	# Après la chute, un matin, à neuf heures.
	var t0: float = Timeline.times(server.normal_hours)["survie"] + Clock.HOUR
	server.time = t0 + fmod(9.0 - Clock.hour(t0) + 24.0, 24.0) * Clock.HOUR
	server.meteo = "couvert"
	server._meteo_dans = 1.0e9
	pop._arrival = 1.0e12    # personne n'arrive par la route pendant l'essai
	await _wait(0.3)
	_check("apres la chute : plus d'eau au robinet", server.phase == "survie" and not server.flags["eau"])
	# Les gens. Fanny d'abord : c'est chez elle que Denis ira.
	# ("outille" : ce que chaque maison a pour clouer est fixé par l'essai, pas tiré au sort.)
	var fanny := _sv_habitant("Test Fanny", "serviable", SV_FANNY, 0, {"outille": true})
	var aline := _sv_habitant("Test Aline", "serviable", SV_ALINE, 0, {"faim": 30.0, "soif": 30.0, "outille": true})
	var bruno := _sv_habitant("Test Bruno", "mefiant", SV_BRUNO, 0, {"faim": 30.0, "outille": true})
	var chloe := _sv_habitant("Test Chloe", "apeure", SV_BRUNO, 1, {"outille": true})
	var denis := _sv_habitant("Test Denis", "apeure", SV_DENIS, 0, {"seul": server.time - 2.0 * Clock.DAY, "outille": true})
	var emile := _sv_habitant("Test Emile", "mefiant", SV_EMILE, 0, {"faim": 0.0, "soif": 0.0, "hp": 0.1, "outille": true})
	var hasard := _sv_habitant("Test Hasard", "", SV_FANNY, 1)
	hasard.erase("temp")
	Survivors.repair(hasard, server.graine)
	_check("un temperament tire a la naissance, le meme pour le meme personnage", Survivors.TEMPERAMENTS.has(hasard["temp"]) and hasard["temp"] == Survivors.temper_for(int(hasard["id"]), server.graine))
	pop.actors.erase(int(hasard["id"]))
	_sv_garnir(SV_ALINE, ["conserve", "conserve", "eau", "marteau", "clous", "planche", "planche", "allumettes"])
	_sv_garnir(SV_BRUNO, ["bandage"])
	_sv_garnir(SV_DENIS, ["conserve", "conserve"])
	_sv_garnir(SV_FANNY, ["conserve", "conserve", "conserve", "eau", "eau"])
	_sv_garnir(SV_EMILE, [])
	# Les autres maisons de la rue : toujours de quoi manger, quel que soit le monde tiré.
	for b: Dictionary in Layout.buildings():
		var vide := not [SV_ALINE, SV_BRUNO, SV_DENIS, SV_FANNY, SV_EMILE, Layout.PLAYER_HOME].has(int(b["id"]))
		if b["zone"] == "tilleuls" and vide and not server.habitants._home_keys(int(b["id"])).is_empty():
			_sv_garnir(int(b["id"]), ["conserve", "conserve", "conserve", "eau"])
	var avant := {}
	for b: Dictionary in Layout.buildings():
		if b["zone"] == "tilleuls":
			avant[int(b["id"])] = _sv_parts(int(b["id"]))
	_check("la maison d'Aline : deux conserves, une bouteille, de quoi clouer", _sv_compte(SV_ALINE, "conserve") == 2 and _sv_compte(SV_ALINE, "planche") == 2)
	# Le joueur s'en va : ils vivent sans lui, en données.
	_goto(Vector3(260.0, 0.2, 2.0))
	await _wait(1.5)
	_check("loin du joueur, ils n'ont pas de corps", not aline["corps"] and not bruno["corps"])
	var cible := [-1]
	await _passer(2.5, 90.0, func() -> bool:
		if bruno["etat"] == "cherche" and cible[0] < 0:
			cible[0] = int(bruno.get("cible", -1))
		return cible[0] >= 0 and bruno["etat"] == "cache" and denis["etat"] == "cache" and int(denis["home"]) == SV_FANNY and emile["mode"] == "dead")
	# Aline : elle a mangé et bu ce qu'il y avait dans ses meubles, et cloué ses fenêtres.
	_check("Aline a mange : une conserve de moins dans ses meubles, une boite vide a la place (%d, %d)" % [_sv_compte(SV_ALINE, "conserve"), _sv_compte(SV_ALINE, "boite_vide")], _sv_compte(SV_ALINE, "conserve") < 2 and _sv_compte(SV_ALINE, "boite_vide") >= 1)
	_check("elle n'a plus faim ni soif (%.0f, %.0f)" % [float(aline["faim"]), float(aline["soif"])], float(aline["faim"]) > 50.0 and float(aline["soif"]) > 40.0)
	var clouees := 0
	for w: Dictionary in Windows.of_building(SV_ALINE):
		clouees += 1 if int(Windows.state(server.windows, int(w["id"])).get("planches", 0)) > 0 else 0
	_check("elle a cloue deux fenetres avec ses deux planches (%d), on l'a entendue" % clouees, clouees == 2 and _sv_compte(SV_ALINE, "planche") == 0 and _events.has("clou"))
	_check("six clous y sont passes", _sv_compte(SV_ALINE, "clous") <= 1)
	_check("sa porte n'est pas condamnee : elle n'a pas de quoi tenir", int(server.doors[SV_ALINE]["planches"]) == 0)
	# Bruno : rien chez lui, il est sorti, a pris ailleurs, est rentré.
	_check("Bruno est sorti chercher (%d)" % cible[0], cible[0] >= 0 and cible[0] != SV_BRUNO and cible[0] != Layout.PLAYER_HOME)
	if cible[0] >= 0:
		_check("pas chez des vivants", not [SV_ALINE, SV_FANNY].has(cible[0]))
		_check("ce qu'il a pris manque la-bas (%d -> %d)" % [int(avant[cible[0]]), _sv_parts(cible[0])], _sv_parts(cible[0]) < int(avant[cible[0]]))
	_check("il est rentre, et ses meubles sont regarnis (%d parts)" % _sv_parts(SV_BRUNO), bruno["etat"] == "cache" and Layout.inside(Layout.building(SV_BRUNO), bruno["pos"]) and _sv_parts(SV_BRUNO) + int(Survivors.stock(bruno["sac"], server.time)["manger"]) > 0)
	# Denis : seul depuis deux jours, il a rejoint Fanny avec ce qu'il avait.
	_check("Denis a rejoint Fanny", int(denis["home"]) == SV_FANNY and denis.get("venu", false) and Layout.inside(Layout.building(SV_FANNY), denis["pos"]))
	_check("il a emporte ses conserves (%d restent chez lui)" % _sv_compte(SV_DENIS, "conserve"), _sv_compte(SV_DENIS, "conserve") == 0)
	_check("Aline est restee seule chez elle", server.habitants._foyer(aline).size() == 1 and server.habitants._foyer(fanny).size() == 2)
	# Émile : mort de faim, sans que personne s'en mêle. Sain, il ne se relèvera pas.
	_check("Emile est mort de faim", emile["mode"] == "dead" and emile.get("cause_mort", "") == "faim" and float(emile["leve"]) <= 0.0)
	# Le soir : Aline allume. Cela se voit de la rue, et un mort qui traîne par là s'approche.
	var seuil := Layout.doorstep(Layout.building(SV_ALINE), 0.8)
	var attire := [false]
	await _passer(13.0, 400.0, func() -> bool: return Clock.hour(server.time) >= 18.7 and Clock.hour(server.time) < 22.0)
	var z: Dictionary = pop.spawn_zombie(Layout.doorstep(Layout.building(SV_ALINE), 4.0) + Vector3(-9.0, 0.0, 0.0))
	z["but"] = z["pos"]
	z["mode"] = "idle"
	z["pense"] = 1.0e9    # il reste planté dans la rue : seul ce qu'il voit le fera bouger
	await _passer(3.0, 60.0, func() -> bool:
		attire[0] = z.get("appel", false) and (z["but"] as Vector3).distance_to(seuil) < 1.0
		return attire[0])
	_check("le soir, Aline a de la lumiere", aline.get("veille", false) and (server.flags.get("lueurs", []) as Array).has(SV_ALINE))
	_check("sa fenetre se voit de la rue (sans courant)", not server.flags["courant"] and not Lights.glow_windows(Net.flags.get("lueurs", []), Clock.hour(server.time), Net.windows).is_empty())
	_check("un mort qui trainait la l'a vue et vient", attire[0])
	_check("Fanny n'a pas de quoi s'eclairer, Denis a trop peur, Bruno se mefie : eux restent dans le noir", not fanny.get("veille", false) and not denis.get("veille", false) and not bruno.get("veille", false))
	_check("Bruno a mange ce qu'il a rapporte (%.0f)" % float(bruno["faim"]), float(bruno["faim"]) > 35.0)
	pop.actors.erase(int(z["id"]))
	Net.broadcast_actor_event(int(z["id"]), "parti")

	# --- Devant un joueur ---
	server.time = server.time - fmod(server.time, Clock.DAY) + Clock.DAY + 10.0 * Clock.HOUR    # le lendemain matin
	await _wait(0.2)
	var porte: Dictionary = server.doors[SV_ALINE]
	porte["open"] = false
	Locks.turn(porte, true)
	Net.broadcast_door(SV_ALINE, porte)
	aline["faim"] = 70.0
	aline["soif"] = 20.0
	aline["seul"] = server.time    # elle n'ira pas chez des voisins pendant l'essai
	aline["sac"] = [{"type": "allumettes", "etat": Items.new_state("allumettes", server.time)}]
	for key: int in server._store_keys(SV_ALINE):
		server.stores[key] = (server.stores[key] as Array).filter(func(e: Dictionary) -> bool: return not Survivors.is_drink(e["type"], e.get("etat", {}), server.time))
	_goto(Layout.doorstep(Layout.building(SV_ALINE), 0.9))
	await _wait(1.5)
	_check("pres du joueur, elle a un corps", aline["corps"])
	var n := _notices.size()
	Net.request("toggle_door", [SV_ALINE])
	await _wait(2.6)
	_check("frapper chez Aline : la porte etait fermee a cle, elle repond et ouvre", _noticed("Elle est fermée à clé.") and _sv_dit("Test Aline", "porte_ouvre", n) and porte["open"])
	_goto(aline["pos"] + ((Layout.doorstep(Layout.building(SV_ALINE), 0.0) - aline["pos"]) as Vector3).normalized() * 1.4)
	await _wait(0.6)
	n = _notices.size()
	Net.request("talk", [int(aline["id"])])
	await _wait(0.4)
	_check("lui parler : elle a soif et n'a plus rien a boire, elle le dit", _sv_dit("Test Aline", "demande_eau", n))
	var chiffre := false
	for i in range(n, _notices.size()):
		for c in (_notices[i] as String):
			chiffre = chiffre or (c >= "0" and c <= "9")
	_check("aucun chiffre dans ce qu'elle dit", not chiffre)
	# Lui tendre de l'eau.
	_donner("eau")
	await _en_main("eau")
	var allumettes := _count("allumettes")
	n = _notices.size()
	server.habitants.dernier_dit = {}
	Net.request("offer", [int(aline["id"])])
	await _wait(0.5)
	_check("tendre l'eau : elle la prend et boit (%.0f)" % float(aline["soif"]), _count("eau") == 0 and float(aline["soif"]) > 20.0)
	_check("elle remercie", _sv_dit("Test Aline", "merci_besoin", n))
	_check("la confiance est montee, et se lit au ton", Survivors.band(Survivors.trust(aline, moi)) in ["cordial", "proche"])
	_check("elle rend quelque chose : ses allumettes", _count("allumettes") == allumettes + 1 and _sv_dit("Test Aline", "tiens", n))
	var info: Dictionary = server.habitants.dernier_dit
	_check("et dit une chose vraie (%s)" % str(info.get("cle", "")), not info.is_empty() and _sv_vrai(info) and _notices.size() >= n + 3)
	# Un second don : elle devient proche. Les mains vides, un signe : elle suit.
	_donner("conserve")
	await _en_main("conserve")
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	_donner("cigarettes")
	await _en_main("cigarettes")
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	_check("deux dons de plus : proche (%s)" % Survivors.band(Survivors.trust(aline, moi)), Survivors.band(Survivors.trust(aline, moi)) == "proche")
	for main: String in Grid.MAINS:
		var tenu: Dictionary = Grid.held(Net.inventory, main)
		if not tenu.is_empty():
			Net.request("drop_item", [int(tenu["uid"])])
	await _wait(0.4)
	n = _notices.size()
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	_check("un signe, les mains vides : elle suit", aline["etat"] == "suit" and aline.get("suit", "") == moi and _sv_dit("Test Aline", "suit", n))
	n = _notices.size()
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	_check("un autre, dans la maison : elle la garde", aline["etat"] == "garde" and _sv_dit("Test Aline", "garde", n))
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	_check("un autre : elle rentre chez elle", aline["etat"] in ["rentre", "cache"])
	await _wait(1.2)
	Net.request("offer", [int(aline["id"])])
	await _wait(0.4)
	var dehors := Layout.doorstep(Layout.building(SV_ALINE), 5.0)
	_goto(dehors)
	var t := 0.0
	while t < 16.0 and (aline["pos"] as Vector3).distance_to(dehors) > 2.9:
		await _wait(0.25)
		t += 0.25
	_check("elle suit le joueur dehors (a %.1f m)" % (aline["pos"] as Vector3).distance_to(dehors), aline["etat"] == "suit" and (aline["pos"] as Vector3).distance_to(dehors) <= 2.9)
	Net.request("offer", [int(aline["id"])])
	t = 0.0
	while t < 14.0 and aline["etat"] != "cache":
		await _wait(0.25)
		t += 0.25
	_check("renvoyee, elle rentre", aline["etat"] == "cache" and Layout.inside(Layout.building(SV_ALINE), aline["pos"]))

	# Chez Bruno, le méfiant : entrer, se servir, et ce qui s'ensuit.
	_sv_garnir(SV_BRUNO, ["conserve", "conserve", "bandage"])
	bruno["faim"] = 90.0
	bruno["soif"] = 90.0
	bruno["etat"] = "cache"
	bruno["conf"] = {}
	_tenir(int(bruno["id"]), Layout.standing_spot(Layout.building(SV_BRUNO), 0))
	_tenir(int(chloe["id"]), Layout.standing_spot(Layout.building(SV_BRUNO), 1))
	server.doors[SV_BRUNO]["open"] = false
	Net.broadcast_door(SV_BRUNO, server.doors[SV_BRUNO])
	var chez_bruno := Layout.building(SV_BRUNO)
	_goto((bruno["pos"] as Vector3) + (((chez_bruno["c"] as Vector3) - (bruno["pos"] as Vector3)) as Vector3).normalized() * 2.2)
	n = _notices.size()
	await _wait(1.6)
	_check("entrer chez Bruno sans frapper : il avertit", _sv_dit("Test Bruno", "intrus", n) and Survivors.trust(bruno, moi) < float(Survivors.DEPART["mefiant"]))
	n = _notices.size()
	var pris := await _take("conserve")
	_check("se servir dans ses meubles sous ses yeux : il le dit, et s'en souvient", pris and _sv_dit("Test Bruno", "vol", n) and Survivors.trust(bruno, moi) <= float(Survivors.DEPART["mefiant"]) + float(Survivors.ACTES["vol"]))
	# Ce qui traîne à vue chez lui est à lui aussi ; ce que le joueur y a posé lui-même, non.
	var a_vue := int(server.next_id)
	server.next_id += 2
	for k in 2:
		server.items[a_vue + k] = {"type": "corde", "pos": _sv_a_mes_pieds(), "etat": {}}
		if k == 0:
			server.items[a_vue]["maison"] = true
	var avant_vol := Survivors.trust(bruno, moi)
	server.pickup(Net.my_id(), a_vue + 1)
	_check("reprendre ce qu'on a pose chez lui n'est pas voler", is_equal_approx(Survivors.trust(bruno, moi), avant_vol))
	server.pickup(Net.my_id(), a_vue)
	_check("ramasser sous ses yeux ce qui est a lui, si", Survivors.trust(bruno, moi) < avant_vol)
	await _take("conserve")
	t = 0.0
	while t < 12.0 and bruno["etat"] != "agresse":
		await _wait(0.25)
		t += 0.25
	_check("a force, il se jette sur le voleur", bruno["etat"] == "agresse" and bruno.get("proie", "") == moi)
	t = 0.0
	while t < 12.0 and Net.health >= 100:
		await _wait(0.25)
		t += 0.25
	_check("et frappe (%d)" % Net.health, Net.health < 100 and _noticed("Test Bruno te frappe."))
	# Le joueur rend les coups : Bruno en meurt. Sain, il reste où il est tombé ; Chloé ne l'oubliera pas.
	_donner("batte")
	await _en_main("batte")
	server.players[moi]["hp"] = 100.0
	# Mal en point, il lâche et s'enfuit : le joueur le rattrape à chaque pas.
	var abattu := false
	for essai in 12:
		abattu = await _fight(int(bruno["id"]), 2.0)
		if abattu:
			break
		var ecart: Vector3 = _me().global_position - (bruno["pos"] as Vector3)
		ecart.y = 0.0
		if ecart.length() > 1.6:
			_goto((bruno["pos"] as Vector3) + ecart.normalized() * 1.2)
	_check("le joueur l'abat a la batte", abattu)
	await _wait(0.4)
	_check("Bruno est mort sous les coups, il ne se relevera pas", bruno["mode"] == "dead" and bruno.get("cause_mort", "") == "coups" and float(bruno["leve"]) <= 0.0)
	_check("Chloe porte le deuil et tient le joueur pour un ennemi", chloe.has("deuil") and Survivors.band(Survivors.trust(chloe, moi)) == "ennemi")
	t = 0.0
	while t < 8.0 and not chloe["mode"] in ["flee", "terre"] and (chloe["pos"] as Vector3).distance_to(_me().global_position) < Survivors.VOIT:
		await _wait(0.25)
		t += 0.25
	_check("elle s'enfuit devant lui (%s, a %.1f m)" % [chloe["mode"], (chloe["pos"] as Vector3).distance_to(_me().global_position)], chloe["mode"] in ["flee", "terre"] or (chloe["pos"] as Vector3).distance_to(_me().global_position) >= Survivors.VOIT)
	# Ce que Bruno portait se retrouve sur son corps.
	bruno["sac"] = [{"type": "antibiotiques", "etat": Items.new_state("antibiotiques", server.time)}]
	# Du côté de la pièce : il a pu tomber contre un mur.
	_goto((bruno["pos"] as Vector3) + ((chez_bruno["c"] as Vector3) - (bruno["pos"] as Vector3)).normalized() * 0.8)
	await _wait(0.3)
	Net.request("open_store", [Layout.CORPS + int(bruno["id"])])
	t = 0.0
	while t < 10.0 and (int(Net.store.get("key", -1)) != Layout.CORPS + int(bruno["id"]) or Net.store.get("reste", true)):
		await _wait(0.2)
		t += 0.2
	_check("ce qu'il portait est sur son corps", _open_find(Net.store.get("items", []), "antibiotiques") >= 0)
	Net.world.hud.inventory.close()
	await _wait(0.2)
	server.players[moi]["hp"] = 100.0
	server.players[moi]["corps"] = Body.new_body()
	_goto(Layout.player_spawn(0))
	await _wait(0.3)
	# Pour la suite : Aline a de quoi tenir, elle ne sortira pas chercher.
	_sv_garnir(SV_ALINE, ["conserve", "conserve", "conserve", "eau", "eau", "boite_vide"])
	aline["faim"] = 95.0
	aline["soif"] = 95.0
	aline["seul"] = server.time
	server.save()
	_check("sauvegarde", FileAccess.file_exists(server.save_file))


## Après « survivants » : l'hôte relancé retrouve chacun tel qu'il était ; un joueur qui rejoint
## voit les planches, les gens, et peut leur parler et leur tendre la main.
func _survivants_suite() -> void:
	var planches := 0
	for w: Dictionary in Windows.of_building(SV_ALINE):
		planches += 1 if int(Windows.state(Net.windows, int(w["id"])).get("planches", 0)) > 0 else 0
	_check("les fenetres clouees par Aline le sont restees (%d)" % planches, planches == 2)
	_check("apres la chute", Net.phase == "survie")
	var qui := -1
	_goto(Layout.doorstep(Layout.building(SV_ALINE), 0.9))
	var t := 0.0
	while t < 6.0 and qui < 0:
		await _wait(0.25)
		t += 0.25
		for id in Net.actors:
			# Celui qui a rejoint ne reçoit ni les noms ni les fiches : il voit quelqu'un de vivant dans cette maison.
			if Net.actors[id]["kind"] == "civil" and Net.actors[id]["mode"] != "dead" and Layout.inside(Layout.building(SV_ALINE), Net.actors[id]["pos"]):
				qui = id
	_check("Aline est la, vivante, chez elle", qui >= 0 and Layout.inside(Layout.building(SV_ALINE), Net.actors[qui]["pos"]))
	if qui < 0:
		return
	if Net.server != null:
		var server: Node = Net.server
		var aline := _sv_nomme("Test Aline")
		var moi: String = Net.my_name
		server.pop._arrival = 1.0e12
		_check("son temperament et sa confiance sont restes", aline.get("temp", "") == "serviable" and Survivors.band(Survivors.trust(aline, moi)) == "proche")
		_check("elle se souvient de ce qu'elle a deja dit", (aline.get("dits", []) as Array).size() >= 1)
		var bruno := _sv_nomme("Test Bruno")
		_check("Bruno est toujours mort, et pourrit", not bruno.is_empty() and bruno["mode"] == "dead" and float(bruno["leve"]) <= 0.0)
		var chloe := _sv_nomme("Test Chloe")
		_check("Chloe n'a rien oublie", not chloe.is_empty() and chloe.has("deuil") and Survivors.band(Survivors.trust(chloe, moi)) == "ennemi")
		var denis := _sv_nomme("Test Denis")
		_check("Denis habite toujours chez Fanny", not denis.is_empty() and int(denis["home"]) == SV_FANNY and denis.get("venu", false))
		_check("les meubles d'Aline sont comme elle les a laisses", _sv_compte(SV_ALINE, "planche") == 0 and _sv_compte(SV_ALINE, "boite_vide") >= 1)
		# La vie reprend : une heure passe sans histoire, les fiches tiennent.
		var faim := float(aline["faim"])
		await _passer(1.0, 60.0)
		_check("une heure passe : elle a un peu plus faim, ou a mange", float(aline["faim"]) != faim and aline["mode"] != "dead")
		# Les corps pourrissent tous : celui de Bruno disparaît et laisse ce qu'il portait.
		bruno["sac"] = [{"type": "antibiotiques", "etat": Items.new_state("antibiotiques", server.time)}]
		bruno["pourrit"] = 30.0
		var id_bruno := int(bruno["id"])
		_goto((bruno["pos"] as Vector3) + Vector3(1.5, 0, 0))
		await _wait(1.5)
		_check("le corps de Bruno a pourri", not server.pop.actors.has(id_bruno))
		_check("ce qu'il portait est par terre", _find("antibiotiques") >= 0 or _find("cle") >= 0 or Net.world_items.size() > 0)
		aline["faim"] = 95.0
		aline["soif"] = 95.0
		_goto(Layout.doorstep(Layout.building(SV_ALINE), 0.9))
		await _wait(0.5)
	# Lui parler, lui faire signe : chez l'hôte comme chez celui qui a rejoint.
	var porte: Dictionary = Net.doors.get(SV_ALINE, {})
	if not porte.get("open", false):
		Net.request("toggle_door", [SV_ALINE])
		await _wait(0.8)
	_check("sa porte s'ouvre a qui frappe (ou l'etait deja)", Net.doors[SV_ALINE]["open"])
	var apos: Vector3 = Net.actors[qui]["pos"]
	_goto(apos + ((Layout.doorstep(Layout.building(SV_ALINE), 0.0) - apos) as Vector3).normalized() * 1.4)
	await _wait(0.6)
	var n := _notices.size()
	Net.request("talk", [qui])
	await _wait(0.5)
	_check("elle repond quand on lui parle", _sv_parle("Test Aline", n))
	n = _notices.size()
	for main: String in Grid.MAINS:
		var tenu: Dictionary = Grid.held(Net.inventory, main)
		if not tenu.is_empty():
			Net.request("drop_item", [int(tenu["uid"])])
	await _wait(0.4)
	Net.request("offer", [qui])
	await _wait(0.5)
	_check("et quand on lui fait signe", _sv_parle("Test Aline", n))
	if Net.server == null:
		_check("celui qui rejoint n'est pas un proche : elle reste", _sv_dit("Test Aline", "reste", n))
	else:
		_check("l'hote, lui, est un proche : elle le suit", _sv_dit("Test Aline", "suit", n))
		Net.request("offer", [qui])
		await _wait(0.4)
		Net.request("offer", [qui])
		await _wait(0.4)
		Net.server.save()



# --- Le mode test (triches.gd) : chaque commande de la console, pour de vrai ---

func _triches() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi := Net.my_id()
	var pdata: Dictionary = server._data_of(moi)
	_check("lance avec --triche : le mode test est ouvert", bool(server.flags.get("triche", false)) and bool(Net.flags.get("triche", false)))
	server.time = Clock.START + 2.0 * Clock.HOUR    # en plein jour, pour que les morts voient
	_goto(Vector3(260.0, 0.2, 2.0))
	await _wait(0.5)
	# Hors du mode test, la console ne fait rien.
	server.flags["triche"] = false
	var haches := _count("hache")
	Net.request("triche", ["donne hache"])
	await _wait(0.2)
	_check("hors du mode test, rien n'est donne", _count("hache") == haches)
	server.flags["triche"] = true
	Net.request("triche", ["aide"])
	Net.request("triche", ["n'importe quoi"])
	# Les objets.
	Net.request("triche", ["donne hache"])
	Net.request("triche", ["donne conserve 3"])
	await _wait(0.3)
	_check("donne hache", _count("hache") == haches + 1)
	_check("donne conserve 3", _count("conserve") >= 3)
	var avant := (pdata["items"] as Array).size()
	Net.request("triche", ["donne boite"])
	await _wait(0.2)
	_check("un nom qui en designe plusieurs : rien n'est donne", (pdata["items"] as Array).size() == avant)
	Net.request("triche", ["donne Sac de sport"])
	await _wait(0.2)
	_check("par son nom en clair, avec des espaces", _count("sac_sport") + _count("sac_de_sport") >= 1 or (pdata["items"] as Array).size() == avant + 1)
	# Faire apparaître.
	var morts: int = server.pop.of_kind("zombie").size()
	Net.request("triche", ["fais mort 3"])
	Net.request("triche", ["fais chien"])
	Net.request("triche", ["fais habitant"])
	await _wait(0.5)
	_check("fais mort 3 : trois morts de plus", server.pop.of_kind("zombie").size() == morts + 3)
	_check("fais chien", not server.pop.of_kind("chien").is_empty())
	_check("fais habitant : il a une maison", not server.pop.of_kind("civil").is_empty() and int(server.pop.of_kind("civil")[-1]["home"]) >= 0)
	var ici: Vector3 = Net.states[moi]["pos"]
	var proche := true
	for z: Dictionary in server.pop.of_kind("zombie"):
		proche = proche and Vector2(z["pos"].x - ici.x, z["pos"].z - ici.z).length() < 12.0
	_check("ils apparaissent devant soi", proche)
	# Invisible : un mort, à un pas et demi, ne le prend pas pour cible.
	Net.request("triche", ["invisible"])
	var voisin: Dictionary = server.pop.of_kind("zombie")[0]
	var pres: Vector3 = _me().global_position + Vector3(1.5, 0, 0)
	for i in 30:
		_tenir(int(voisin["id"]), pres)
		await _wait(0.1)
	_check("le mort a un corps, tout pres", Net.world.actor_node(int(voisin["id"])) != null)
	var cible := false
	for z in Net.world.actor_nodes("zombie"):
		cible = cible or z.get("_target") == moi
	_check("invisible : aucun mort ne le poursuit", not cible and server.cheat(moi, "invisible"))
	_check("invisible : il ne fait aucun bruit", server.move_noise(moi) == 0.0)
	Net.request("triche", ["invisible"])
	# Invincible : les morts le voient et frappent, rien n'y fait.
	Net.request("triche", ["invincible"])
	for i in 30:
		_tenir(int(voisin["id"]), pres)
		await _wait(0.1)
	cible = false
	for z in Net.world.actor_nodes("zombie"):
		cible = cible or z.get("_target") == moi
	_check("visible de nouveau : les morts viennent", cible)
	server.damage_player(moi, 500.0, "zombie")
	server.zombie_hits(moi, 80.0)
	await _wait(0.2)
	_check("invincible : ni blesse ni mort", float(pdata["hp"]) == float(server.MAX_HP) and not Net.players[moi]["dead"])
	Net.request("triche", ["invincible"])
	# Tuer ce qui est autour.
	Net.request("triche", ["tue"])
	await _wait(0.3)
	var debout := 0
	for z: Dictionary in server.pop.of_kind("zombie"):
		if z["mode"] != "dead" and Vector2(z["pos"].x - ici.x, z["pos"].z - ici.z).length() < 30.0:
			debout += 1
	_check("tue : plus aucun mort debout autour", debout == 0)
	# Voler : on reste en l'air et on passe à travers tout.
	Net.request("triche", ["vol"])
	await _wait(0.3)
	_me().global_position.y = 12.0
	await _wait(1.0)
	_check("vol : on reste en l'air", _me().global_position.y > 11.5 and _me().collision_mask == 0)
	Net.request("triche", ["vol"])
	await _wait(2.5)
	_check("fin du vol : on retombe, les murs arretent de nouveau", _me().global_position.y < 1.0 and _me().collision_mask != 0)
	# Aller ailleurs, changer l'heure, la vitesse du temps, se soigner.
	Net.request("triche", ["va sarcy"])
	await _wait(1.0)
	_check("va sarcy", absf(_me().global_position.x - -1040.0) < 5.0 and absf((Net.states[moi]["pos"] as Vector3).x - -1040.0) < 5.0)
	Net.request("triche", ["heure 22"])
	await _wait(0.3)
	_check("heure 22", absf(Clock.hour(server.time) - 22.0) < 0.2 and absf(Clock.hour(Net.time) - 22.0) < 0.3)
	Net.request("triche", ["temps 5"])
	_check("temps 5", server.time_factor == 5.0)
	Net.request("triche", ["temps 1"])
	pdata["corps"]["faim"] = 10.0
	pdata["corps"]["plaies"] = [{"genre": "coupure"}]
	Net.request("triche", ["soigne"])
	await _wait(0.3)
	_check("soigne : repu et sans plaie", float(pdata["corps"]["faim"]) == 100.0 and (pdata["corps"]["plaies"] as Array).is_empty())
	_check("la fiche dit au joueur ce qui est ouvert", Net.status.get("triche", {}).has("vol"))
	# La console elle-même : ouverte, elle envoie la ligne ; le joueur ne bouge plus.
	var console: Control = _me().hud.console
	var pommes := _count("pomme")
	console._ouvre()
	_check("la console s'ouvre, le joueur attend", _me().hud.console_open())
	console._envoie("donne pomme 2")
	await _wait(0.3)
	_check("une ligne tapee dans la console arrive a l'hote", _count("pomme") == pommes + 2)
	_check("la reponse s'affiche dans la console", (console._journal as Label).text.contains("Pomme"))
	console._ferme()
	_check("la console se ferme", not _me().hud.console_open())


# --- Confort : menu d'Échap, réglages, vue lissée, coup reçu, sons derrière un mur ---

func _touche_menu(code: Key) -> void:
	for appui: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = appui
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


func _confort() -> void:
	if not _host_only():
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var Reglages: GDScript = load("res://scripts/reglages.gd")
	var garde: Dictionary = Reglages.valeurs.duplicate()
	var menu: CanvasLayer = get_parent()._pause
	var me := _me()

	# La fiche de personnage et les réglages tiennent dans l'écran de base (1280 × 720).
	var jeu: Node = get_parent()
	jeu._menu.show()
	jeu._sheet.show()
	menu._montrer(true)
	for i in 4:
		await get_tree().process_frame
	var fiche: Vector2 = (jeu._sheet.get_child(0).get_child(0) as Control).get_combined_minimum_size()
	_check("la fiche tient a l'ecran (%s)" % fiche, fiche.y > 200.0 and fiche.y <= 700.0 and fiche.x <= 1260.0)
	var page: Vector2 = (menu._page.get_child(0) as Control).get_combined_minimum_size()
	_check("les reglages aussi (%s)" % page, page.y > 200.0 and page.y <= 700.0 and page.x <= 1260.0)
	jeu._sheet.hide()
	jeu._menu.hide()

	# Échap : le menu, et le temps s'arrête puisqu'on est seul.
	await _touche_menu(KEY_ESCAPE)
	_check("Echap ouvre le menu", menu.est_ouvert())
	_check("seul, le jeu est en pause", get_tree().paused)
	var t0: float = Net.server.time
	for i in 20:
		await get_tree().process_frame
	_check("l'heure du jeu n'avance plus", is_equal_approx(Net.server.time, t0))
	Net.players[99] = {"name": "Ami", "weapon": "", "dead": false}
	Net.players_changed.emit()
	_check("un ami arrive : la partie reprend derriere le menu", menu.est_ouvert() and not get_tree().paused)
	Net.players.erase(99)
	Net.players_changed.emit()
	_check("il repart : pause de nouveau", get_tree().paused)
	await _touche_menu(KEY_ESCAPE)
	_check("Echap le referme, le jeu repart", not menu.est_ouvert() and not get_tree().paused)
	await _wait(0.3)
	_check("l'heure repart", Net.server.time > t0)

	# Le volume et le champ de vision s'appliquent tout de suite.
	Reglages.valeurs["son"] = 0.0
	Reglages.valeurs["champ"] = 90.0
	Reglages.appliquer()
	_check("volume a zero : muet", AudioServer.is_bus_mute(0))
	await _wait(1.0)
	_check("champ de vision (%.0f)" % me._camera.fov, absf(me._camera.fov - 90.0) < 1.0)
	Reglages.valeurs = garde
	Reglages.appliquer()
	_check("volume rendu", not AudioServer.is_bus_mute(0))

	# La vue passe par là où le corps est passé, jamais ailleurs, et y revient à l'arrêt.
	_goto(Vector3(0, 0.2, 0))
	await _wait(0.5)
	_check("a l'arret, la tete est sur le corps", Vector2(me._head.position.x, me._head.position.z).length() < 0.001)
	Input.action_press("avancer")
	var pire := 0.0
	for i in 40:
		await get_tree().process_frame
		pire = maxf(pire, Vector2(me._head.position.x, me._head.position.z).length())
	Input.action_release("avancer")
	_check("en marchant, la tete suit de pres (%.3f m)" % pire, pire < 0.12)
	_goto(Vector3(6, 0.2, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	_check("deplace d'un coup, la tete ne traine pas", Vector2(me._head.position.x, me._head.position.z).length() < 0.12)

	# Un coup venu de droite se montre à droite.
	await _wait(0.5)
	var viseur: Control = me.hud._viseur
	viseur._plaies.clear()
	Net.server.zombie_hits(Net.my_id(), 1.0, "", me.global_position + me.global_transform.basis.x * 1.2)
	await get_tree().process_frame
	_check("un coup recu laisse une marque", viseur._plaies.size() == 1)
	if viseur._plaies.size() == 1:
		_check("du bon cote (%.2f)" % viseur._plaies[0][0], absf(float(viseur._plaies[0][0]) - PI / 2.0) < 0.2)
	await _wait(2.0)
	_check("elle s'efface", viseur._plaies.is_empty())

	# Un mur entre le bruit et l'oreille l'étouffe ; en plein air, non.
	var sons: Node = Net.world._sounds
	var maison := Layout.building(Layout.PLAYER_HOME)
	_goto(Layout.standing_spot(maison, 0))
	await _wait(0.4)
	_check("a l'interieur, la piece resonne", sons._piece)
	var dehors: Vector3 = (maison["c"] as Vector3) + Vector3(0, 0, -40)
	_check("un bruit dehors est etouffe par le mur", sons._derriere_un_mur(dehors))
	_check("un bruit a cote de soi ne l'est pas", not sons._derriere_un_mur(me.global_position + Vector3(0.4, 0.5, 0)))
	_goto(Vector3(0, 0.2, 0))
	await _wait(0.4)
	_check("dehors, elle ne resonne plus", not sons._piece)
	_check("dans la rue, rien n'etouffe", not sons._derriere_un_mur(me.global_position + Vector3(6, 0.5, 0)))


# --- Les gens : leur parler, les frapper, les menacer (scripts/rencontres.gd) ---

## Un habitant d'avant l'annonce, dehors, de ce tempérament. "hardi" : prêt à se battre, ou non.
func _passant(nom: String, temp: String, ou: Vector3, hardi: bool, maison := -1) -> Dictionary:
	var a: Dictionary
	for essai in 60:
		a = Net.server.pop._new_actor("civil", ou)
		a["temp"] = temp
		# Un apeuré qui aurait assez de cœur pour venir aider ne sert pas à montrer la fuite.
		if (temp == "apeure" and not Gens.helps(a, true)) or (temp != "apeure" and Gens.dares(a) == hardi):
			break
		Net.server.pop.actors.erase(int(a["id"]))
	a.merge({"nom": nom, "home": maison, "etat": "pause", "attente": 1.0e9, "mode": "idle", "conf": {}}, true)
	return a


func _loin_de(a: Dictionary) -> float:
	var v: Vector3 = (a["pos"] as Vector3) - _me().global_position
	return Vector2(v.x, v.z).length()


func _vers_nous(a: Dictionary) -> float:
	var v: Vector3 = _me().global_position - (a["pos"] as Vector3)
	v.y = 0.0
	var yaw := float(a["yaw"])
	return Vector3(-sin(yaw), 0, -cos(yaw)).dot(v.normalized())


func _gens() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var moi: String = Net.my_name
	server.time = 10.0 * Clock.HOUR
	var ici := Vector3(-14.0, 0.2, 3.8)
	_check("la vie ordinaire", Net.phase == "normal")

	# 1. Il passe ; on lui parle : il s'arrête, se tourne, écoute, et repart.
	_goto(ici)
	var paul := _passant("Test Paul", "serviable", ici + Vector3(-3.0, 0, 0.0), false)
	paul["etat"] = "dehors"
	paul["mode"] = "walk"
	paul["but"] = ici + Vector3(14.0, 0, -0.9)
	await _wait(1.2)
	var avant: Vector3 = paul["pos"]
	await _wait(0.5)
	_check("Paul marche (%.2f m en une demi-seconde)" % avant.distance_to(paul["pos"]), avant.distance_to(paul["pos"]) > 0.3)
	_actor_events.clear()
	var n := _notices.size()
	await _aim((paul["pos"] as Vector3) + Vector3(0, 1.4, 0))
	Net.request("talk", [int(paul["id"])])
	await _wait(1.0)
	avant = paul["pos"]
	_check("il repond, et on le voit parler", _sv_parle("Test Paul", n) and _actor_events.has([int(paul["id"]), "parle"]))
	for i in 10:
		await _aim((paul["pos"] as Vector3) + Vector3(0, 1.4, 0))
		await _wait(0.9)
	_check("il s'arrete tant qu'on reste devant lui (%.2f m en dix secondes)" % avant.distance_to(paul["pos"]), avant.distance_to(paul["pos"]) < 0.1)
	_check("tourne vers nous (%.2f)" % _vers_nous(paul), _vers_nous(paul) > 0.95)
	_goto(ici + Vector3(-9.0, 0, 0))
	await _wait(2.5)
	_check("on s'en va : il reprend sa route (%.1f m)" % avant.distance_to(paul["pos"]), avant.distance_to(paul["pos"]) > 0.8)
	server.pop.remove(int(paul["id"]))

	# 2. Un apeuré frappé en pleine rue, près de chez lui : il court s'enfermer. Une passante a tout vu.
	var maison := Layout.building(SV_ALINE)
	var seuil := Layout.doorstep(maison, 1.5)
	var dehors := Layout.doorstep(maison, 3.5)
	_goto(Layout.doorstep(maison, 5.0))
	var luc := _passant("Test Luc", "apeure", dehors, false, SV_ALINE)
	var marie := _passant("Test Marie", "apeure", Layout.doorstep(maison, 5.0) + Vector3(5.0, 0, 0), false)
	await _wait(1.0)
	_actor_events.clear()
	n = _notices.size()
	await _aim((luc["pos"] as Vector3) + Vector3(0, 1.3, 0))
	Net.request_attack()
	await _wait(0.4)
	_check("Luc encaisse et proteste (%.0f)" % float(luc["hp"]), float(luc["hp"]) < 60.0 and _sv_dit("Test Luc", "coup", n) and _actor_events.has([int(luc["id"]), "blesse"]))
	_check("il crie", _actor_events.has([int(luc["id"]), "cri"]))
	_check("il s'enfuit (%s)" % luc["mode"], luc["mode"] == "flee")
	_check("Marie a tout vu : elle s'enfuit aussi (%s)" % marie["mode"], marie["mode"] == "flee" and Survivors.trust(marie, moi) < -30.0)
	var t := 0.0
	while t < 12.0 and luc["mode"] != "terre":
		await _wait(0.25)
		t += 0.25
	_check("il se terre chez lui (%s, %.0f s)" % [luc["mode"], t], luc["mode"] == "terre" and Layout.inside(maison, luc["pos"]))
	await _wait(2.6)
	_check("la porte refermee derriere lui", not Net.doors[SV_ALINE]["open"])
	_check("Marie est loin (%.1f m)" % _loin_de(marie), _loin_de(marie) > 12.0)
	# La peur passée, il ne se laisse plus approcher.
	luc["fuite"] = 1.0
	await _wait(1.2)
	_tenir(int(luc["id"]), seuil)
	luc["etat"] = "pause"
	luc["mode"] = "idle"
	luc["attente"] = 1.0e9
	_goto(dehors)
	await _wait(1.6)
	_check("plus tard, il fuit encore celui qui l'a frappe (%s)" % luc["mode"], luc["mode"] in ["flee", "terre"])
	server.pop.remove(int(luc["id"]))
	server.pop.remove(int(marie["id"]))

	# 3. Un hargneux : il rend les coups. On voit le poing s'armer, et l'on peut reculer.
	_goto(ici)
	server.players[moi]["hp"] = 100.0
	var rene := _passant("Test Rene", "hostile", ici + Vector3(1.5, 0, 0), true)
	await _wait(0.8)
	await _aim((rene["pos"] as Vector3) + Vector3(0, 1.3, 0))
	_actor_events.clear()
	Net.request_attack()
	await _wait(0.3)
	_check("Rene se defend (%s)" % rene["etat"], rene["etat"] == "agresse" and rene.get("proie", "") == moi)
	var esquives := 0
	t = 0.0
	while t < 14.0 and esquives < 2:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if _actor_events.has([int(rene["id"]), "cogne"]):
			_actor_events.clear()
			var vie := float(server.players[moi]["hp"])
			await _wait(0.15)
			var arriere: Vector3 = _me().global_position - (rene["pos"] as Vector3)
			arriere.y = 0.0
			for i in 20:
				_me().global_position += arriere.normalized() * 0.09
				await get_tree().physics_frame
			await _wait(0.4)
			if float(server.players[moi]["hp"]) >= vie:
				esquives += 1
			t += 0.9
	_check("reculer a temps evite ses coups (%d)" % esquives, esquives >= 2)
	t = 0.0
	while t < 8.0 and float(server.players[moi]["hp"]) >= 99.0:
		await _wait(0.1)
		t += 0.1
	_check("rester devant lui fait mal (%.0f)" % float(server.players[moi]["hp"]), float(server.players[moi]["hp"]) < 99.0 and _noticed("Test Rene te frappe."))
	rene["hp"] = 14.0
	await _aim((rene["pos"] as Vector3) + Vector3(0, 1.3, 0))
	server.habitants.struck(rene, Net.my_id(), false)
	await _wait(0.6)
	_check("mal en point, il lache et s'enfuit (%s)" % rene["mode"], rene["mode"] == "flee" and rene["etat"] != "agresse")
	server.pop.remove(int(rene["id"]))

	# 4. Une arme à feu pointée : les mains en l'air, il recule. Un tir : la rue se vide.
	_goto(ici)
	server.players[moi]["hp"] = 100.0
	_donner("pistolet", {"charge": 4})
	await _wait(0.3)
	await _prendre_en_main("pistolet")
	var anne := _passant("Test Anne", "serviable", ici + Vector3(3.5, 0, 0), false)
	var loin := _passant("Test Loin", "serviable", ici + Vector3(-22.0, 0, 0), false)
	_actor_events.clear()
	await _wait(0.6)
	var d0 := _loin_de(anne)
	await _aim((anne["pos"] as Vector3) + Vector3(0, 1.3, 0))
	await _wait(1.6)
	_check("Anne leve les mains et recule (%.1f m puis %.1f m)" % [d0, _loin_de(anne)], _actor_events.has([int(anne["id"]), "mains"]) and _loin_de(anne) > d0 + 0.5)
	_check("sans nous tourner le dos (%.2f)" % _vers_nous(anne), _vers_nous(anne) > 0.9)
	_me().rotation.y += PI * 0.5
	await _wait(0.4)
	Net.request_attack()
	await _wait(0.8)
	_check("un coup de feu : tous courent (%s, %s)" % [anne["mode"], loin["mode"]], anne["mode"] == "flee" and loin["mode"] == "flee")
	await _wait(3.0)
	_check("ils sont loin (%.0f m, %.0f m)" % [_loin_de(anne), _loin_de(loin)], _loin_de(anne) > 9.0 and _loin_de(loin) > 28.0)
	server.pop.remove(int(anne["id"]))
	server.pop.remove(int(loin["id"]))

	# 5. Entrer chez quelqu'un un jour ordinaire, et s'y servir.
	server.players[moi]["items"].clear()
	var zoe := _passant("Test Zoe", "mefiant", Layout.standing_spot(maison, 0), false, SV_ALINE)
	zoe["etat"] = "maison"
	n = _notices.size()
	_goto(Layout.standing_spot(maison, 1) + Vector3(0, 0.2, 0))
	await _wait(2.0)
	_check("chez elle : « vous etes chez moi »", _sv_dit("Test Zoe", "chez_moi", n) and Survivors.trust(zoe, moi) < float(Survivors.DEPART["mefiant"]))
	n = _notices.size()
	var avant_vol := Survivors.trust(zoe, moi)
	server.habitants.theft_at(Net.my_id(), maison)
	await _wait(0.2)
	_check("se servir sous ses yeux : elle le dit, et s'en souvient", _sv_dit("Test Zoe", "jour_vol", n) and Survivors.trust(zoe, moi) < avant_vol - 20.0)
	server.pop.remove(int(zoe["id"]))

	# 6. Un mort agrippe le joueur : une passante au grand coeur le tire de la.
	_goto(ici)
	await _wait(0.5)
	var eva: Dictionary
	for essai in 80:
		eva = _passant("Test Eva", "serviable", ici + Vector3(5.0, 0, 0), false)
		if Gens.helps(eva, false):
			break
		server.pop.remove(int(eva["id"]))
	eva["vu_mort"] = true
	await _wait(0.8)
	var z := _mort_simple(ici + Vector3(-0.9, 0, 0), 100.0)
	await _wait(0.3)
	n = _notices.size()
	server.prises.grab(Net.my_id(), int(z["id"]))
	_check("Eva accourt (%s)" % eva["etat"], eva["etat"] == "secourt" and _sv_dit("Test Eva", "secours", n))
	t = 0.0
	while t < 6.0 and server.prises.held(Net.my_id()):
		await _wait(0.1)
		t += 0.1
	_check("elle le jette a terre, on est libre (%.1f s, %s)" % [t, z["mode"]], not server.prises.held(Net.my_id()) and eva["etat"] != "secourt" and _actor_events.has([int(eva["id"]), "cogne"]))


# --- L'éclairage des pièces (sim/lampes.gd, interrupteurs.gd, eclairage.gd) ---

func _lumieres() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	var vue: Node = Net.world.eclairage
	server.time = 21.0 * Clock.HOUR
	var chez := Layout.building(Layout.PLAYER_HOME)
	var piece := Layout.PLAYER_HOME * Lampes.PAR_BATIMENT
	var bouton: Dictionary = Lampes.get_room(piece)
	_goto((bouton["inter"] as Vector3) * Vector3(1, 0, 1) + (bouton["n"] as Vector3) * 0.9 + Vector3(0, 0.2, 0))
	await _wait(1.0)
	_check("chez nous, la lumiere est restee allumee", Net.lampes.has(piece) and server.interrupteurs.eclaire(_me().global_position))
	_check("de vraies lumieres autour de nous (%d)" % vue.lumieres_actives(), vue.lumieres_actives() >= 1)
	_check("on y voit pour lire", not server._gropes(1))
	await _aim(bouton["inter"])
	await _wait(0.2)
	var vise: Dictionary = _me()._looked()
	_check("on vise l'interrupteur (%s)" % vise, vise.get("kind", "") == "lamp" and int(vise.get("id", -1)) == piece)
	_me()._interact(vise, false)
	await _wait(0.6)
	_check("eteint", not Net.lampes.has(piece) and not vue._eclairees.has(piece))
	_check("on ne voit plus rien pour lire", server._gropes(1))
	Net.request("switch_lamp", [piece])
	await _wait(0.6)
	_check("rallume", Net.lampes.has(piece) and vue._eclairees.has(piece))
	_goto(Layout.doorstep(chez, 3.0))
	await _wait(0.3)
	Net.request("switch_lamp", [piece])
	await _wait(0.2)
	_check("du dehors, on ne l'atteint pas", Net.lampes.has(piece))

	# Un habitant rentre, puis se couche.
	var maison := Layout.building(SV_ALINE)
	var salon := SV_ALINE * Lampes.PAR_BATIMENT
	var paul := _passant("Test Paul", "serviable", Layout.doorstep(maison, 2.0), false, SV_ALINE)
	paul["etat"] = "pause"
	paul["parle"] = 1.0e9     # retenu dehors : à cette heure, il rentrerait de lui-même
	await _wait(3.2)
	_check("personne chez lui : eteint", not Net.lampes.has(salon))
	_tenir(int(paul["id"]), Layout.standing_spot(maison, 0))
	await _wait(5.5)
	_check("il rentre : il allume", Net.lampes.has(salon) and vue._eclairees.has(salon))
	_check("sa fenetre se voit de la rue", vue._fenetres.any(func(w: int) -> bool: return Lampes.of_window(w) == salon) or (Lampes.get_room(salon)["fenetres"] as Array).is_empty())
	paul["parle"] = 0.0
	paul["etat"] = "maison"
	paul["mode"] = "sleep"
	server.time = 24.0 * Clock.HOUR
	var couche := 0.0
	while couche < 20.0 and Net.lampes.has(salon):
		await _wait(0.5)
		couche += 0.5
	_check("il se couche : il eteint (%s, %s)" % [paul["mode"], server.interrupteurs._gens.get(SV_ALINE, {})], not Net.lampes.has(salon) or absi(hash([salon, 977])) % Lampes.OUBLI == 0)

	# Les commerces, l'hopital.
	var bouge := int(Layout.nearest_building("pharmacie", Vector3.ZERO)["id"]) * Lampes.PAR_BATIMENT
	var hopital := int(Layout.nearest_building("hopital", Vector3.ZERO)["id"]) * Lampes.PAR_BATIMENT
	_check("la nuit, la pharmacie est fermee, l'hopital veille", not Net.lampes.has(bouge) and Net.lampes.has(hopital))
	server.time = 34.0 * Clock.HOUR
	await _wait(3.2)
	_check("le matin, la pharmacie rallume", Net.lampes.has(bouge))
	server.pop.remove(int(paul["id"]))

	# La coupure : les interrupteurs restent où ils sont ; un groupe rend sa lumière à la maison.
	server.time = 46.0 * Clock.HOUR
	server.flags["courant"] = false
	server._send_clock()
	await _wait(1.0)
	_check("coupure : plus rien n'eclaire (%d)" % vue.pieces_eclairees(), vue.pieces_eclairees() == 0 and vue.fenetres_allumees() == 0 and vue.lumieres_actives() == 0)
	_check("les interrupteurs n'ont pas bouge", Net.lampes.has(piece) and Net.lampes.has(hopital))
	var etat: Dictionary = Items.new_state("groupe", server.time)
	etat.merge({"marche": true, "q": 5.0}, true)
	server.items[server.next_id] = {"type": "groupe", "pos": Layout.doorstep(chez, 1.5), "etat": etat}
	server.next_id += 1
	server.autonomie._survey()
	_check("le groupe alimente la maison %s" % [server.flags.get("alimentes", [])], server.flags.get("alimentes", []) == [Layout.PLAYER_HOME])
	await _wait(1.0)
	_check("un groupe : notre maison seule se rallume (%d)" % vue.pieces_eclairees(), vue.pieces_eclairees() == 1 and vue._eclairees.has(piece) and vue.lumieres_actives() >= 1)
	var z: Dictionary = server.pop._new_actor("zombie", Layout.doorstep(chez, 22.0))
	z["mode"] = "idle"
	_goto(Vector3(60.0, 0.2, 0.0))
	await _wait(0.8)
	server.interrupteurs._appelle()
	_check("dans la vallee noire, cette fenetre attire les morts (%s)" % z["mode"], z["mode"] == "chase" or bool(z["corps"]))
	server.pop.remove(int(z["id"]))

	# La partie reprise.
	var avant: Array = Net.lampes.keys()
	avant.sort()
	server.save()
	var relu: Dictionary = str_to_var(FileAccess.get_file_as_string(server.save_file))
	var garde: Array = relu.get("lampes", [])
	garde.sort()
	_check("la sauvegarde garde les interrupteurs (%d)" % garde.size(), garde == avant and garde.size() > 3)
	server.interrupteurs.charge(garde)
	await _wait(1.0)
	_check("et les rend", Net.lampes.size() == avant.size() and Net.lampes.has(piece))


# --- La vie de tous les jours (sim/quotidien.gd) ---

func _quotidien() -> void:
	if not _host_only():
		return
	var server: Node = Net.server
	server.time = 11.0 * Clock.HOUR
	var maison: Dictionary = Layout.buildings().filter(func(b: Dictionary) -> bool: return b.get("plan", "") == "m_moyenne")[0]
	var chez := int(maison["id"])
	_check("une maison a plusieurs pieces (%s)" % maison.get("plan", ""), maison.has("plan"))
	_goto(Layout.doorstep(maison, 5.0) + Vector3(4, 0.2, 0))
	var paul := _passant("Test Paul", "serviable", Layout.standing_spot(maison, 0), false, chez)
	paul.merge({"etat": "maison", "attente": 1.0e9}, true)
	await _wait(1.0)
	# Il va d'une place à l'autre : chacune est atteinte, dans la bonne pose, tourné comme il faut.
	var faits := 0
	var assis := 0
	var essais := 0
	var genres := {}
	for p: Dictionary in Quotidien.places(chez):
		if genres.has(p["quoi"]):
			continue
		genres[p["quoi"]] = true
		essais += 1
		paul["poste"] = p
		paul["occupe"] = 1.0e9
		paul.erase("cap")
		var t := 0.0
		while t < 9.0:
			await _wait(0.2)
			t += 0.2
			if paul["mode"] == p["mode"] and _plat_ecart(paul["pos"], p["pos"]) < 0.25 and absf(angle_difference(float(paul["yaw"]), float(p["yaw"]))) < 0.5:
				break
		if t < 9.0:
			faits += 1
			if p["mode"] == "sit":
				await _wait(0.8)
				var corps: Node = Net.world.actor_node(int(paul["id"]))
				assis += 1 if corps != null and corps._perso.assis > 0.9 else 0
		else:
			print("   place manquee : ", p["quoi"], " ", _plat_ecart(paul["pos"], p["pos"]), " ", paul["mode"])
	_check("il s'occupe partout chez lui (%d places sur %d)" % [faits, essais], faits == essais and essais >= 5)
	_check("il s'assied dans le canape ou au bord du lit (%d)" % assis, assis >= 1)
	# De lui-même, il change de place.
	paul["occupe"] = 0.0
	var avant: Vector3 = paul["poste"]["pos"]
	await _wait(1.2)
	_check("il change de place", paul.has("poste") and (paul["poste"]["pos"] as Vector3).distance_to(avant) > 0.3)

	# La nuit : au lit.
	server.time = 24.5 * Clock.HOUR
	var lit := Quotidien.bed_of(chez, int(paul["id"]))
	var t2 := 0.0
	while t2 < 14.0 and paul["mode"] != "sleep":
		await _wait(0.25)
		t2 += 0.25
	await _wait(0.6)
	var dormeur: Node = Net.world.actor_node(int(paul["id"]))
	_check("il dort dans son lit (%s, %.1f s)" % [paul["mode"], t2], paul["mode"] == "sleep" and dormeur != null and dormeur._lying and dormeur._lit == lit)
	var bassin: Vector3 = dormeur._perso.os()[0].origin
	_check("couche dessus, pas par terre (%s, matelas %s)" % [bassin, lit["lit"]["place"]], bassin.distance_to(lit["lit"]["place"]) < 0.45 and bassin.y > float((lit["lit"]["place"] as Vector3).y))
	server.time = 32.0 * Clock.HOUR
	await _wait(2.0)
	_check("le matin, il se leve (%s)" % paul["mode"], paul["mode"] != "sleep" and not dormeur._lying)

	# Au travail le jour, chez soi le soir.
	var employe := {}
	for i in 60:
		employe = _passant("Test Employe", "serviable", Layout.doorstep(maison, 2.0), false, chez)
		if Quotidien.work_of(int(employe["id"]), chez) >= 0:
			break
		server.pop.actors.erase(int(employe["id"]))
	var lieu := Quotidien.work_of(int(employe["id"]), chez)
	server.time = 34.0 * Clock.HOUR
	employe.merge({"etat": "maison", "attente": 0.0}, true)
	await _wait(1.2)
	_check("il part au travail (%s)" % Layout.building(lieu).get("kind", ""), employe["etat"] == "dehors" and int(employe.get("travaille", -1)) == lieu)
	_tenir(int(employe["id"]), Layout.standing_spot(Layout.building(lieu), int(employe["id"])))
	_goto(Layout.doorstep(Layout.building(lieu), 5.0) + Vector3(0, 0.2, 0))
	await _jusqua(func() -> bool: return employe["etat"] == "travail" and employe.has("poste"), 8.0)
	_check("il y reste, et s'y occupe (%s)" % employe["etat"], employe["etat"] == "travail" and employe.has("poste"))
	server.time = 45.8 * Clock.HOUR
	await _wait(1.2)
	_check("le soir, il rentre (%s)" % employe["etat"], employe["etat"] == "retour" and not employe.has("poste"))
	server.pop.remove(int(employe["id"]))
	server.pop.remove(int(paul["id"]))

	# Deux connaissances se croisent : elles s'arrêtent face à face, causent, et repartent.
	server.time = 34.0 * Clock.HOUR
	var ici := Vector3(-14.0, 0.2, 3.8)
	_goto(ici + Vector3(0, 0, -5.0))
	var a := _passant("Test Anne", "serviable", ici, false)
	var b := _passant("Test Bob", "serviable", ici + Vector3(1.6, 0, 0), false)
	_actor_events.clear()
	var ok_causent := false
	var t3 := 0.0
	while t3 < 20.0 and not ok_causent:
		a["bavard"] = 0.0
		b["bavard"] = 0.0
		await _wait(0.5)
		t3 += 0.5
		ok_causent = float(a.get("cause", 0.0)) > 0.0
	_check("deux personnes se mettent a causer (%.0f s)" % t3, ok_causent and int(a["avec"]) == int(b["id"]) and float(b.get("cause", 0.0)) > 0.0)
	a["cause"] = 400.0
	b["cause"] = 400.0
	await _wait(1.5)
	var vers: Vector3 = (b["pos"] as Vector3) - (a["pos"] as Vector3)
	_check("face a face", absf(angle_difference(float(a["yaw"]), atan2(-vers.x, -vers.z))) < 0.4 and absf(angle_difference(float(b["yaw"]), atan2(vers.x, vers.z))) < 0.4)
	_check("l'une parle", _actor_events.has([int(a["id"]), "cause"]) or _actor_events.has([int(b["id"]), "cause"]))
	a["bavard"] = server.time + 1.0e6
	b["bavard"] = server.time + 1.0e6
	await _wait(14.0)
	_check("puis chacun repart", float(a.get("cause", 0.0)) <= 0.0 and float(b.get("cause", 0.0)) <= 0.0)


func _plat_ecart(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


# --- À terre : tomber, être relevé, traîné ; tendre un objet ; celui qui vient après ---

func _secours() -> void:
	if not _host_only():
		return
	var srv: Node = Net.server
	var moi := Net.my_id()
	var mes: Dictionary = srv.players[Net.my_name]
	_goto(Vector3(0, 0.2, 0))
	var ami := 77
	Net.players[ami] = {"name": "Ami", "weapon": "", "dead": false, "vu": {}}
	var lui: Dictionary = srv.player_data("Ami")
	Net.states[ami] = {"pos": Vector3(0, 0.0, -1.6), "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
	Net.broadcast_players()
	await _wait(0.6)
	var me := _me()
	me.rotation.y = 0.0
	me._head.rotation.x = -0.1
	await _wait(0.3)
	_check("on vise un autre joueur", me._looked().get("kind", "") == "player" and int(me._looked().get("id", 0)) == ami)

	# Tendre ce qu'on tient.
	for it: Dictionary in Net.inventory.duplicate():
		if it["slot"] in ["main", "main2"]:
			Net.request_drop(int(it["uid"]))
	_donner("batte")
	await _wait(0.4)
	Net.request("tendre", [ami])
	await _wait(0.3)
	_check("la batte change de mains", _item("batte").is_empty() and (lui["items"] as Array).any(func(i: Dictionary) -> bool: return i["type"] == "batte"))

	# Il tombe : il n'est pas mort. On le traîne, puis on appuie, et il se relève.
	srv.damage_player(ami, 500.0, "coups")
	await _wait(0.6)
	_check("il s'effondre sans mourir", lui.has("terre") and float(lui["hp"]) > 0.0 and not Net.players[ami]["dead"] and _noticed("s'effondre"))
	_check("a terre, il ne peut plus rien demander d'autre", srv.refuses(ami, "attack") and not srv.refuses(ami, "care"))
	_check("on le voit a terre", me.get_parent()._players[ami]._gisant)
	me._head.rotation.x = -0.75
	await _wait(0.3)
	_check("couche, on le vise encore", me._looked().get("terre", false))
	Net.request("trainer", [ami])
	await _wait(0.3)
	_check("empoigne : on avance bien plus lentement", srv.a_terre.dragged_by(ami) == moi and float(Net.status["effets"]["vitesse"]) < 0.5)
	Net.request("trainer", [ami])
	await _wait(0.3)
	_check("lache", srv.a_terre.dragged_by(ami) == 0)
	Net.request("trainer", [ami])
	_goto(Vector3(8, 0.2, 0))
	await _wait(0.5)
	_check("trop loin, la prise lache", srv.a_terre.dragged_by(ami) == 0)
	_goto(Vector3(0, 0.2, 0))
	me.rotation.y = 0.0
	await _wait(0.4)
	Input.action_press("interagir")
	var debout := await _jusqua(func() -> bool: return not lui.has("terre"), 14.0)
	Input.action_release("interagir")
	_check("en appuyant longtemps, on le releve", debout and float(lui["hp"]) > 5.0 and float(lui["hp"]) < 40.0)
	await _wait(0.5)
	_check("il se releve sous nos yeux", not me.get_parent()._players[ami]._gisant)

	# A notre tour : on tombe, on est traine, et on s'acharne sur nous.
	Net.states[ami]["pos"] = Vector3(0, 0.0, -1.6)
	srv.damage_player(moi, 500.0, "coups")
	await _wait(0.8)
	_check("a terre, la vue est au sol, on n'est pas mort", me._down() and Net.health > 0 and me._head.position.y < 0.6 and not Net.players[moi]["dead"])
	srv.trainer(ami, moi)
	Net.states[ami]["pos"] = Vector3(0, 0.0, -3.0)
	await _wait(1.2)
	_check("traine, on suit (%.1f m)" % me.global_position.distance_to(Net.states[ami]["pos"]), me.global_position.distance_to(Net.states[ami]["pos"]) < 1.8)
	for i in 6:
		srv.damage_player(moi, 50.0, "coups")
	await _wait(0.6)
	_check("acheve", Net.players[moi]["dead"])
	var avant: Dictionary = mes["profil"]
	Net.request_respawn()
	await _wait(0.5)
	_check("tant que l'autre tient, il faut attendre", Net.players[moi]["dead"] and _noticed("La route est vide"))
	mes["attente"] = 0.0
	Net.request_respawn()
	await _wait(0.8)
	var ecart := absf(me.global_position.x - (Net.states[ami]["pos"] as Vector3).x)
	_check("un autre arrive par la route, a pied (%.0f m)" % ecart, not Net.players[moi]["dead"] and ecart > 150.0 and ecart < 330.0 and Net.inventory.is_empty())
	_check("ce n'est plus le meme homme", mes["profil"] != avant)

	# L'autre meurt seul au loin : on n'en sait rien.
	_notices.clear()
	lui["corps"]["cause"] = "bombe"
	srv.damage_player(ami, 500.0, "bombe")
	await _wait(0.4)
	_check("sa mort, au loin, ne s'annonce pas", Net.players[ami]["dead"] and not _noticed("est mort"))

	# Le trot.
	Net.players.erase(ami)
	Net.states.erase(ami)
	Net.broadcast_players()
	var pas := await _walk(1.5)
	me._trot = true
	var trot := await _walk(1.5)
	me._trot = false
	_check("le trot entre la marche et la course (%.1f, %.1f m)" % [pas, trot], trot > pas * 1.4 and trot < pas * 2.2)

	# Des jours après : un colis, une horde, le froid.
	srv.phase = "survie"
	var objets: int = srv.items.size()
	srv._late_event("colis")
	_check("un colis tombe", srv.items.size() >= objets + 6 and _noticed("parachute"))
	var morts: int = srv.pop.actors.size()
	srv._late_event("horde")
	_check("une file de morts arrive", srv.pop.actors.size() >= morts + 14)
	srv._late_event("helico")
	srv._late_event("froid")
	srv._win()
	await _wait(1.0)
	_check("la fin se raconte", (Net.world.hud._ending.text as String).contains("remède"))
