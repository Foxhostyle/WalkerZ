extends RefCounted
## Ce qu'on peut fabriquer, et les livres qui l'expliquent.
## Rien n'est à débloquer : tout est faisable dès la première minute si on sait quoi poser sur
## l'établi et quel geste faire. Le jeu ne montre aucune liste ; les livres, eux, se trouvent.
##
## Une recette :
##   geste     : "tourner", "frotter", "frapper", "tailler"
##   effort    : nombre de gestes à faire
##   consomme  : {type: quantité} ; pour un objet qui se compte (clous, alcool), ce sont des unités
##   outil     : usages nécessaires ("coupe", "frappe", "feu"…) ; l'outil reste, mais perd une
##               unité s'il se compte (une allumette, un tour de ruban)
##   pres      : "feu" (un feu allumé à côté), "porte" (une porte fermée, à défaut une fenêtre), "abri" (pas sous la pluie),
##               "courant" (un générateur qui tourne)
##   donne     : objets obtenus ; pose : objet installé par terre ; special : cas à part
##   risque    : chance de se couper ; bruit : distance à laquelle ça s'entend

const GESTES := ["tourner", "frotter", "frapper", "tailler"]

const RECIPES := {
	"ouvrir_ouvre_boite": {"geste": "tourner", "effort": 5, "consomme": {"conserve": 1}, "outil": ["ouvre"], "donne": ["conserve_ouverte"]},
	"ouvrir_couteau": {"geste": "frapper", "effort": 4, "consomme": {"conserve": 1}, "outil": ["coupe"], "donne": ["conserve_ouverte"], "risque": 0.25, "bruit": 6.0},
	"ouvrir_beton": {"geste": "frotter", "effort": 24, "consomme": {"conserve": 1}, "donne": ["conserve_ouverte"], "bruit": 7.0},
	"lance": {"geste": "tailler", "effort": 10, "consomme": {"baton": 1}, "outil": ["coupe"], "donne": ["lance"], "risque": 0.08},
	"lance_couteau": {"geste": "tourner", "effort": 8, "consomme": {"baton": 1, "couteau": 1}, "outil": ["lie"], "donne": ["lance_couteau"]},
	"batte_cloutee": {"geste": "frapper", "effort": 8, "consomme": {"batte": 1, "clous": 6}, "outil": ["frappe"], "donne": ["batte_cloutee"], "bruit": 14.0},
	"bandes": {"geste": "tailler", "effort": 4, "consomme": {"tissu": 1}, "outil": ["coupe"], "donne": ["bandes", "bandes"]},
	"bandes_main": {"geste": "tailler", "effort": 12, "consomme": {"tissu": 1}, "donne": ["bandes"]},
	"tissu_pull": {"geste": "tailler", "effort": 6, "consomme": {"pull": 1}, "outil": ["coupe"], "donne": ["tissu", "tissu"]},
	"baton_scie": {"geste": "frotter", "effort": 12, "consomme": {"planche": 1}, "outil": ["scie"], "donne": ["baton", "baton"], "bruit": 8.0},
	"baton_lame": {"geste": "tailler", "effort": 16, "consomme": {"planche": 1}, "outil": ["coupe"], "donne": ["baton"], "risque": 0.08},
	"torche": {"geste": "tourner", "effort": 6, "consomme": {"baton": 1, "tissu": 1, "alcool": 1}, "donne": ["torche"]},
	"feu_planches": {"geste": "frotter", "effort": 5, "consomme": {"planche": 2}, "outil": ["feu"], "pres": "abri", "pose": "feu"},
	"feu_batons": {"geste": "frotter", "effort": 5, "consomme": {"baton": 2}, "outil": ["feu"], "pres": "abri", "pose": "feu"},
	"feu_livre": {"geste": "frotter", "effort": 3, "consomme": {"planche": 1, "livre": 1}, "outil": ["feu"], "pres": "abri", "pose": "feu"},
	"bouillir": {"geste": "tourner", "effort": 10, "consomme": {}, "garde": ["casserole_eau"], "pres": "feu", "special": "bouillir"},
	"cuire_viande": {"geste": "tourner", "effort": 8, "consomme": {"viande": 1}, "pres": "feu", "donne": ["viande_cuite"]},
	"griller_chataignes": {"geste": "tourner", "effort": 6, "consomme": {"chataignes": 1}, "pres": "feu", "donne": ["chataignes_grillees"]},
	"cuire_riz": {"geste": "tourner", "effort": 12, "consomme": {"riz": 1, "casserole_eau": 1}, "pres": "feu", "donne": ["riz_cuit"]},
	"collecteur": {"geste": "tourner", "effort": 6, "consomme": {"bache": 1, "seau": 1}, "outil": ["lie"], "pose": "collecteur"},
	"barricade": {"geste": "frapper", "effort": 8, "consomme": {"planche": 1, "clous": 3}, "outil": ["frappe"], "pres": "porte", "special": "barricade", "bruit": 16.0},
	"alarme": {"geste": "tourner", "effort": 6, "consomme": {"boite_vide": 2}, "outil": ["lie"], "donne": ["alarme"]},
	"attelle": {"geste": "tourner", "effort": 8, "consomme": {"baton": 2, "bandes": 1}, "donne": ["attelle"]},
	"attelle_lien": {"geste": "tourner", "effort": 8, "consomme": {"baton": 2}, "outil": ["lie"], "donne": ["attelle"]},
	"bouillir_bandes": {"geste": "tourner", "effort": 8, "consomme": {"bandes_sales": 1}, "garde": ["casserole_eau"], "pres": "feu", "donne": ["bandes"]},
	"piles_lampe": {"geste": "tourner", "effort": 2, "consomme": {"piles": 1}, "garde": ["lampe"], "special": "piles"},
	"remede": {"geste": "tourner", "effort": 20, "consomme": {"echantillon": 1, "reactif": 1}, "outil": ["savoir", "centrifuge"], "pres": "courant", "donne": ["remede"]},
}

## Les livres. Leur texte dit quoi poser et quel geste faire, avec les mots de tous les jours.
const LIVRES := {
	"cuisine": {"titre": "La cuisine des jours maigres", "texte": "Une boîte de conserve sans ouvre-boîte n'est pas perdue.\n\nAvec l'ouvre-boîte : pose la boîte et l'outil, puis fais tourner la molette, tour après tour.\n\nAvec un couteau : pointe sur le couvercle, et frappe du plat de la main, à petits coups secs vers le bas. On s'y coupe une fois sur quatre.\n\nSans rien : frotte longuement le couvercle sur du béton, en va-et-vient. Le sertissage s'use, c'est long et bruyant, mais ça s'ouvre.\n\nUne conserve ouverte se garde moins d'une journée.\n\nL'eau douteuse se fait bouillir : une casserole d'eau près d'un feu, et on remue en tournant, longtemps. La viande crue se cuit de la même façon, sinon elle rend malade. Le riz veut une casserole d'eau en plus."},
	"scout": {"titre": "Manuel du campeur", "texte": "LE FEU. Deux planches, ou deux bâtons, et de quoi allumer. Frotte l'allumette d'un va-et-vient vif. Une planche et un vieux livre prennent encore plus vite. Jamais sous la pluie. Un feu réchauffe, sèche, éclaire… et se voit de loin.\n\nLA TORCHE. Un bâton, un chiffon de tissu, un fond d'alcool fort. Enroule le tissu en tournant autour du bâton.\n\nL'EAU DE PLUIE. Une bâche, un seau, un bout de corde ou de ruban. Noue la bâche en entonnoir au-dessus du seau, en tournant. Il se remplit tout seul quand il pleut ; on y remplit ses bouteilles.\n\nLE FROID tue plus sûrement que la faim. Mouillé, on se refroidit trois fois plus vite : se sécher d'abord."},
	"bricolage": {"titre": "Bricoler sans se ruiner", "texte": "LE BÂTON. Une planche se refend à la scie, en va-et-vient réguliers : deux bons bâtons. Au couteau ou à la hache, par longs copeaux tirés dans le même sens, on n'en sort qu'un.\n\nCONDAMNER UNE PORTE, UNE FENÊTRE. Porte fermée, une planche en travers, trois clous, un marteau : frappe à coups secs. Trois planches tiennent longtemps. Une fenêtre se cloue de la même façon, vitre entière ou non : tiens-toi contre elle, loin de toute porte. Deux planches laissent encore voir au travers ; trois, plus rien ne passe, ni regard ni bras. Tout le quartier entendra le marteau.\n\nLES FENÊTRES. On les ouvre de l'intérieur. Une vitre cassée laisse des dents dans le cadre : les faire tomber avant d'enjamber, ou y laisser de la peau. Un rideau tiré, et la lampe ne se voit plus de la rue.\n\nLA BATTE CLOUTÉE. Une batte, six clous, un marteau. Mêmes coups secs.\n\nL'ALARME DE FORTUNE. Deux boîtes de conserve vides liées par une corde ou du ruban, en enroulant. Posée par terre dans un passage, elle tinte quand on bute dedans."},
	"armes": {"titre": "Chasse et pêche d'autrefois", "texte": "L'ÉPIEU. Un bâton droit, un couteau. Taille la pointe par longs copeaux, toujours dans le même sens, en t'écartant du corps. Il tient à distance ce qui veut mordre.\n\nL'ÉPIEU À LAME. Un bâton, un couteau, de la corde ou du ruban adhésif. Enroule serré, en tournant, jusqu'à ce que la lame ne bouge plus. Le couteau y reste.\n\nUn coup porté fait du bruit. Ce qui entend vient voir."},
	"secours": {"titre": "Gestes de premiers secours", "texte": "UNE PLAIE QUI SAIGNE se bande tout de suite : un bandage, serré, sur la partie blessée. À défaut, du tissu découpé en bandes (au couteau, par longues entailles ; à la main, c'est plus long et on en tire moins). Des feuilles de plantain ne tiennent qu'une petite plaie.\n\nAVANT DE PANSER, NETTOYER. De l'eau propre, c'est mieux que rien ; le désinfectant ou l'alcool fort, c'est mieux que tout. Une plaie sale s'infecte une fois sur deux : elle rougit, chauffe, puis suppure, et la fièvre monte.\n\nUN PANSEMENT SE CHANGE. Au bout d'une journée il est sale, plus tôt s'il a saigné ou pris la pluie. Un pansement sale fait plus de mal que pas de pansement. Les bandes sales se font bouillir : une casserole d'eau près du feu, on remue en tournant, et elles resservent.\n\nUNE MORSURE se désinfecte dans l'heure. Passé ce délai, pour ce mal-là, cela ne sert plus à rien.\n\nLES ANTIBIOTIQUES viennent à bout d'une plaie infectée en un jour. Contre la fièvre des mordus, ils ne font que gagner du temps : une demi-journée par prise.\n\nUNE PLAIE PROFONDE se recoud : fil et aiguille, sur la plaie nue et propre. Ça fait mal, ça tient. Sans points, elle suinte sous le pansement et met des semaines.\n\nLA FIÈVRE se mesure. Un thermomètre vaut mieux qu'une impression."},
	"os": {"titre": "Entorses, fractures et brûlures", "texte": "UN OS CASSÉ ne se remet pas en marchant dessus. Il lui faut une attelle : deux bâtons de part et d'autre du membre, et une bande de tissu enroulée autour en tournant, bien serrée. Un bout de corde ou de ruban adhésif fait l'affaire à la place de la bande. Avec l'attelle, comptez dix jours ; sans, un mois, et la douleur tout du long. Une côte cassée ne s'attelle pas : du repos.\n\nUNE CHEVILLE FOULÉE dégonfle en trois jours. Un bandage serré ou une attelle la tient, et on reboite moins.\n\nUNE BRÛLURE se rince à l'eau propre, longtemps, puis se couvre d'un pansement propre qu'on change chaque jour. Elle s'infecte facilement.\n\nUN ÉCLAT DE VERRE resté dans la plaie s'ôte avant tout le reste : rien ne guérit autour.\n\nLA DOULEUR fatigue et empêche de dormir. Les antidouleurs la font taire quelques heures ; ils ne guérissent rien. Dormir, manger et boire à sa faim : c'est le sommeil qui referme les plaies.\n\nSOIGNER UN AUTRE est plus facile que se soigner soi-même : on y voit, on a ses deux mains. Se panser seul un bras, c'est travailler d'une seule main.\n\nUne jambe blessée, on boite et on ne court plus. Un bras blessé, on frappe mou, on bricole lentement, on porte moins."},
	"sante": {"titre": "Bulletin municipal — eau potable", "texte": "Suite à des analyses inhabituelles sur le réseau, il est conseillé de ne pas boire l'eau du robinet sans l'avoir fait bouillir. Les personnes présentant fièvre, toux et confusion doivent rester chez elles et appeler le centre de secours.\n\nL'eau en bouteille reste sûre."},
	"animaux": {"titre": "Vivre avec son animal", "texte": "Un chien mange deux fois par jour, un chat aussi. Des croquettes, ou ce que vous mangez.\n\nUn animal qui a peur fait du bruit : le chien aboie, le chat se cache et miaule. Parlez-lui, caressez-le : il se calme. Un chien qui grogne vers une porte a senti quelque chose avant vous.\n\nUn animal affamé finit par partir chercher ailleurs."},
	"carte": {"titre": "Carte routière de la vallée", "texte": "Une seule route suit la rivière, d'ouest en est.\n\nSarcy — l'hôpital.\n   (dix minutes à pied)\nBrémont — l'usine Novalys.\n   (dix minutes à pied)\nLes Tilleuls — lotissement, épicerie.\n   (trois minutes)\nLa station des eaux.\n   (sept minutes)\nSaint-Aurèle — l'université.\n   (dix minutes à pied)\nValdor — la caserne.\n\nDe part et d'autre de la route, la forêt, puis les versants : on ne les gravit pas. La rivière coule au sud, à une centaine de pas de la chaussée ; des sentiers y descendent, et on la passe à gué."},
	"foret": {"titre": "Cueillettes d'arrière-saison", "texte": "La forêt nourrit qui sait regarder, même en novembre.\n\nLE BOIS MORT. Les branches tombées au pied des chênes et des hêtres font de bons bâtons : deux suffisent pour un feu. Elles retombent avec le vent, en un jour ou deux.\n\nLES MÛRES tardives pendent aux ronciers des lisières. Les noisettes se ramassent sous les noisetiers, au bord des bois. Les châtaignes, sous les châtaigniers : crues, elles calent ; grillées près d'un feu, en les remuant, elles nourrissent deux fois mieux. Un coin cueilli ne redonne qu'après plusieurs jours.\n\nLES CHAMPIGNONS. Un seul se mange sans crainte : le champignon à pied ventru, chapeau brun, et dessous une mousse jaune comme une éponge, jamais de lames. Celui qui porte une collerette sous un chapeau pâle, verdâtre, des lames blanches et un sac au pied : n'y touche pas. Il rend malade un jour entier, à vomir, et on en meurt de soif si l'on n'a pas de quoi boire.\n\nLE PLANTAIN pousse au bord des sentiers et dans les clairières. Ses feuilles froissées, tenues sur une petite plaie, arrêtent le sang.\n\nL'EAU DE LA RIVIÈRE est claire et traîtresse : une fois sur trois elle rend malade. La faire bouillir.\n\nSous les arbres, on vous voit de moins loin, et de moins loin encore accroupi dans les fougères. Mais les feuilles mortes craquent sous le pied, et l'eau clapote."},
	"aubrac": {"titre": "Carnet du Dr Aubrac (photocopie)", "texte": "Ce n'est pas un virus de l'air. C'est dans l'eau. Les stations de traitement le diffusent, et c'est par elles qu'on pourra l'arrêter.\n\nIl me faut : des échantillons de sang de malades conservés à l'hôpital de Sarcy ; le réactif de synthèse de l'usine Novalys, à Brémont ; la centrifugeuse de terrain de la caserne de Valdor ; et mes notes complètes, restées à l'université de Saint-Aurèle.\n\nTout réunir à la station des eaux, à l'est du lotissement des Tilleuls, au bout de la route. Là, avec du courant : centrifuger le sang avec le réactif, en remuant sans s'arrêter. Puis verser le remède dans la cuve."},
}

const LIVRES_COURANTS := ["cuisine", "scout", "bricolage", "armes", "secours", "os", "sante", "animaux", "carte", "foret"]


static func random_book(rng: RandomNumberGenerator) -> String:
	return LIVRES_COURANTS[rng.randi() % LIVRES_COURANTS.size()]


static func book_title(id: String) -> String:
	return LIVRES[id]["titre"] if LIVRES.has(id) else "Livre"


## Cherche la recette que forment ces objets (types posés sur l'établi) avec ce geste.
## L'établi doit porter exactement ce qu'il faut : ni plus, ni moins.
static func find(types: Array, geste: String, Items: Script) -> String:
	for id: String in RECIPES:
		var r: Dictionary = RECIPES[id]
		if r["geste"] == geste and _fits(types, r, Items):
			return id
	return ""


## Vrai si ces objets forment au moins une recette, quel que soit le geste.
static func any(types: Array, Items: Script) -> bool:
	for id: String in RECIPES:
		if _fits(types, RECIPES[id], Items):
			return true
	return false


static func _fits(types: Array, r: Dictionary, Items: Script) -> bool:
	var reste := types.duplicate()
	for type: String in r["consomme"]:
		# Ce qui se compte en unités (clous, alcool) tient dans un seul objet ; le reste se pose
		# en autant d'exemplaires qu'il en faut (deux planches, deux boîtes vides).
		var exemplaires := 1 if (Items.TYPES.get(type, {}) as Dictionary).has("q") else int(r["consomme"][type])
		for n in exemplaires:
			if not reste.has(type):
				return false
			reste.erase(type)
	for type: String in r.get("garde", []):
		if not reste.has(type):
			return false
		reste.erase(type)
	for usage: String in r.get("outil", []):
		var trouve := ""
		for type: String in reste:
			if Items.has_tool(type, usage):
				trouve = type
				break
		if trouve == "":
			return false
		reste.erase(trouve)
	return reste.is_empty()
