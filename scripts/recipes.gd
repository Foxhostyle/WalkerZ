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
##   pres      : "feu" (un feu allumé à côté, un poêle qui brûle, une cuisinière qui marche),
##               "abri" (pas sous la pluie), "courant" (un générateur qui tourne),
##               "terre" (dehors, sur de la terre nue : voir sim/garden.gd)
##   donne     : objets obtenus ; pose : objet installé par terre ; special : cas à part
##   dans      : le récipient (un des objets consommés) où le plat reste : il ne se vide pas à
##               part, c'est lui qui devient le premier objet obtenu (la soupe dans sa casserole)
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
	"cuire_riz": {"geste": "tourner", "effort": 12, "consomme": {"riz": 1, "casserole_eau": 1}, "dans": "casserole_eau", "pres": "feu", "donne": ["riz_cuit"]},
	"collecteur": {"geste": "tourner", "effort": 6, "consomme": {"bache": 1, "seau": 1}, "outil": ["lie"], "pose": "collecteur"},
	"alarme": {"geste": "tourner", "effort": 6, "consomme": {"boite_vide": 2}, "outil": ["lie"], "donne": ["alarme"]},
	"attelle": {"geste": "tourner", "effort": 8, "consomme": {"baton": 2, "bandes": 1}, "donne": ["attelle"]},
	"attelle_lien": {"geste": "tourner", "effort": 8, "consomme": {"baton": 2}, "outil": ["lie"], "donne": ["attelle"]},
	"bouillir_bandes": {"geste": "tourner", "effort": 8, "consomme": {"bandes_sales": 1}, "garde": ["casserole_eau"], "pres": "feu", "donne": ["bandes"]},
	"piles_lampe": {"geste": "tourner", "effort": 2, "consomme": {"piles": 1}, "garde": ["lampe"], "special": "piles"},
	"remede": {"geste": "tourner", "effort": 20, "consomme": {"echantillon": 1, "reactif": 1}, "outil": ["savoir", "centrifuge"], "pres": "courant", "donne": ["remede"]},
	# --- Vivre en autonomie : potager, cuisine, conserves, pêche, collets, eau ---
	"becher": {"geste": "frapper", "effort": 14, "consomme": {}, "outil": ["beche"], "pres": "terre", "pose": "parcelle", "bruit": 5.0},
	"graines_tomate": {"geste": "frotter", "effort": 6, "consomme": {"tomate": 1}, "donne": ["graines_tomate", "graines_tomate"]},
	"emincer_pdt": {"geste": "tailler", "effort": 4, "consomme": {"pomme_de_terre": 1}, "outil": ["coupe"], "donne": ["legumes"]},
	"emincer_carotte": {"geste": "tailler", "effort": 4, "consomme": {"carotte": 1}, "outil": ["coupe"], "donne": ["legumes"]},
	"emincer_chou": {"geste": "tailler", "effort": 6, "consomme": {"chou": 1}, "outil": ["coupe"], "donne": ["legumes", "legumes"]},
	"emincer_tomate": {"geste": "tailler", "effort": 3, "consomme": {"tomate": 1}, "outil": ["coupe"], "donne": ["legumes"]},
	"emincer_haricots": {"geste": "tailler", "effort": 3, "consomme": {"haricots": 1}, "outil": ["coupe"], "donne": ["legumes"]},
	"cuire_pdt": {"geste": "tourner", "effort": 8, "consomme": {"pomme_de_terre": 1}, "pres": "feu", "donne": ["pdt_cuite"]},
	"soupe": {"geste": "tourner", "effort": 12, "consomme": {"legumes": 2, "casserole_eau": 4}, "dans": "casserole_eau", "pres": "feu", "donne": ["soupe"]},
	"ragout": {"geste": "tourner", "effort": 16, "consomme": {"legumes": 2, "viande": 1, "casserole_eau": 4}, "dans": "casserole_eau", "pres": "feu", "donne": ["ragout"]},
	"bocal_legumes": {"geste": "tourner", "effort": 14, "consomme": {"bocal": 1, "legumes": 2}, "garde": ["casserole_eau"], "pres": "feu", "donne": ["bocal_legumes"]},
	"saler_viande": {"geste": "frotter", "effort": 8, "consomme": {"viande": 1, "sel": 2}, "donne": ["viande_salee"]},
	"secher_viande": {"geste": "frotter", "effort": 16, "consomme": {"viande": 1}, "pres": "feu", "donne": ["viande_sechee"]},
	"cuire_poisson": {"geste": "tourner", "effort": 8, "consomme": {"poisson": 1}, "pres": "feu", "donne": ["poisson_cuit"]},
	"fumer_poisson": {"geste": "frotter", "effort": 14, "consomme": {"poisson": 1}, "pres": "feu", "donne": ["poisson_fume"]},
	"depecer": {"geste": "tailler", "effort": 10, "consomme": {"lapin": 1}, "outil": ["coupe"], "donne": ["viande", "viande"], "risque": 0.1},
	"hamecon": {"geste": "frapper", "effort": 6, "consomme": {"clous": 1}, "outil": ["frappe"], "donne": ["hamecon"], "bruit": 6.0},
	"canne": {"geste": "tourner", "effort": 8, "consomme": {"baton": 1, "hamecon": 1, "fil": 1}, "donne": ["canne"]},
	"collet_fil": {"geste": "tourner", "effort": 6, "consomme": {"fil_fer": 1}, "donne": ["collet"]},
	"collet_corde": {"geste": "tourner", "effort": 12, "consomme": {"corde": 1}, "donne": ["collet"]},
	"filtre": {"geste": "tourner", "effort": 8, "consomme": {"bouteille": 1, "tissu": 1, "charbon": 1}, "donne": ["filtre"]},
	"filtrer": {"geste": "tourner", "effort": 6, "consomme": {}, "garde": ["casserole_eau"], "outil": ["filtre"], "special": "filtrer"},
}

## Les livres. Leur texte dit quoi poser et quel geste faire, avec les mots de tous les jours.
const LIVRES := {
	"cuisine": {"titre": "La cuisine des jours maigres", "texte": "Une boîte de conserve sans ouvre-boîte n'est pas perdue.\n\nAvec l'ouvre-boîte : pose la boîte et l'outil, puis fais tourner la molette, tour après tour.\n\nAvec un couteau : pointe sur le couvercle, et frappe du plat de la main, à petits coups secs vers le bas. On s'y coupe une fois sur quatre.\n\nSans rien : frotte longuement le couvercle sur du béton, en va-et-vient. Le sertissage s'use, c'est long et bruyant, mais ça s'ouvre.\n\nUne conserve ouverte se garde moins d'une journée.\n\nL'eau douteuse se fait bouillir : une casserole d'eau près d'un feu, et on remue en tournant, longtemps. La viande crue se cuit de la même façon, sinon elle rend malade. Le riz veut une casserole d'eau en plus, et reste dedans une fois cuit.\n\nLA CUISINIÈRE. Près d'une cuisinière qui chauffe, on cuisine comme près d'un feu, et de la rue on ne voit rien. Les plaques électriques restent froides sans courant. Celle à gaz se moque des coupures, mais sa bouteille se vide, une cuisson après l'autre, et rien ne dit ce qu'il y reste : un jour le brûleur ne s'allume plus, et il n'y a plus que le feu de bois."},
	"scout": {"titre": "Manuel du campeur", "texte": "LE FEU. Deux planches, ou deux bâtons, et de quoi allumer. Frotte l'allumette d'un va-et-vient vif. Une planche et un vieux livre prennent encore plus vite. Jamais sous la pluie. Un feu réchauffe, sèche, éclaire… et se voit de loin.\n\nLA TORCHE. Un bâton, un chiffon de tissu, un fond d'alcool fort. Enroule le tissu en tournant autour du bâton.\n\nL'EAU DE PLUIE. Une bâche, un seau, un bout de corde ou de ruban. Noue la bâche en entonnoir au-dessus du seau, en tournant. Il se remplit tout seul quand il pleut ; on y remplit ses bouteilles.\n\nLE FROID tue plus sûrement que la faim. Mouillé, on se refroidit trois fois plus vite : se sécher d'abord.\n\nLE FILTRE. Une bouteille vide, un chiffon de tissu, du charbon de bois pris dans les cendres d'un feu éteint : on tasse en tournant. Puis la casserole d'eau et le filtre : on verse en tournant. L'eau de rivière filtrée rend bien moins souvent malade ; bouillie ensuite, plus du tout. Un filtre sert six fois.\n\nLES POMPES À MAIN. Il en reste une au lotissement et une dans chaque bourg, derrière les maisons. Elles donnent sans courant une eau presque toujours bonne.\n\nLES BÛCHES. En forêt, une souche, une hache en main : trois bûches. À la scie c'est plus long, mais on l'entend deux fois moins loin. Une bûche tient un feu trois heures ; dans un poêle, six.\n\nLE POÊLE. Certaines maisons en ont un. On y met le bois, on l'allume avec une allumette, et toute la maison est tiède tant qu'il brûle. On y cuisine comme sur un feu, et de dehors on ne voit rien.\n\nSE LAVER. La crasse des jours et le sang des autres ne tuent personne, mais ils se paient : sur une peau sale, une plaie ouverte s'infecte bien plus souvent, et l'on finit par ne plus se supporter soi-même. L'eau seule rince, sans venir à bout de tout ; avec du savon, on est propre, et ça remet le cœur en place. Au robinet tant que l'eau coule, à la pompe, à la rivière, l'eau emporte aussi ce qui raidit le linge, et l'on en sort trempé : se sécher ensuite. À défaut, deux gorgées d'une bouteille font la toilette de la peau, pas celle des vêtements."},
	"bricolage": {"titre": "Bricoler sans se ruiner", "texte": "LE BÂTON. Une planche se refend à la scie, en va-et-vient réguliers : deux bons bâtons. Au couteau ou à la hache, par longs copeaux tirés dans le même sens, on n'en sort qu'un.\n\nCONDAMNER UNE PORTE, UNE FENÊTRE. Une planche se porte à deux mains : pose-la d'abord contre la porte fermée, ou contre la fenêtre, de l'intérieur. Prends ensuite le marteau en main, la boîte de clous en poche, et frappe : trois clous par planche, un coup chacun quand la main est sûre ; un débutant en tord quelques-uns. Tant qu'elle n'est que posée, elle ne retient rien, et tombe si la porte s'ouvre. Trois planches tiennent longtemps. Deux planches laissent encore voir au travers d'une fenêtre ; trois, plus rien ne passe, ni regard ni bras. Tout le quartier entendra le marteau.\n\nDÉCLOUER. Le marteau en main, côté arrache-clou : les clous viennent un à un, en grinçant, bien moins fort qu'on ne les a plantés. C'est long. La planche ressert ; un clou sur deux, à peu près, aussi. Qui a un pied-de-biche laisse le marteau : la griffe passe sous la planche, et les clous viennent plus de deux fois plus vite.\n\nLE PIED-DE-BICHE. On en trouve peu : chez le quincaillier, dans un garage, à la caserne. Une portière fermée à clé lui cède : la griffe dans la feuillure, et l'on pèse dessus, encore et encore, sans lâcher, jusqu'à ce que la serrure claque. C'est plus long que de casser la vitre, mais cela s'entend trois fois moins loin, et il ne reste pas de verre où se couper. Et dans la main, c'est une barre de fer : ce qui approche le sent passer.\n\nPOSER. Ce qu'on tient en main se pose sur une table, un comptoir, un bureau, à l'endroit qu'on regarde. L'objet y reste à vue, et chacun peut le reprendre ; un sac posé garde ce qu'il contient. Sur un plateau trop petit ou trop encombré, cela ne tient pas.\n\nLES FENÊTRES. On les ouvre de l'intérieur. Une vitre cassée laisse des dents dans le cadre : les faire tomber avant d'enjamber, ou y laisser de la peau. Un rideau tiré, et la lampe ne se voit plus de la rue.\n\nLA BATTE CLOUTÉE. Une batte, six clous, un marteau. Mêmes coups secs.\n\nL'ALARME DE FORTUNE. Deux boîtes de conserve vides liées par une corde ou du ruban, en enroulant. Posée par terre dans un passage, elle tinte quand on bute dedans."},
	"armes": {"titre": "Chasse et pêche d'autrefois", "texte": "L'ÉPIEU. Un bâton droit, un couteau. Taille la pointe par longs copeaux, toujours dans le même sens, en t'écartant du corps. Il tient à distance ce qui veut mordre.\n\nL'ÉPIEU À LAME. Un bâton, un couteau, de la corde ou du ruban adhésif. Enroule serré, en tournant, jusqu'à ce que la lame ne bouge plus. Le couteau y reste.\n\nUn coup porté fait du bruit. Ce qui entend vient voir.\n\nLA CANNE À PÊCHE. D'abord l'hameçon : un clou, un marteau, et l'on frappe à petits coups secs pour le recourber. Puis un bâton souple, du fil à coudre, l'hameçon : on noue en tournant. Au bord de l'eau, canne en main, on lance et on attend sans bouger : s'éloigner, c'est tout perdre. Un ver à l'hameçon et ça mord une fois sur deux ; l'hameçon nu, presque jamais. Le poisson mord à l'aube et au crépuscule, et boude en plein midi.\n\nLE COLLET. Du fil de fer, enroulé en nœud coulant, en tournant. À défaut, un bout de corde : c'est deux fois plus long. Il se tend sous le couvert des bois, jamais en ville. On le relève le lendemain : avant une demi-journée, rien n'a eu le temps de passer ; après deux jours et demi, un autre s'est servi.\n\nDÉPECER. Le lapin et un couteau : de longues entailles, toujours dans le même sens. Deux morceaux de viande. On s'y coupe parfois."},
	"secours": {"titre": "Gestes de premiers secours", "texte": "UNE PLAIE QUI SAIGNE se bande tout de suite : un bandage, serré, sur la partie blessée. À défaut, du tissu découpé en bandes (au couteau, par longues entailles ; à la main, c'est plus long et on en tire moins). Des feuilles de plantain ne tiennent qu'une petite plaie.\n\nAVANT DE PANSER, NETTOYER. De l'eau propre, c'est mieux que rien ; le désinfectant ou l'alcool fort, c'est mieux que tout. Une plaie sale s'infecte une fois sur deux : elle rougit, chauffe, puis suppure, et la fièvre monte.\n\nUN PANSEMENT SE CHANGE. Au bout d'une journée il est sale, plus tôt s'il a saigné ou pris la pluie. Un pansement sale fait plus de mal que pas de pansement. Les bandes sales se font bouillir : une casserole d'eau près du feu, on remue en tournant, et elles resservent.\n\nUNE MORSURE se désinfecte dans l'heure. Passé ce délai, pour ce mal-là, cela ne sert plus à rien.\n\nLES ANTIBIOTIQUES viennent à bout d'une plaie infectée en un jour. Contre la fièvre des mordus, ils ne font que gagner du temps : une demi-journée par prise.\n\nUNE PLAIE PROFONDE se recoud : fil et aiguille, sur la plaie nue et propre. Ça fait mal, ça tient. Sans points, elle suinte sous le pansement et met des semaines.\n\nLA FIÈVRE se mesure. Un thermomètre vaut mieux qu'une impression."},
	"os": {"titre": "Entorses, fractures et brûlures", "texte": "UN OS CASSÉ ne se remet pas en marchant dessus. Il lui faut une attelle : deux bâtons de part et d'autre du membre, et une bande de tissu enroulée autour en tournant, bien serrée. Un bout de corde ou de ruban adhésif fait l'affaire à la place de la bande. Avec l'attelle, comptez dix jours ; sans, un mois, et la douleur tout du long. Une côte cassée ne s'attelle pas : du repos.\n\nUNE CHEVILLE FOULÉE dégonfle en trois jours. Un bandage serré ou une attelle la tient, et on reboite moins.\n\nUNE BRÛLURE se rince à l'eau propre, longtemps, puis se couvre d'un pansement propre qu'on change chaque jour. Elle s'infecte facilement.\n\nUN ÉCLAT DE VERRE resté dans la plaie s'ôte avant tout le reste : rien ne guérit autour.\n\nLA DOULEUR fatigue et empêche de dormir. Les antidouleurs la font taire quelques heures ; ils ne guérissent rien. Dormir, manger et boire à sa faim : c'est le sommeil qui referme les plaies.\n\nSOIGNER UN AUTRE est plus facile que se soigner soi-même : on y voit, on a ses deux mains. Se panser seul un bras, c'est travailler d'une seule main.\n\nUne jambe blessée, on boite et on ne court plus. Un bras blessé, on frappe mou, on bricole lentement, on porte moins."},
	"sante": {"titre": "Bulletin municipal — eau potable", "texte": "Suite à des analyses inhabituelles sur le réseau, il est conseillé de ne pas boire l'eau du robinet sans l'avoir fait bouillir. Les personnes présentant fièvre, toux et confusion doivent rester chez elles et appeler le centre de secours.\n\nL'eau en bouteille reste sûre."},
	"animaux": {"titre": "Vivre avec son animal", "texte": "Un chien mange deux fois par jour, un chat aussi. Des croquettes, ou ce que vous mangez.\n\nUn animal qui a peur fait du bruit : le chien aboie, le chat se cache et miaule. Parlez-lui, caressez-le : il se calme. Un chien qui grogne vers une porte a senti quelque chose avant vous.\n\nUn animal affamé finit par partir chercher ailleurs."},
	"carte": {"titre": "Carte routière de la vallée", "texte": "Une seule route suit la rivière, d'ouest en est.\n\nSarcy — l'hôpital.\n   (dix minutes à pied)\nBrémont — l'usine Novalys.\n   (dix minutes à pied)\nLes Tilleuls — lotissement, épicerie.\n   (trois minutes)\nLa station des eaux.\n   (sept minutes)\nSaint-Aurèle — l'université.\n   (dix minutes à pied)\nValdor — la caserne.\n\nDe part et d'autre de la route, la forêt, puis les versants : on ne les gravit pas. La rivière coule au sud, à une centaine de pas de la chaussée ; des sentiers y descendent, et on la passe à gué."},
	"foret": {"titre": "Cueillettes d'arrière-saison", "texte": "La forêt nourrit qui sait regarder, même en novembre.\n\nLE BOIS MORT. Les branches tombées au pied des chênes et des hêtres font de bons bâtons : deux suffisent pour un feu. Elles retombent avec le vent, en un jour ou deux.\n\nLES MÛRES tardives pendent aux ronciers des lisières. Les noisettes se ramassent sous les noisetiers, au bord des bois. Les châtaignes, sous les châtaigniers : crues, elles calent ; grillées près d'un feu, en les remuant, elles nourrissent deux fois mieux. Un coin cueilli ne redonne qu'après plusieurs jours.\n\nLES CHAMPIGNONS. Un seul se mange sans crainte : le champignon à pied ventru, chapeau brun, et dessous une mousse jaune comme une éponge, jamais de lames. Celui qui porte une collerette sous un chapeau pâle, verdâtre, des lames blanches et un sac au pied : n'y touche pas. Il rend malade un jour entier, à vomir, et on en meurt de soif si l'on n'a pas de quoi boire.\n\nLE PLANTAIN pousse au bord des sentiers et dans les clairières. Ses feuilles froissées, tenues sur une petite plaie, arrêtent le sang.\n\nL'EAU DE LA RIVIÈRE est claire et traîtresse : une fois sur trois elle rend malade. La faire bouillir.\n\nSous les arbres, on vous voit de moins loin, et de moins loin encore accroupi dans les fougères. Mais les feuilles mortes craquent sous le pied, et l'eau clapote."},
	"potager": {"titre": "Le potager de famille", "texte": "LA TERRE. Une bêche, et un coin de terre nue, dehors, loin de la chaussée. Frappe du pied sur le fer, à coups secs, et retourne motte après motte : voilà une parcelle. Laisse un grand pas entre deux parcelles. En retournant la terre on met souvent des vers au jour : garde-les, le pêcheur s'en sert.\n\nSEMER. Tiens-toi devant la parcelle, la semence sur toi, et mets-la en terre. Les pommes de terre et les haricots secs se replantent tels quels. Carottes, choux et tomates viennent de graines en sachet.\n\nARROSER. Une plante boit. Verse de l'eau au pied, une gorgée après l'autre, n'importe laquelle, même douteuse. La terre arrosée sèche en un jour et demi ; la pluie fait le travail à ta place. Terre craquelée, rien ne pousse, et en deux jours tout est crevé. Terre détrempée, la maladie tache les feuilles.\n\nLE TEMPS. Par temps doux, compte quatre jours pour les haricots, cinq pour les carottes, six pour les pommes de terre et les tomates, sept pour les choux. Le froid ralentit tout : en arrière-saison, compte le double, et davantage. Une nuit de gel tue les tomates et les haricots ; les pommes de terre la supportent mal ; choux et carottes s'en moquent.\n\nRÉCOLTER quand c'est bon à prendre, pas avant : la parcelle le montre. Une plante malade ou assoiffée donne peu.\n\nGARDER DES SEMENCES. Laisse quelques pieds de carotte ou de chou en terre bien après qu'ils sont mûrs : ils montent en graine, on y perd des légumes mais on y gagne deux sachets. Pour la tomate, écrase un fruit mûr et frotte la pulpe du pouce, en va-et-vient, jusqu'à ne garder que les pépins. Mets toujours de côté une pomme de terre et une poignée de haricots."},
	"groupe": {"titre": "Groupe électrogène — notice d'emploi", "texte": "INSTALLATION. Posez le groupe DEHORS, à quelques pas du mur de la maison à alimenter : jamais plus de sept mètres. Il alimente ce bâtiment-là et lui seul : lumières, réfrigérateur, congélateur, plaques de cuisson.\n\nDANGER. NE JAMAIS FAIRE TOURNER LE GROUPE À L'INTÉRIEUR, ni dans un garage, ni porte ouverte. Ses gaz ne se voient pas et ne sentent rien. Premier signe : le mal de tête. Puis la tête tourne, puis la nausée. À ce moment-là il est presque trop tard : sortez à l'air libre, tout de suite. Qui s'endort à côté ne se réveille pas.\n\nCARBURANT. Essence ordinaire. Moteur arrêté, bidon en main, versez. Le réservoir contient trois bidons. Un bidon plein donne seize heures de marche ; le plein, deux jours.\n\nMARCHE. Lancez et coupez à la poignée. Le groupe s'entend à plus de quarante mètres, de jour comme de nuit.\n\nÉCHAUFFEMENT. Après dix heures d'affilée, le groupe cale de lui-même. Laissez-le refroidir une heure ou deux avant de relancer. Enfermé, il chauffe trois fois plus vite.\n\nENTRETIEN. Une huile noire, un moteur qui cogne et fume : vidangez sans attendre, bidon d'huile en main, moteur arrêté. Un groupe négligé tombe en panne et ne repart qu'après la vidange.\n\nÀ DÉFAUT DE POMPE. L'essence des voitures se tire au tuyau : un tuyau souple en main, un bidon, et de la patience, accroupi contre le réservoir. Une voiture sur trois est à sec."},
	"conserves": {"titre": "Conserves et soupes de ménage", "texte": "ÉMINCER. Tout légume passe d'abord au couteau : pomme de terre, carotte, chou, tomate, haricots. Pose le légume et la lame, et taille à longs traits. Un chou en donne deux parts.\n\nLA SOUPE. Deux parts de légumes émincés, une casserole d'eau pleine, un feu. Remue en tournant, longtemps. Trois bols qui tiennent au corps bien mieux que les mêmes légumes croqués crus. La soupe reste dans sa casserole : on y mange à même, bol après bol, et la casserole ne ressert qu'une fois vidée. Elle se garde un jour et demi ; tournée, on la jette, et la casserole se rince là où l'on prend son eau.\n\nLE RAGOÛT. Comme la soupe, avec un morceau de viande crue en plus dans la casserole. Quatre parts, et c'est le meilleur repas qu'on puisse faire.\n\nLA POMME DE TERRE ne se mange pas crue, les haricots secs non plus : ils rendent malade. Une pomme de terre se cuit seule près du feu, en la tournant.\n\nLE POISSON se grille près du feu en le tournant. Cru, il rend malade, et il tourne en moins d'une journée.\n\nSALER. Un morceau de viande crue, du gros sel : deux bonnes poignées. Frotte le sel sur la viande en va-et-vient, sur toutes les faces. Elle se garde dix jours et se mange telle quelle ; elle donne soif.\n\nSÉCHER, FUMER. Sans sel : la viande crue, ou le poisson, tout près du feu, et on frotte, on retourne, on essuie, en longs va-et-vient, jusqu'à ce que la chair soit sèche et dure. La viande séchée tient vingt jours, le poisson fumé quinze.\n\nLES BOCAUX. Un bocal vide, deux parts de légumes émincés, et une casserole d'eau sur le feu pour stériliser : remue en tournant jusqu'à ce que le couvercle claque. Un bocal ne se gâte pas. Le bocal vide resservira.\n\nLE FROID. Un réfrigérateur ne garde rien sans courant. Avec, la viande tient six fois plus longtemps ; au congélateur, quarante."},
	"aubrac": {"titre": "Carnet du Dr Aubrac (photocopie)", "texte": "Ce n'est pas un virus de l'air. C'est dans l'eau. Les stations de traitement le diffusent, et c'est par elles qu'on pourra l'arrêter.\n\nIl me faut : des échantillons de sang de malades conservés à l'hôpital de Sarcy ; le réactif de synthèse de l'usine Novalys, à Brémont ; la centrifugeuse de terrain de la caserne de Valdor ; et mes notes complètes, restées à l'université de Saint-Aurèle.\n\nTout réunir à la station des eaux, à l'est du lotissement des Tilleuls, au bout de la route. Là, avec du courant : centrifuger le sang avec le réactif, en remuant sans s'arrêter. Puis verser le remède dans la cuve."},
}

const LIVRES_COURANTS := ["cuisine", "scout", "bricolage", "armes", "secours", "os", "sante", "animaux", "carte", "foret", "potager", "groupe", "conserves"]


static func random_book(rng: RandomNumberGenerator) -> String:
	return LIVRES_COURANTS[rng.randi() % LIVRES_COURANTS.size()]


static func book_title(id: String) -> String:
	return LIVRES[id]["titre"] if LIVRES.has(id) else "Livre"


## Le récipient où reste ce que donne cette recette ("" : ce qu'elle donne est un objet à part).
static func vessel(r: Dictionary) -> String:
	return str(r.get("dans", ""))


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
