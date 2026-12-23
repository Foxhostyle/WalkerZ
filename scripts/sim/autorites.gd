extends RefCounted
## Ce que l'État a eu le temps de poser entre l'annonce et les bombes : un poste de contrôle à
## l'entrée de chaque ville, une tente de tri près de l'hôpital, un point d'eau devant une mairie.
## Où, et ce qui y reste : règles pures, les mêmes chez tous (autorites_view.gd les dessine).

const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")

const DELAI := 1.5             # heures après l'annonce : le temps d'arriver et de déplier
const TAILLE := {"barrage": Vector2(5.0, 3.0), "tri": Vector2(6.0, 4.0), "eau": Vector2(3.4, 2.4)}
## Ce qu'ils ont laissé derrière eux.
const LAISSE := {
	"barrage": ["gants", "piles", "lampe"],
	"tri": ["bandage", "bandage", "desinfectant", "antidouleur", "gants"],
	"eau": ["eau", "eau", "eau", "eau"],
}
const PANNEAUX := {"barrage": "CONTRÔLE SANITAIRE\nFAITES DEMI-TOUR", "tri": "TRIAGE\nPERSONNES MORDUES : ICI", "eau": "EAU POTABLE\n2 L PAR PERSONNE"}

static var _postes: Array = []


## Les postes : [{genre, pos, sens}] ; "sens" : vers la route (1 ou -1 selon z).
static func posts() -> Array:
	if not _postes.is_empty():
		return _postes
	for z: Dictionary in Layout.ZONES:
		if not Towns.est_ville(z["id"]):
			continue
		var cx: float = z["cx"]
		_ajoute(z, "barrage", cx - signf(cx) * (Towns.DEMI - 4.0))    # du côté d'où l'on vient des Tilleuls
		if z["cle"] == "hopital":
			for b: Dictionary in Layout.buildings():
				if b["kind"] == "hopital":
					_ajoute(z, "tri", Layout.doorstep(b, 0.0).x)
		if z["id"] in ["aurele", "bremont"]:
			_ajoute(z, "eau", cx)
	return _postes


## Au plus près de "x", le long de la route, là où rien ne gêne.
static func _ajoute(z: Dictionary, genre: String, x: float) -> void:
	var t: Vector2 = TAILLE[genre]
	for ecart in 60:
		for sens: float in [1.0, -1.0]:
			for cote: float in [1.0, -1.0]:
				for recul: float in [5.6, 7.6, 10.0, 13.0]:
					var c := Vector2(x + sens * ecart, cote * (recul + t.y / 2.0))
					if absf(c.x - float(z["cx"])) + t.x / 2.0 < Towns.DEMI and _libre(z, Rect2(c - t / 2.0, t)):
						_postes.append({"genre": genre, "pos": Vector3(c.x, 0.0, c.y), "sens": -cote})
						return


static func _libre(z: Dictionary, r: Rect2) -> bool:
	var batis := []
	for b: Dictionary in Layout.buildings():
		if b["zone"] == z["id"]:
			batis.append(b)
			var c: Vector3 = b["c"]
			if Rect2(c.x - float(b["w"]) / 2.0 - 0.6, c.z - float(b["d"]) / 2.0 - 0.6, float(b["w"]) + 1.2, float(b["d"]) + 1.2).intersects(r):
				return false
			var seuil := Layout.doorstep(b, 1.0)
			if r.grow(1.6).has_point(Vector2(seuil.x, seuil.z)):
				return false
	for s: Array in Towns.solides(z["id"], float(z["cx"]), batis):
		var taille: Vector3 = s[0]
		var p: Vector3 = s[1]
		if Rect2(p.x - taille.x / 2.0, p.z - taille.z / 2.0, taille.x, taille.z).grow(0.25).intersects(r):
			return false
	for p: Dictionary in _postes:
		if Rect2(Vector2(p["pos"].x, p["pos"].z) - TAILLE[p["genre"]] / 2.0, TAILLE[p["genre"]]).intersects(r):
			return false
	return true


## Ce qu'on y trouve : [[type, place]], sur la table du poste.
static func loot(p: Dictionary) -> Array:
	var out := []
	var types: Array = LAISSE[p["genre"]]
	for i in types.size():
		out.append([types[i], (p["pos"] as Vector3) + Vector3((float(i) - (types.size() - 1) / 2.0) * 0.4, table_h(p["genre"]) + 0.12, float(p["sens"]) * 0.55)])
	return out


static func table_h(_genre: String) -> float:
	return 0.76


## Les volumes sur lesquels un joueur bute : [taille, centre].
static func solids(p: Dictionary) -> Array:
	var c: Vector3 = p["pos"]
	var s := float(p["sens"])
	var out := [[Vector3(2.4, 0.76, 0.7), c + Vector3(0, 0.38, s * 0.55)]]
	if p["genre"] == "barrage":
		for dx: float in [-1.9, 1.9]:
			out.append([Vector3(1.2, 0.8, 0.45), c + Vector3(dx, 0.4, s * 1.2)])
	return out
