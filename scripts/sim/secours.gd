extends RefCounted
## Tomber sans mourir, être relevé, et qui vient après : règles pures (l'hôte : a_terre.gd).

const Traits := preload("res://scripts/traits.gd")
const Layout := preload("res://scripts/layout.gd")

const TENIR := 90.0        # secondes réelles qu'on tient à terre, sans aide
const COUP := 22.0         # ce qu'un coup de plus en retire
const PRESSER := 7.0       # secondes d'appui avant de pouvoir le remettre debout
const DEBOUT := 14.0       # points de vie une fois relevé
const PORTEE := 2.2        # d'où l'on peut appuyer ou empoigner
const LACHE := 3.6         # au-delà, celui qui traîne a lâché prise
const TENDRE := 2.6
const VU := 40.0           # on voit s'effondrer quelqu'un d'aussi loin
const TRAINE_ALLURE := 0.45
const SAIGNE_APRES := 3.0  # ce qu'une plaie sur laquelle on a appuyé perd encore, au plus (pv/h)
const RETOUR := 120.0      # secondes réelles avant qu'un autre survivant n'arrive par la route
const ARRIVEE := 240.0     # … à cette distance de ceux qui restent
## Ce dont personne ne relève quelqu'un en appuyant sur une plaie.
const SANS_RETOUR := ["soif", "faim", "froid", "poison", "infection", "septicemie", "bombe", "feu", "gaz"]


static func can_wait(cause: String) -> bool:
	return not SANS_RETOUR.has(cause)


## Une passe : "" (il tient), "releve", "meurt".
static func step(terre: Dictionary, dt: float, presse: bool) -> String:
	if presse:
		terre["presse"] = float(terre["presse"]) + dt
		return "releve" if float(terre["presse"]) >= PRESSER else ""
	terre["presse"] = maxf(0.0, float(terre["presse"]) - dt)
	terre["reste"] = float(terre["reste"]) - dt
	return "meurt" if float(terre["reste"]) <= 0.0 else ""


## On a appuyé longtemps : le sang ne jaillit plus, il coule encore.
static func pressed(corps: Dictionary) -> void:
	for w: Dictionary in corps.get("plaies", []):
		w.erase("jet")
		w["sang"] = minf(float(w["sang"]), SAIGNE_APRES)


## Celui qui arrive ensuite n'est pas le même : un autre métier, une qualité, un défaut.
static func stranger(rng: RandomNumberGenerator) -> Dictionary:
	var metiers: Array = Traits.METIERS.keys()
	var p := {"metier": metiers[rng.randi() % metiers.size()], "traits": [], "animal": "aucun"}
	var qualites := []
	var defauts := []
	for t: String in Traits.TRAITS:
		if t == "sans_animal":
			continue
		(qualites if int(Traits.TRAITS[t]["cout"]) > 0 else defauts).append(t)
	(p["traits"] as Array).append(defauts[rng.randi() % defauts.size()])
	(p["traits"] as Array).append(qualites[rng.randi() % qualites.size()])
	return Traits.sanitize(p)


## Où il débouche sur la route, à pied : à quelques minutes de "centre", du côté le plus calme.
static func arrival(centre: Vector3, morts: Array) -> Vector3:
	var best := Vector3.ZERO
	var moins := INF
	for ecart: float in [ARRIVEE, -ARRIVEE, ARRIVEE + 60.0, -ARRIVEE - 60.0, ARRIVEE - 60.0, 60.0 - ARRIVEE]:
		var x := centre.x + ecart
		if absf(x) > Layout.WORLD_X - 15.0:
			continue
		var p := Vector3(x, 0.2, 1.5)
		var n := absf(ecart) * 0.001
		for m: Vector3 in morts:
			if m.distance_to(p) < 45.0:
				n += 1.0
		if n < moins:
			moins = n
			best = p
	return best
