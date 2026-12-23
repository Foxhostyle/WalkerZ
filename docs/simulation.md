# Walker Z — la simulation d'épidémie

*État du jeu au 23 décembre 2026. Ce document dit ce que le jeu simule, comment on y joue, ce qui a été vérifié et ce qui ne l'a pas été. La dernière partie contient les recettes : ne pas la lire si tu veux les découvrir en jouant.*

| | |
|---|---|
| ![La fiche de personnage](simulation/fiche.jpg) | ![Le sac et l'établi](simulation/inventaire.jpg) |
| ![Des voisins, chez eux](simulation/habitant.jpg) | ![La rue, le soir de l'annonce](simulation/panique.jpg) |
| ![Une rue de Saint-Aurèle](simulation/ville.jpg) | ![Une maison à plusieurs pièces](simulation/ville_interieur.jpg) |
| ![Sarcy](simulation/ville_sarcy.jpg) | ![Une pharmacie](simulation/ville_pharmacie.jpg) |
| ![Le sous-bois](simulation/foret-sous-bois.jpg) | ![La rivière](simulation/foret-riviere.jpg) |
| ![Un placard ouvert](simulation/fouille.jpg) | ![Le panneau de santé](simulation/sante.jpg) |
| ![Un groupe de morts](simulation/horde.jpg) | ![Une fenêtre brisée, une autre barricadée](simulation/fenetre.jpg) |
| ![Ce qu'on sait faire, et le moral](simulation/savoir.jpg) | ![Un potager](simulation/potager.jpg) |
| ![Un groupe électrogène devant une maison éclairée](simulation/generateur.jpg) | ![Une rue le soir](simulation/soir.jpg) |
| ![Un autre joueur, son sac et sa lampe](simulation/joueur.jpg) | |

*Images calculées sans carte graphique, en rendu logiciel.*

## Le déroulé d'une partie

| Moment | Ce qui se passe |
|---|---|
| **Jour 1, 7 h** | Une journée ordinaire au lotissement des Tilleuls. Les habitants sortent, l'épicerie vend (on paie avec l'argent du métier), l'eau et le courant marchent. Une partie des habitants est déjà malade sans le savoir : c'est dans l'eau du robinet. |
| **Jour 1, dans la journée** | La radio parle de fièvres, puis d'agressions à l'hôpital. |
| **Jour 1, 18 h** | La sirène, puis l'annonce. Les magasins ne vendent plus : on se sert. Les gens fuient par la route, se barricadent ou pillent. Les malades meurent dans la soirée et la nuit, et se relèvent. |
| **Jour 2, midi** | Le bombardement, une heure et demie : maisons et magasins tombent en ruine, ce qu'ils contenaient est en grande partie perdu. Plus d'eau, plus de courant. |
| **Ensuite** | La survie. Le carnet du Dr Aubrac (une photocopie traîne au lotissement et à l'hôpital) dit quoi réunir : des échantillons à l'hôpital de Sarcy, un réactif à l'usine de Brémont, une centrifugeuse à la caserne de Valdor, ses notes à l'université de Saint-Aurèle. Tout se rassemble à la station des eaux, à l'est des Tilleuls : il faut de l'essence pour le générateur, fabriquer le remède, le verser dans la cuve. Après ça, plus aucun mort ne se relève. |

Une heure de jeu dure deux minutes ; une journée, quarante-huit. Dormir fait passer le temps douze fois plus vite, à condition que tous les joueurs dorment.

La vallée fait un peu plus de deux kilomètres de long et 240 mètres de large, le long d'une seule route : Sarcy, Brémont, les Tilleuls, la station, Saint-Aurèle, Valdor. Une carte routière traîne dans la maison de départ.

**Les villes.** Chacune a sa grand-rue, ses rues arrière et transversales, ses trottoirs, ses jardins clos, ses voitures garées et ses épaves en travers. Sarcy vit autour de l'hôpital (pharmacie, école), Brémont autour de l'usine (maisons ouvrières, entrepôts, quincaillerie), Saint-Aurèle autour de l'université (immeubles bas, supérette), Valdor autour de la caserne (mairie, police, station-service). Vingt genres de bâtiments, chacun avec son butin logique ; les maisons ont plusieurs pièces et ce qu'on y trouve dépend de la pièce. 146 bâtiments et environ 340 habitants en tout.

**La forêt et la rivière.** Entre les lieux, la forêt : chênes, hêtres, bouleaux, châtaigniers, épicéas, pins, rochers et souches. Les troncs arrêtent, le couvert cache (les morts y voient moitié moins loin), il y fait plus sombre et les pas dans les feuilles s'entendent davantage. Deux sentiers la traversent. Au sud coule la rivière, qu'on passe à pied, plus vite aux gués : on y boit et on y remplit ses bouteilles, à ses risques tant que l'eau n'a pas bouilli. On y ramasse du bois mort, des mûres, des noisettes, des châtaignes, du plantain et deux champignons dont un rend malade ; un livre du jeu dit lequel. Tout repousse en un à quatre jours.

## Ce que le jeu simule

- **Le corps.** Faim, soif, fatigue, température (air, pluie, vêtements, abri, feu), blessures, intoxication (eau douteuse, viande crue, nourriture avariée), rhume. Rien n'est chiffré à l'écran : le jeu dit « Tu as soif », « Tu grelottes », « La plaie est chaude et te lance ». Un thermomètre, ou le trait Secouriste, donne des mots plus précis.
- **La morsure.** Elle ne condamne pas à coup sûr. Désinfecter tôt réduit beaucoup le risque. Si l'infection prend, les antibiotiques la ralentissent sans la guérir ; seul le remède guérit. Un joueur qui meurt laisse un corps qui se relève.
- **Les blessures.** Onze parties du corps (tête, cou, torse, bras, mains, jambes, pieds) et dix genres de blessure : égratignure, griffure, coupure, lacération, morsure, éclat de verre, brûlure, contusion, entorse, fracture. Chacune saigne, fait mal et guérit à son rythme, d'un jour pour une égratignure à plus d'un mois pour une fracture (on remarche en boitant bien avant). Une jambe blessée fait boiter et empêche de courir ; un bras blessé affaiblit les coups, allonge les gestes de fabrication et réduit ce qu'on porte ; la douleur fatigue et gâche le sommeil.
- **Les soins.** Nettoyer (désinfectant, alcool, à défaut de l'eau propre), panser (bandage, bandes de tissu, plantain), recoudre une plaie profonde au fil, poser une attelle sur une fracture ou une entorse, prendre un antidouleur. Un pansement se salit en moins d'un jour : il faut le changer, et faire bouillir les bandes sales avant de les reposer. Une plaie sale s'infecte, donne de la fièvre et peut tuer ; les antibiotiques guérissent cette infection-là, pas celle des morts. On soigne mieux un autre que soi-même. Tout se lit et se fait dans l'onglet Santé de l'inventaire, sur une silhouette, en mots.
- **Les vêtements protègent.** Blouson de cuir, gants, jean épais, bottes, casque, et un peu la veste, le pull et le bonnet : un coup arrêté ne laisse qu'un bleu, et le vêtement s'abîme.
- **L'eau.** Le robinet contamine tant qu'il coule. L'eau de pluie et de rivière se boit bouillie.
- **Le bruit et la vue.** Courir, frapper, scier, clouer, tousser, un chien qui aboie : tout s'entend de plus ou moins loin. La nuit et dans le brouillard les morts voient moins loin, mais une lampe allumée se voit de très loin. S'accroupir rend discret.
- **Les morts.** Ils ne se ressemblent pas : la plupart traînent, quelques-uns sont vifs les premières heures, d'autres rampent ; plus ou moins solides, plus ou moins sourds. Ils se dégradent en quatre jours (plus lents, sens émoussés, plus fragiles). Un coup à la tête vaut presque deux coups au torse ; les coups aux jambes finissent par le faire ramper ; abattu autrement qu'à la tête, il peut n'être que sonné et se relever. Les corps restent au sol.
- **Les groupes.** Un mort qui s'excite entraîne ses voisins. Sans proie, ils se resserrent et dérivent le long de la route. Un grand bruit (explosion, générateur, vitre, cri, chien) les déplace de loin, même là où aucun joueur ne regarde. Un mort qui a perdu sa proie va là où il l'a vue en dernier, puis cherche. À plusieurs, ils enfoncent une porte plus vite.
- **Les portes.** On les ferme, les morts les enfoncent, des planches clouées les font tenir plus longtemps.
- **Barricader.** Une planche se pose d'abord contre la porte fermée ou la fenêtre : elle ne tient pas encore, se reprend à la main et tombe si l'on ouvre la porte. Puis, marteau en main et clous sur soi, on cloue : trois clous par planche, un coup après l'autre (plus vite avec la pratique), chaque coup s'entend de la rue ; un débutant tord parfois un clou. Trois planches au plus. Une fenêtre se barricade de l'intérieur.
- **Déclouer.** Marteau en main, les clous viennent un à un, lentement et bruyamment ; un sur deux ressort droit. Au dernier, la planche revient dans les mains. Sans outil, rien ne vient.
- **Les morts en nombre ne se superposent plus.** Deux morts trop proches se repoussent : ils s'entassent devant une porte, ceux de derrière s'arrêtent et cherchent sur place.
- **Poser sur un meuble.** Ce qu'on tient se pose sur une table, un comptoir, un bureau, un établi, là où l'on regarde ; l'objet reste à vue, se reprend, et suit la table qu'on pousse.
- **La cuisinière.** Chaque maison en a une. Électrique (une sur deux) : elle chauffe tant que la maison a du courant, réseau ou groupe. À gaz : elle marche après la coupure, jusqu'à la bouteille vide (six à quatorze cuissons). On y cuit et on y fait bouillir comme sur un feu ; son four se fouille. Poêles et pompes ne se traversent plus.
- **Les fenêtres.** 539 vraies fenêtres, les mêmes chez tous. On voit à travers, les morts aussi. On les ouvre de l'intérieur, on les brise (ça s'entend à trente mètres), on les enjambe lentement ; passer sans dégager le verre entaille le plus souvent. Les morts cognent à la vitre derrière laquelle ils ont vu quelqu'un, la brisent et passent. On les barricade comme une porte, jusqu'à trois planches, qui bouchent aussi la vue. Un rideau se tire.
- **Pousser les meubles.** Chaque meuble pèse son poids, du chevet (9 kg) au frigo (95 kg). On le pousse ou on le tire en le regardant, d'autant plus lentement qu'il est lourd, et ça racle : les morts l'entendent. Les plus lourds demandent d'être deux. Il garde ce qu'il contient. Devant une porte, il l'empêche de s'ouvrir et la fait tenir plus longtemps ; les morts finissent par le repousser ou le briser. Sa place est la même chez tous et reste après une relance.
- **Lancer.** Ce qu'on tient se lance, plus ou moins loin selon son poids et sa force. Une bouteille éclate et s'entend de loin : les morts vont vers le bruit. Un objet lourd blesse un peu. Le reste retombe et se ramasse.
- **Les corps tombent.** Un mort abattu ou sonné s'effondre selon le coup reçu (onze parties articulées, moteur physique Jolt), puis se fige. La chute n'est qu'un habillage propre à chaque joueur : la place du corps, celle qu'on vise et qu'on fouille, est décidée par l'hôte.

![Deux morts effondrés devant une façade](simulation/chute.jpg)
![Une armoire poussée devant la porte](simulation/barrage.jpg)

- **Les meubles.** Le butin est rangé là où il serait : nourriture au placard et au frigo, linge dans l'armoire, petits objets dans le chevet, outils à l'atelier ; un peu reste à vue. Fouiller prend du temps (le contenu se découvre objet par objet, plus lentement dans le noir) et fait du bruit. On peut y ranger ses affaires. Il faut rester devant : en s'éloignant, le meuble se referme. Les pillards se servent aussi dans les meubles, et une bombe détruit l'essentiel de ce qu'ils contiennent. Pendant la fouille, la porte ou le tiroir se voit ouvert chez tous. Le dessous de l'évier et du lit, les voitures (une sur deux est fermée à clé : il faut briser la vitre, et ça s'entend) et les corps au sol se fouillent aussi ; un mort porte ce que portait la personne. En magasin, avant l'annonce, ce qui est en rayon se paie.
- **Le froid.** Tant qu'il y a du courant, le frigo garde la nourriture six fois plus longtemps et le congélateur quarante fois. Sans courant, porte fermée, elle s'y gâte un peu plus vite qu'à l'air.
- **Le courant chez soi.** Un groupe électrogène (rare : quincaillerie, caserne ; trop lourd pour un sac, il se porte à deux mains) posé près d'un bâtiment lui rend le courant : frigo, congélateur, lumières. Il boit de l'essence, qu'on tire aussi des voitures avec un tuyau et un bidon, s'entend de loin et attire, cale s'il tourne trop longtemps, casse sans vidange. Enfermé dans une pièce, ses gaz tuent : le jeu dit seulement « Tu as mal à la tête ».
- **Les lumières.** Tant qu'il y a du courant, les lampadaires s'allument le soir. Chaque pièce de chaque bâtiment (415) a son plafonnier et son interrupteur, au mur près de l'entrée : on appuie, tout le monde voit la pièce changer. Les habitants allument en rentrant et éteignent en partant ou en se couchant ; les commerces suivent leurs horaires, l'hôpital, la police, la caserne et la station veillent toute la nuit. À la coupure tout s'éteint, mais les interrupteurs restent où ils étaient : un groupe électrogène rallume les pièces qu'on avait laissées allumées. La nuit, fouiller ou lire demande une pièce éclairée, une lampe ou un feu. Dans la vallée noire, une fenêtre éclairée attire les morts ; un rideau tiré ou des planches la cachent. La nuit dehors dépend de la lune et du temps.
- **Manger sans magasin.** Un potager : bêcher, semer, arroser, récolter, garder des graines ; quatre à sept jours de pousse par beau temps, rien quand il fait trop froid, le gel tue haricots et tomates. La pêche à la canne au bord de la rivière, des collets en forêt relevés le lendemain. Soupe et ragoût nourrissent mieux que leurs ingrédients ; viande salée ou séchée, poisson fumé et bocaux se gardent des jours.
- **L'eau et le feu après la coupure.** Cinq pompes à main, un filtre de fortune puis l'ébullition, un jerrican. Un poêle à bois dans une maison sur trois : il faut le nourrir de bûches, fendues sur les souches à la hache ou à la scie.
- **Les savoir-faire.** Douze (se battre avec un objet lourd, une lame ou les poings, menuiserie, cuisine, secours, couture, cueillette, discrétion, endurance, force, fouille). Ils viennent en faisant, lentement et de moins en moins vite, et s'érodent après des jours sans pratique. Ils changent le nombre de gestes, la qualité de ce qu'on fabrique, l'usure des armes, les coups, les soins, la fouille, le bruit, le souffle et le portage. Le métier et les traits donnent un niveau de départ. L'onglet Savoir le dit en mots.
- **Les livres se lisent.** Page à page, à la lumière, à l'arrêt, pas quand on souffre trop. Un livre ne montre que ce qu'on en a lu, et double ce qu'apprend la pratique du savoir-faire dont il parle.
- **Le moral.** Panique devant les morts, dans le noir, à la vue du sang : la visée et les gestes tremblent, la vue se resserre, le souffle raccourcit. Abattement sous la pluie, avec des corps dans la maison, à voir mourir quelqu'un, à manger toujours la même chose froide ; ennui à rester enfermé. Ce qui réconforte : un feu, un repas chaud, la radio tant qu'elle émet, lire, la compagnie d'un joueur ou de son animal, un lit au sec ; l'alcool et le tabac aussi, avec leur note. On s'habitue aux morts avec le temps.
- **Les habitants.** Chacun a une maison, un état de santé et un comportement. Ils ne prennent corps que près des joueurs ; le reste est calculé comme des données, pour que toute la vallée vive.
- **Leur journée, avant l'annonce.** Chez eux ils changent de place : le canapé, la cuisine, la fenêtre, l'établi ; ils dorment dans leur lit. Un peu moins de la moitié travaille à deux pas, les autres sortent faire un tour ou une course ; chacun a ses heures et son pas, et tous sauf quelques-uns sont rentrés vers vingt heures. Ceux qui se croisent se saluent ou s'arrêtent pour causer.
- **Leur parler, les frapper.** Celui à qui l'on parle s'arrête, se tourne et écoute tant qu'on reste devant lui ; s'il fuit, il crie sans s'arrêter. Un coup le pousse et le fait crier. Selon son caractère il court s'enfermer chez lui ou rend les coups, poing armé d'abord : on peut reculer à temps. Mal en point, il fuit toujours. Ceux qui ont vu s'enfuient ou viennent aider, et s'en souviennent. Une arme à feu pointée fait lever les mains et reculer ; un coup de feu vide la rue.
- **Les survivants.** Après l'annonce, ceux qui se terrent vivent vraiment : ils mangent et boivent ce qu'il y a dans leurs meubles (la maison se vide), clouent leurs fenêtres puis leur porte avec les planches qu'ils ont, s'enferment, sortent chercher à manger chez les voisins et dans les commerces quand ils n'ont plus rien (ce qu'ils prennent manque là-bas), rejoignent des voisins quand ils restent seuls, partent après trop de sorties vides, meurent de faim, de maladie ou d'une morsure qu'ils cachent. Leur bruit et leur lumière les trahissent comme le joueur : une fenêtre éclairée la nuit se voit de la rue, et une maison de survivants peut tomber sans que personne n'y soit pour rien.
- **Leur caractère.** Chacun naît serviable, méfiant, apeuré, hostile ou désespéré. Frapper à une porte fermée : on répond ou non. Entrer sans frapper, se servir sous leurs yeux, arriver couvert de sang ou une arme à la main : ils avertissent, s'en souviennent, fuient ou frappent. La confiance envers chaque joueur monte et baisse selon ses actes et ne se lit que dans le ton. Tendre un objet (F, l'objet en main) : ils prennent ce dont ils ont besoin, remercient, rendent quelque chose ou disent une chose vraie (où trouver une clé, une arme, un commerce pas encore pillé). Les mains vides, F fait signe : un habitant en confiance suit un moment, garde la maison, puis rentre. Qui a perdu un proche par la main d'un joueur le tient pour un ennemi. Un désespéré en deuil peut en finir.
- **Les animaux.** Un chien ou un chat choisi à la création. Il a faim (croquettes, viande), il a peur des morts qu'il sent avant toi, il fait du bruit quand il a peur ou faim, et il part s'il n'est pas nourri.
- **La faune sauvage.** Des chevreuils (par deux ou trois), des lapins et des corbeaux vivent dans les bois de la vallée, des rats autour des maisons. Chaque espèce a sa distance de fuite : un chevreuil lève la tête et détale à une trentaine de mètres d'un homme debout, à quinze d'un homme accroupi, et fuit aussi les morts ; un lapin part à une dizaine de mètres, un rat ne bouge qu'au dernier moment, un corbeau s'envole en croassant. Un coup de feu fait fuir tout ce qui l'entend. Une bête se tue au fusil, au pistolet ou, de près, à la main (un rat, un lapin pris dans les jambes) ; touchée sans être tuée, elle détale, saigne et tombe plus loin, dans la direction de sa fuite. Morte, elle reste au sol : un lapin, un rat ou un corbeau se ramasse et se prépare comme le reste ; un chevreuil, trop lourd, se dépèce sur place avec une lame (six morceaux de viande et du sang jusqu'aux coudes) et ne vaut plus rien au bout d'un jour et demi. Les rats prolifèrent après la chute ; les corbeaux viennent là où des corps traînent dehors. Les bêtes tuées sont remplacées lentement, loin des joueurs. Seules celles qui sont à moins de 70 m d'un joueur sont dessinées.
- **La mort d'un joueur.** Tout joueur qui meurt laisse un corps, de quoi qu'il soit mort. Ce qu'il tenait lui échappe des mains ; ses poches, ses vêtements et son sac plein restent sur lui, et le corps se fouille. Il ne se relève que si le mal des morts l'avait pris, ou si une morsure fraîche allait le lui donner.
- **Le pied-de-biche.** Rare (quincaillerie, garage, caserne). Une arme lourde, qui arrache les clous plus de deux fois plus vite que le marteau et force la portière d'une voiture fermée à clé : plus long que briser la vitre, bien moins bruyant, sans verre.
- **La propreté.** La crasse vient en trois jours, plus vite à l'effort ; le sang vient des coups portés, des morts abattus, des cadavres fouillés et de ses propres plaies, sur la peau et sur les vêtements. Sale, une plaie ouverte s'infecte plus souvent et le moral baisse, bien plus vite couvert de sang. On se lave à l'évier tant que l'eau coule, à la pompe ou à la rivière (le linge avec, et l'on en sort trempé), sinon avec du savon ou un fond de bouteille. L'eau seule rince, le savon lave. Tout se lit en mots.
- **Soupe, ragoût, riz.** Ils cuisent et restent dans la casserole, où l'on mange part après part ; elle ressert une fois vidée ou rincée.
- **Serrures et clés.** En vie normale, les commerces sont fermés à clé hors de leurs heures, les lieux publics le soir, les maisons quand leurs habitants sont sortis et la nuit. À l'annonce, une partie des commerçants ferment ; ceux qui se terrent s'enferment, une bonne moitié de ceux qui fuient ferment derrière eux. La maison des joueurs et les lieux du remède ne se ferment jamais seuls. La clé de la maison pend près de la porte ; les habitants ont souvent la leur en poche, un double traîne chez eux ou sous le comptoir. Sans clé : le pied-de-biche (long, s'entend de la rue, la serrure est perdue), des coups sur la porte (plus bruyant, la porte est perdue) ou la fenêtre. Les morts enfoncent une porte fermée à clé comme une autre.
- **Les alarmes.** Certains commerces en ont une : une effraction la déclenche tant qu'il y a du courant, et elle fait venir les morts de loin. Certaines voitures aussi (vitre brisée, portière forcée), tant que la batterie tient.
- **Les voitures se conduisent.** Les voitures garées, pas les épaves ni l'ambulance ; quatre places. Il faut la clé (dans la maison voisine, parfois dans la voiture) ou trouver les fils, une lame sur soi : affaire du savoir-faire « mécanique ». Certaines sont en panne ou ont la batterie à plat. L'essence baisse en roulant ; un bidon refait le plein. Le moteur s'entend de loin, plus encore quand on va vite. Un mur abîme la voiture puis blesse ses occupants ; un mort se fauche avec de l'élan, et la voiture s'use. L'hôte décide de la position ; la voiture reste où on la laisse.
- **Les armes à feu.** Rares : poste de police, caserne, quelques maisons. Pistolet et fusil de chasse (deux mains), munitions comptées, rechargement, enrayement. La panique, la fatigue, la douleur et la course écartent le tir ; s'accroupir et le savoir-faire « tir » le resserrent. Un coup de feu s'entend d'un bout à l'autre d'une ville.
- **Les objets.** Nourriture qui se gâte, quantités (gorgées, parts, allumettes), armes qui s'usent et cassent, pile de lampe qui se vide, torche qui se consume.
- **Ce qu'on porte.** On ne range que dans ce qu'on a sur soi : les deux poches du pantalon, celles de la veste, les compartiments d'un sac. Sans sac, il reste deux mains et ses poches. Cinq modèles de sacs traînent dans la vallée (banane, sac d'écolier, sac de sport, sac de randonnée, sac militaire à la caserne), chacun avec ses compartiments. Les objets longs (batte, hache, planche, lance) se tiennent en main, se glissent sous les sangles d'un grand sac, ou, pour les plus courts, dans un sac de sport. Un sac posé garde ce qu'il contient : un autre peut le reprendre tel quel. Retirer sa veste emporte ce qu'elle a dans les poches. À la mort, le sac tombe plein. On frappe avec l'arme qu'on tient, de l'une ou l'autre main. La hache, une planche, un grand sac tenu à la main et tout ce qui pèse cinq kilos ou plus prennent les deux mains ; deux planches se portent en fagot, les bras pleins. Les autres joueurs voient ton sac, ce que tu tiens, ta lampe allumée, ta boiterie.
- **Le poids.** Chaque objet pèse son poids, une bouteille s'allège à mesure qu'on la boit. Ce qu'on porte ralentit et coupe le souffle peu à peu, sans jamais bloquer net ; un bon sac à dos soulage, ce qu'on tient à bout de bras pèse davantage. Le jeu le dit en mots (« Ton sac te scie les épaules »), l'infobulle d'un objet aussi (« léger », « lourd »).
- **Les morts contre une voiture.** Assis dedans, on n'est pas à l'abri : un mort contre la carrosserie cogne les vitres, qui cèdent, puis atteint l'occupant. Une voiture qui roule le laisse sur place.
- **Ce qu'on ne peut pas faire.** Mort, endormi ou assis en voiture, l'hôte refuse ce qui est impossible dans cet état. La main ne passe ni un mur, ni une porte close, ni une vitre entière : on ne ramasse, ne soigne et ne pose qu'à portée réelle.
- **La météo.** Clair, couvert, pluie, brouillard, qui s'enchaînent (il ne pleut pas d'un ciel clair ; le brouillard est du matin) : elle change la température, la visibilité, le bruit des pas et remplit les collecteurs.

### Ce que l'audit de réalisme a changé (23 décembre)

- **À terre.** À plusieurs, un coup de trop ne tue pas : on s'effondre, et l'on tient environ une minute et demie. Un ami appuie sur la plaie quelques secondes et vous relève, très faible ; il peut d'abord vous traîner à l'abri. S'acharner sur quelqu'un à terre l'achève. La soif, le froid, la maladie, une bombe ou un accident en voiture tuent sans délai. Seul, on meurt aussitôt.
- **Après la mort, quelqu'un d'autre.** Un inconnu (métier et traits tirés au sort, les mains vides) arrive à pied par la route, à quelques minutes de marche ; s'il reste quelqu'un debout, il faut deux minutes avant qu'il n'arrive. Une mort au loin ne s'annonce plus : on la découvre.
- **L'allure.** On marche vraiment (2,1 m/s), on trotte (3,6) ou l'on court (6). Un nom ne se lit que de près.
- **Corps à corps.** Un mort agrippe avant de mordre ; on le repousse, un équipier peut le tirer de là. Un coup touche un mort, pas tous. Une balle dans la tête tue presque toujours. Une porte tient bien plus longtemps. Les balles se garnissent une à une, une arme vide sert de crosse.
- **Le corps.** Le froid tue. Une artère touchée se vide en une minute ou deux : appuyer, bander encore, ou un garrot (corde) qu'on ne laisse pas des heures. L'amanite et la conserve ratée tuent à retardement. Un feu dans une maison enfume et asphyxie. On ne dort que fatigué, mais partout : lit, canapé, voiture, sol, plus ou moins bien.
- **Les gens.** Ce qu'on fait se sait par ceux qui l'ont vu et le racontent. Chez eux, avant l'annonce, on est un intrus. À l'annonce, une famille décide ensemble. Devant un mort, certains restent figés, d'autres s'approchent ; certains viennent aider. Les deuils sont accordés à qui est mort.
- **L'épidémie.** Quelques malades dès le matin ; le risque du robinet monte dans la journée ; les rayons se vident après l'alerte ; postes de tri, barrages et citernes abandonnés à l'entrée des villes ; ordre d'évacuer avant les bombes, et l'avion s'entend avant sa bombe ; la lumière vacille et l'eau crache avant la coupure. Le téléphone reçoit les alertes, perd le réseau, puis sa batterie.
- **Le remède.** Ses éléments n'apparaissent qu'à l'annonce, rien ne peut plus les détruire.
- **La forêt.** Le chevreuil sort à l'aube et au crépuscule, sent sous le vent (il vient de l'ouest), prend un homme immobile pour une souche ; blessé, il laisse des gouttes de sang. Le dépecer prend du temps. Une souche ne se débite qu'une fois ; mûres, noisettes et châtaignes ne reviennent pas ; les champignons sortent après la pluie. Un collet sur cinq prend, la pêche rend trois fois moins, une bûche dure une heure et demie. Après la pluie, le bois fume sans prendre. La rivière trempe. La lune a ses phases.
- **Des jours après.** Un hélicoptère qui passe, un colis parachuté, une file de morts, une vague de froid, à intervalles. Verser le remède donne un épilogue qui raconte cette partie-là.

Les valeurs sont réglées au jugé : voir « Ce qui n'a pas été vérifié ».

## Le personnage

Dans le menu, **Personnage** ouvre la fiche : un métier (objets et argent de départ, un savoir-faire), des traits qui coûtent des points, des défauts qui en rendent (quatre au plus), un animal. Tout a un effet en jeu.

## Fabriquer

`Tab` ouvre l'inventaire (mains, vêtements, poches, sacs) et l'établi. Chaque joueur trouve son sac d'écolier par terre chez lui, avec dedans ce que son métier lui donne et qui ne tient pas dans ses poches : il s'enfile en le ramassant. Clic droit sur un objet : « Poser sur l'établi ». Quand ce qui est posé permet quelque chose, on fait le geste à la souris dans le cadre, bouton gauche enfoncé :

| Geste | Mouvement |
|---|---|
| Tourner | des cercles |
| Frotter | des va-et-vient |
| Frapper | des coups secs et courts |
| Tailler | de longs traits |

Le jeu ne dit jamais quelle recette existe ni quel geste faire. Tout est faisable dès la première minute si on sait quoi poser et quoi faire ; les livres trouvés dans les maisons l'expliquent avec des mots de tous les jours. Certaines choses se font près d'un feu, d'une porte, à l'abri, ou avec du courant.

## Touches

| Touche | Effet |
|---|---|
| ZQSD / flèches | Marcher |
| C | Prendre ou quitter le petit trot (on le tient plusieurs minutes) |
| Maj | Courir (le souffle s'épuise : il s'entend, aucune barre ne le montre) |
| Clic droit, V | Repousser à deux mains un mort trop près, ou se dégager quand il agrippe |
| Espace | Sauter |
| Ctrl | S'accroupir |
| Clic gauche | Frapper (viser haut touche la tête ; un mort à terre se frappe en visant vers le bas) |
| E | Agir : ramasser, ouvrir, fouiller un meuble, ouvrir une fenêtre ou en dégager le verre, appuyer sur un interrupteur, dormir, boire au robinet, parler, fouiller une voiture ou un corps, bêcher/semer/récolter une parcelle ; accroupi : sous le lit ou l'évier |
| F | L'autre action : remplir une bouteille, dire à son animal de rester, enjamber une fenêtre ouverte ou brisée, tirer le rideau, lancer ou couper un groupe électrogène (essence ou huile en main : faire le plein, la vidange), déclouer une planche avec un marteau |
| X | Échanger ce qu'on tient d'une main à l'autre |
| F (suite) | Planche en main devant une porte fermée ou une fenêtre : la poser contre ; marteau en main : clouer ou arracher les clous (tenir) ; devant une table avec quelque chose en main : poser dessus |
| F (portes, voitures) | Tourner le verrou ou la clé ; pied-de-biche en main, tenu : forcer. Devant une voiture : monter ; au volant : contact (tenu : insister) ; bidon en main, moteur coupé : faire le plein. E : descendre. Marche pour conduire, Espace pour freiner |
| F (habitant) | Lui tendre ce qu'on tient ; les mains vides, lui faire signe de suivre, de garder la maison ou de rentrer |
| E, F (autre joueur) | F : lui tendre ce qu'on tient. À terre : tenir E pour appuyer sur la plaie et le relever ; F pour le traîner, F encore pour le lâcher |
| G, H | Pousser, tirer le meuble qu'on regarde (tenir la touche) |
| R | Lancer ce qu'on tient (la main droite d'abord) ; arme à feu en main : recharger ou dégager l'arme enrayée |
| Tab | Poches, sacs, établi, onglets Savoir et Santé (glisser d'une poche à l'autre ou un soin sur une partie du corps, R : pivoter, clic droit : actions, dont « Lire », « Boire une rasade », « Fumer ») |
| F4 | Lampe (il faut l'avoir en main, avec une pile) |
| F2, F3 | Lumière forcée, qualité d'image |
| Échap | Le menu : reprendre, réglages (souris, champ de vision, balancement, volumes, plein écran, touches), quitter. Seul dans sa partie, le temps s'arrête ; à plusieurs, elle continue |

Toutes les touches ci-dessus, sauf F1 à F4 et Échap, se changent dans les réglages ; les invites à l'écran suivent.

## Le mode test

Pour essayer le jeu vite, pas pour jouer. Il s'ouvre seulement si celui qui héberge le demande : `Tester.bat`, la case « Mode test » du menu, ou l'option `--triche`. Il vaut pour ce lancement seulement : une partie relancée normalement n'en garde rien, même sauvegardée. Comme toujours, c'est l'hôte qui décide : un joueur qui rejoint peut taper des commandes, mais elles ne font rien si l'hôte n'est pas en mode test.

Dans la partie, **²** (la touche au-dessus de Tab) ou **F1** ouvre la console ; Entrée envoie la ligne, Échap ferme, les flèches rappellent les lignes déjà tapées. Pendant qu'on tape, le personnage ne bouge plus.

| Commande | Effet |
|---|---|
| `aide` | La liste des commandes |
| `donne OBJET [NOMBRE]` | Met des objets sur soi (dans les poches, sinon aux pieds) : `donne hache`, `donne conserve 5`, `donne sac de sport`. Le nom du jeu ou son type, sans accents ni majuscules ; si le mot en désigne plusieurs, la console les cite |
| `objets [MOT]` | Les types d'objets qui contiennent ce mot (tous, sans mot) |
| `fais ENTITE [NOMBRE]` | Fait apparaître devant soi : `mort`, `vif`, `rampant`, `inconnu` (un mort tiré au sort), `habitant`, `chien`, `chat` (l'animal devient le sien), `chevreuil` (ou `biche`), `lapin`, `rat`, `corbeau` (un peu plus loin que les autres). Trente au plus |
| `vol` | Voler à travers tout : on va où l'on regarde, espace monte, Ctrl descend, Maj va quatre fois plus vite. Encore une fois pour retomber |
| `invisible` | Les morts et les survivants ne voient ni n'entendent plus le joueur ; ceux qui le poursuivaient l'oublient |
| `invincible` | Plus rien ne blesse ni ne tue (morsures, coups, chutes, faim). La faim et la soif baissent quand même |
| `soigne` | Repu, désaltéré, reposé, sans plaie ni infection |
| `heure H` | Avance le temps jusqu'à H heures (bulletins de radio et phases passent comme d'habitude) |
| `temps FACTEUR` | Le temps passe plus vite (1 pour revenir) |
| `va LIEU` | `tilleuls`, `station`, `bremont`, `sarcy`, `aurele`, `valdor` : au milieu de la route du lieu |
| `tue [MÈTRES]` | Les morts autour tombent (30 m sans rien dire) |

Les commandes ont aussi des noms anglais courants (`give`, `spawn`, `fly`, `god`, `tp`, `kill`, `help`).

Vérifié le 19 décembre par l'étape « triches » (chaque commande, le refus hors du mode test, la console qui envoie et affiche). La série complète (176 737 vérifications unitaires, quarante-six étapes) a donné un échec, à l'étape « survivants » (« Bruno a mangé ce qu'il a rapporté »), pendant qu'un autre Godot chargeait la machine ; relancée seule deux fois, elle passe. La console n'a pas été vue à l'écran, ni essayée chez un joueur qui rejoint.

## Ce qui a été vérifié, et comment

Sans écran, sur la machine du cloud :

- **Tests unitaires** (`tests/unit.gd`, plus de 166 000 vérifications) : horloge, calendrier de l'épidémie, traits, corps, blessures et soins, gestes, recettes, objets, poches et sacs, poids, meubles et froid, reprise d'une ancienne sauvegarde, plan du monde, fenêtres, chemins, population, variétés de morts.
- **Douze scénarios joués à la place du joueur** (`tests/lancer-tests.sh`) : objets et inventaire à poches (sac posé puis repris avec son contenu), fabrication par gestes, partie à deux et retour après relance, demandes d'un joueur qui a rejoint (porte, robinet, lit), combat, mort et corps qui se relève, poursuite à travers une porte, corps (soif, robinet, sommeil, morsure, visée), animal, journée complète de la vie normale au bombardement, remède de bout en bout.

Le douzième scénario se passe en forêt : troncs qui arrêtent, cueillette, champignon qui rend malade, bouteille remplie à la rivière, mort qui ne voit pas un joueur immobile sous les arbres.

Dix étapes de plus depuis le 14 décembre : fouiller un placard et un frigo (révélation progressive, courant coupé, épicerie, pillards, bombe), seul puis à deux, et après relance de l'hôte ; se faire mordre au bras par un vrai mort, nettoyer, panser, changer le pansement, fabriquer et poser une attelle, boiter ; un joueur infirmier qui en soigne un autre ; un groupe attiré par un bruit, le dernier endroit connu, tête contre corps, un rampant ; ouvrir, briser, enjamber et barricader une fenêtre, un mort qui entre par là, l'état des fenêtres gardé après relance et reçu par un joueur qui rejoint.

Huit étapes de plus depuis le 16 décembre : savoir-faire et moral (moins de gestes avec la pratique, lecture avec et sans lumière, arme qui s'use moins, panique puis réconfort près d'un feu) et leur reprise après relance ; autonomie (groupe électrogène qui alimente une maison et pas la voisine, panne sèche, gaz, potager semé puis récolté, soupe, viande salée, pêche, collet, poêle), reprise après relance et vue par un joueur qui rejoint ; mains (frapper de la gauche, échanger, objets à deux mains) ; finitions (barricade visée, déclouer, voitures, corps, lampadaires) ; ce qu'un joueur voit de l'autre.

La série entière du 14 décembre (tests unitaires et vingt-deux étapes) est passée sans échec, une fois. Celle du 16 décembre (166 226 vérifications unitaires et trente étapes) aussi, une fois. Les scénarios de combat et de durée se jouent en temps réel : pendant le travail, sur une machine chargée, « mort », « blessures » et « fouille » ont chacun échoué une fois puis repassé seuls.

Trois étapes de plus pour la physique (16 décembre, au soir) : le moteur est bien Jolt, un mort abattu finit au sol près de la place décidée par l'hôte et se fouille, quinze morts abattus d'un coup, une table poussée à la vitesse prévue, un frigo qui ne vient qu'à deux (le second pousseur est simulé), une porte calée qui ne s'ouvre plus et tient plus longtemps, une bouteille lancée qui éclate et attire deux morts, un marteau lancé qui blesse ; puis le meuble resté à sa place après relance de l'hôte et vu au même endroit par un joueur qui rejoint. La série entière (169 830 vérifications unitaires et trente-trois étapes) est passée deux fois sans échec pendant le travail ; à la troisième, le scénario « savoir » a échoué sur la montée de la panique (47 pour 50 attendus), puis est repassé trois fois de suite joué seul.

Deux étapes de plus (16 décembre, dans la nuit) : « foule » (douze morts nés au même point s'écartent, huit s'entassent devant une porte fermée sans se confondre, soixante-dix en marche) et « cuisine » (poser sur une table, cuisinière à gaz jusqu'à la bouteille vide, électrique avec et sans courant, buter sur un poêle et une pompe). Avec 172 246 vérifications unitaires et trente-quatre étapes, trois séries complètes : la première avec un échec (« mort », repassé quatre fois seul), la deuxième avec trois échecs d'une seule cause (« horde », défaut du test corrigé depuis), la troisième sans échec. Le scénario « savoir » ne dépend plus de l'errance des morts. La recherche de la porte entre deux points ne parcourt plus toutes les portes : soixante-dix corps en marche coûtent moins de 6 ms par image sur la machine du cloud, contre 13 à 17 avant.

Deux étapes de plus (17 décembre) : la bouteille de gaz restée vide après relance de l'hôte, et un joueur qui a rejoint pose sur la table, pose une planche, la cloue et l'arrache. Le scénario « mort » joue maintenant deux morts (infecté : se relève ; hémorragie : reste, se fouille). Série entière : 172 578 vérifications unitaires et trente-six étapes, passée sans échec, une fois.

Cinq étapes de plus (17 décembre) : « serrures » (commerce fermé la nuit, clé, pied-de-biche, alarme), « voiture » (contact, fils, essence, choc, mort fauché, alarme) puis la voiture retrouvée après relance de l'hôte et vue par un joueur qui rejoint, « armes » (tir, rechargement, enrayement, bruit). Série entière (174 343 vérifications unitaires, quarante et une étapes) : un seul échec, dans « armes » (un tireur exercé ne touchait que deux fois sur huit à quinze mètres). Le pistolet a été resserré depuis ; « armes » rejoué seul onze fois : dix sans échec, un avec un échec que je n'ai pas su retrouver. La série entière n'a pas été rejouée après ce réglage.

**Chasse aux bugs, formes des objets, optimisation (17 décembre).** Trente bugs corrigés en deux passes, chacun couvert par un test quand c'était possible : passagers épargnés quand le conducteur meurt dans un choc, joueur sauvegardé dans la carrosserie, objet en vol perdu à la sauvegarde, groupe électrogène ramassé en marche, porte barricadée cassée à travers ses planches, demandes mal formées qui faisaient une erreur chez l'hôte, joueur intouchable en voiture, actions acceptées mort ou endormi, main à travers les murs, objet lâché à travers une vitre, contenant vidé ou contenu d'un meuble brisé perdus, pansement perdu sur un refus. Une étape de plus, « interactions ».

Les 131 types d'objets ont chacun leur forme (planches `simulation/planche-objets-1.jpg` à `7`, `planche-equipements.jpg`, `planche-portes-fenetres.jpg`, `planche-scenes.jpg`, `planche-icones.jpg`), les meubles de cuisine, les portes, les planches et les rideaux aussi ; les occupants d'une voiture sont assis ; chaque maison n'affiche plus deux battants de porte.

Mesures (scénario `--test=perf`, sans carte graphique) : avec soixante-dix morts incarnés, le calcul des personnages chez l'hôte passe d'environ 59 ms à 4,3 ms par image ; les triangles dessinés par image baissent de 20 à 85 % selon la vue (rue du lotissement en qualité haute : 50 millions → 7,4) ; 7 000 nœuds et 15 Mo de moins ; la sauvegarde automatique passe de 29–38 ms à 13–20 ms. Le temps de chargement n'a pas bougé. Les images avant et après ont été comparées sur quatre vues.

Série entière du 17 décembre sur l'état final (174 681 vérifications unitaires, quarante-deux étapes) : passée sans échec, deux fois (une fois par l'agent d'optimisation, une fois après la dernière retouche). Entre les deux, une série a échoué sur l'étape du joueur qui rejoint et pose une boîte sur la table : la casserole, élargie pour son manche, gênait la visée du test, corrigé depuis. Trois avertissements « ObjectDB instances leaked at exit » restent à la fermeture, sans cause trouvée.

**Survivants, mains, réglages (18 décembre).** Trois étapes de plus : « survivants » (manger ses réserves, clouer, sortir chercher, se regrouper, mourir de faim, la lumière qui attire un mort ; frapper, parler, tendre l'eau, la confiance, l'objet et l'information rendus, faire signe, voler, les coups, le deuil) et sa suite après relance de l'hôte, puis chez un joueur qui rejoint. Une plaie profonde non recousue, pansée proprement et au repos, cesse de suinter en un jour et demi ; courir ou frapper la rouvre. Un objet lourd à deux mains (groupe électrogène, jerrican plein) n'entre plus dans un sac. Les tomates redonnent des graines. Sous 33 °C le corps ne frissonne plus : mains gourdes et tête embrouillée. Les mains et les avant-bras tiennent ce qu'on porte à la première personne ; au volant on voit le volant, le tableau de bord et le capot, et les vitres laissent voir dehors Les visages se lisent sous la capuche (yeux, sourcils) ; l'éclair de bouche est un cœur clair dans un halo et part du canon, chez soi comme chez un autre joueur. Une foule devant une porte, ses corps au pied, la nuit sans courant ni lampe, à la lampe, et les rues aux lampadaires ont été regardés (images `simulation/planche-mains.jpg`, `planche-voiture.jpg`, `planche-nuit.jpg`, `planche-personnages.jpg`). La série complète du 18 décembre (176 548 vérifications unitaires, quarante-cinq étapes de scénarios) est passée sans échec.

Avec écran, en rendu logiciel : des images fixes de la maison, des rues des quatre villes, d'intérieurs, de la forêt, de la rivière, de l'inventaire et de la fiche de personnage.

**Modèles Blender, à l'essai (19 décembre).** Hache, couteau, lampe, pistolet, fusil et conserve sont modélisés avec Blender (`modeles/`) et remplacent leur dessin ; comparaison avant/après dans la même scène : `simulation/planche-modeles-1.jpg` (posés, de près) et `planche-modeles-2.jpg` (en main). Un test unitaire vérifie que chaque modèle se lit, garde les cinq matières, reste léger et tient la place de son dessin ; le scénario « objets » passe avec eux. Deuxième lot le même jour : bouteilles d'eau (pleine, vide), canette, alcool fort, marteau, pied-de-biche, battes (simple, cloutée), bidons (essence, vide), jerricans (carburant, eau) et les quatre sacs ; comparaison dans `simulation/planche-modeles-3.jpg`, aperçus Blender dans `simulation/apercu-*.png`. Tous passent les contrôles des skills Blender (faces superposées, pièces flottantes, export relu). Les personnages aussi, le même jour : cinq tenues modélisées avec Blender (survivant à capuche, habitant en pull, habitant en veste ouverte et bonnet ; mort en chemise, mort en sweat à capuche) sur le squelette du jeu, avec un visage (nez, arcades, orbites, yeux, bouche, oreilles), des cheveux en relief et des vêtements à plis et ourlets. Chaque personnage prend une tenue d'après sa graine, puis sa taille, sa corpulence et ses couleurs (peau, cheveux, haut, bas, chaussures) : une foule n'est plus faite de clones. Les chutes et les coups plient le corps comme avant. Comparaison dans la même scène : `simulation/planche-personnages-blender.jpg` ; aperçu Blender : `simulation/apercu-personnages.jpg`. Puis, pour qu'ils aillent avec le décor : la même matière calculée que les murs et le bois (trame du tissu, peau, mèches, terre qui monte des pieds, sang séché, pluie), l'ombre des plis calculée dans Blender, des visages lisibles (nez, orbites, paupières, globes oculaires, lèvres, mâchoire) et des cheveux en volume ; le chien et le chat refaits avec Blender, au pelage couché teint à leur robe. Comparaison avec l'ancien dessin : `simulation/planche-personnages-matiere.jpg` ; formes dans Blender : `simulation/apercu-tetes-animaux.jpg`. Un personnage proche coûte maintenant environ 7 500 triangles : la fluidité d'une grosse horde reste à vérifier sur un vrai PC.

**Personnages MakeHuman (19 décembre).** Les ressources libres de droits sont désormais permises. Les cinq tenues partent maintenant du corps et des vêtements de MakeHuman, publiés sous licence CC0 (`modeles/sources/makehuman.py`, données et provenance dans `modeles/sources/makehuman/`) : survivant en veste et jean avec des bottes, habitant en chemise et jean, habitante en chemisier et jupe avec une queue-de-cheval, mort en salopette, mort en t-shirt et jean. Visages, mains et proportions sont ceux d'un vrai corps ; les vêtements ont leur volume, leur col, leurs poches et leurs ourlets. Mêmes os, mêmes animations, mêmes couleurs tirées par personnage et même matière vivante qu'avant ; 7 600 triangles par corps. Comparaison dans la même scène : `simulation/planche-personnages-makehuman.jpg`. Tests unitaires et scénarios combat et horde passés ; la fluidité reste à vérifier sur un vrai PC.

**Animaux libres (20 décembre).** Le chien (un jack russell) et le chat partent maintenant de deux modèles publics CC0 trouvés sur OpenGameArt (provenance dans `modeles/sources/animaux_libres/LISEZMOI.md`). `modeles/sources/animaux_libres.py` les relit avec Blender et en fait un seul maillage souple par espèce, porté par sept os (corps, tête, quatre pattes, queue) : au trot, les pattes et la queue plient le pelage au lieu de se déboîter ; assis, les pattes arrière se replient sous la croupe ; tapi, la tête baisse. Le pelage reste teint à la robe de chaque animal. Chien 5 200 triangles, chat 3 222. Comparaison dans la même scène : `simulation/planche-animaux-libres.jpg` ; aperçu Blender (au repos et au trot) : `simulation/apercu-animaux-libres.jpg`. Tests unitaires et scénarios combat, horde et animal passés.

**Faune sauvage (20 décembre).** Chevreuils, lapins, rats et corbeaux, d'après quatre modèles publics CC0 (provenance dans `modeles/sources/animaux_libres/LISEZMOI.md`), sur le même squelette de sept os que le chien et le chat ; le corbeau a un second maillage, ailes ouvertes, pour le vol. Règles dans `scripts/sim/faune.gd`, essayées par `test_faune` (placement, fuite, saignement, renouvellement, coût : moins de 4 ms par pas pour toute la vallée) et par la nouvelle étape « faune » (le chevreuil qui détale à vingt mètres, le coup de fusil, la bête blessée qui tombe plus loin, le lapin qui fuit le coup de feu, dépecer sans lame puis au couteau, le corbeau qui s'envole, le rat tué d'un coup). La série complète (177 395 vérifications unitaires, quarante-sept étapes) est passée sans échec ; elle a montré une erreur dans l'étape 26 (le jerrican vidé change de type, l'essai s'arrêtait là sans le dire), corrigée et relancée. Image : `simulation/faune.jpg`. Pas vérifié : les bêtes qui bougent à l'écran, leurs cris, le plaisir de la chasse ; pas de traces de sang au sol (le jeu ne dessine pas de taches).

## Ce qui n'a pas été vérifié

- **La fluidité avec le nouveau décor** : les villes ajoutent environ 1,1 million de triangles et la forêt 132 000 arbres et plantes. Jamais essayé sur une carte graphique.
- **La forêt et la cueillette vues par un joueur qui a rejoint** la partie.
- **Aucune partie n'a été jouée à la main.** Le dosage (vitesse de la faim, nombre de zombies, durée des trajets, prix) est réglé au jugé.
- **Le son** : trente-cinq sons fabriqués par le code se jouent sans erreur, mais personne ne les a entendus.
- **La fluidité** avec soixante-dix personnages à l'écran et un monde de deux kilomètres.
- **Les gestes à la vraie souris** : le reconnaisseur est testé avec des trajectoires calculées, pas avec une main.
- **Une partie à plusieurs à l'écran** : seulement deux joueurs sans fenêtre.
- **La fouille, le panneau de santé, la boiterie, le coup à la tête à la souris, le verre des fenêtres** : vérifiés par scénarios et images fixes, jamais ressentis en jouant. La fiche de personnage avec le trait Fouineur n'a pas été recapturée.
- **Une horde qui enfonce une porte en direct**, et la dérive d'un groupe sur plusieurs jours : seules les règles sont testées.
- **Du 16 décembre** : la lumière des lampadaires, des pièces alimentées et de la lune à l'écran (réglée à l'aveugle pour la forêt), le meuble montré ouvert, le son du groupe électrogène ; siphon, filtre, bocaux, vidange, surchauffe, gel et maladie du potager n'ont que des tests unitaires ; lire, boire une rasade et fumer n'ont pas été essayés par un joueur qui a rejoint ; toutes les vitesses (savoir-faire, moral, pousse, consommation) sont réglées au jugé.
- **La physique** : la fluidité et l'allure des chutes, des objets qui roulent et des éclats de verre (deux images fixes seulement) ; la chute vue par un autre joueur, celle d'un joueur mort ou d'un habitant tué ; pousser à deux vrais joueurs ; un groupe de morts contre un meuble ; un meuble sous une fenêtre ; les sons de raclement et d'impact.
- **Du 16 décembre, dans la nuit** : le rythme du marteau, la foule devant une porte, l'allure des planches posées et de la cuisinière (aucune image) ; la touche F tenue au vrai clavier ; poser, clouer et poser sur une table depuis un joueur qui a rejoint ; les bouteilles de gaz après une vraie relance de l'hôte.
- **Du 17 décembre** : se laver, forcer une portière et fouiller le corps d'un joueur depuis un joueur qui a rejoint ; le dosage de la propreté sur une longue partie.
- **Serrures, voitures, armes** : aucune image (voiture qui roule, joueur assis) ; les sons du tir, de l'alarme et du démarreur ; le ressenti de la conduite ; deux joueurs dans la même voiture, un joueur à pied fauché ; l'alarme déclenchée par une vitre brisée ; le verrouillage par les fuyards après l'annonce (règle testée, pas jouée).
- **Du 17 décembre** : la fluidité réelle après optimisation (rien ne la mesure ici) ; l'ombre des lanternes qui s'efface au-delà de 35 à 45 m ; les petits objets qui ne sont plus dessinés de très loin ; les morts qui cognent une voiture, vus à l'écran ; la foule devant une porte, les corps au sol, le sac sur le dos et tout ce qui se voit de nuit n'ont pas été regardés pendant la revue des formes.
- **Du 18 décembre** : aucune partie n'a encore été jouée avec les survivants : leur rythme (faim, sorties, confiance) est réglé au jugé. Les mains à la première personne en mouvement, la vue au volant en roulant, l'éclair de bouche sur une vraie carte graphique. Les corps tombés se chevauchent un peu ; un autre joueur ne met pas son arme en joue (l'éclair part de la hanche) ; un fusil ne tient pas posé sur une table (la règle ne tourne pas les objets).
- **Du 22 décembre** : les habitants qui écoutent, fuient, se battent, vivent chez eux, et l'éclairage des pièces n'ont été vus que sur des images fixes. Série complète en quatre parts (178 668 vérifications unitaires, cinquante et une étapes) : un échec, dans « voiture » (un mort qui n'entend pas le moteur), qui n'est pas revenu en sept essais ; cause non trouvée. L'hôte dépense environ une milliseconde de plus par image avec toute la population. Six plafonniers éclairent autour de soi au lieu de trois : leur coût sur une vraie carte graphique n'est pas mesuré.
- **Du 23 décembre** : tout ce qui vient de l'audit de réalisme n'a été essayé que par des scénarios sans fenêtre. À juger en jouant : l'allure de marche face aux morts, le dosage du froid et des rations, la prise et la poussée, le son du souffle (fabriqué, jamais écouté), l'allure d'un joueur à terre et qu'on traîne. Se relever à deux vrais joueurs n'a pas été essayé : le second était simulé chez l'hôte. Postes de secours et joueur à terre regardés sur cinq images fixes. Série complète en quatre parts (188 227 vérifications unitaires, cinquante-deux étapes) : trois étapes en échec (fenêtres, gens, quotidien), dues aux essais et non au jeu (clous tordus en trop, témoin qui vient aider au lieu de fuir, attente trop courte) ; essais corrigés et rejoués seuls sans échec, la série entière n'a pas été rejouée ensuite.
- **Le lanceur de tests Windows** (`tests\lancer-tests.ps1`) a été réécrit sans pouvoir être lancé.

### Ajouts du 21 décembre : animations, sons, sensation, interface — rien n'a été vu ni entendu en mouvement

Faits depuis une machine sans carte graphique ni haut-parleur ; les tests passent, des images
fixes ont été regardées, mais **le mouvement, le son et le ressenti restent à essayer sur un PC**.

- **Animations par clips** (marche, course, coups, encaisser, mort, assis, accroupi, zombies) :
  poses vues sur des planches fixes seulement. Le mort qui rampe et la chute articulée n'ont pas
  été regardés avec les clips. `--sans-clips` pour comparer.
- **Sons enregistrés** (pas, coups, râles, portes, verre) : choisis d'après leur nom et leur
  durée, jamais écoutés. `--sans-sons` pour comparer ; un son raté se retire de `sons/`.
- **Première personne** : inertie au départ et à l'arrêt, balancement de la vue et des mains,
  vue qui s'enfonce en retombant, coup armé puis fouetté, à-coup et arrêt bref quand il porte.
  Les réglages (`ACCELERATION`, amplitudes dans `player.gd`) sont des valeurs de départ.
- **Interface** : police, icônes rendues depuis les objets, invite à cartouches, point de visée.
  Vus sur deux captures (fouille d'un placard, porte) ; le menu et l'écran du livre n'ont pas
  été regardés.

### Corrections du 22 décembre : l'audit des sensations de jeu

Seize défauts relevés sur la version de la veille, corrigés un par un. Mesuré ou vu sur des images
fixes et par scénarios ; **le mouvement, le son et la fluidité restent à juger sur un PC**.

- **Coups** : un mort touché encaisse debout (avant, il tombait et se relevait d'un bond) ; la batte
  frappe sur place (avant, le corps avançait d'un mètre). Chaque geste part de la pose affichée :
  la tête saute de 4 cm au plus d'une image à l'autre, contre 118 avant. Le coup qui tue s'entend et se sent.
- **Pas** : un pied qui porte ne glisse plus (sprint : 23 % de la vitesse avant, moins de 1 % après).
  On entend marcher les morts et les autres joueurs.
- **Rampant** : à plat ventre, il se tire sur les bras.
- **Blessé** : la vue est jetée du côté opposé au coup et le bord de l'écran rougit de ce côté.
- **Vue** : lissée entre deux pas de calcul, pour les écrans de plus de 60 Hz ; de même les
  personnages chez l'hôte. Les autres joueurs l'étaient déjà.
- **Sons** : volumes séparés (bruits, ambiance), écho dans les pièces, étouffés derrière un mur.
  Réglé sans rien entendre.
- **Coéquipiers** : on les voit ramasser, boire, ouvrir, lancer, tirer et recharger.
- **Interface** : cases et textes plus grands, silhouette de la santé redessinée, menu d'Échap.
- **Vol** : ramasser ce qui traîne à vue chez un survivant, devant lui, compte comme un vol. Avant,
  seuls les meubles comptaient ; le test « survivants » échouait dans un monde sur neuf à cause de cela.

Série complète jouée en quatre parts parallèles (177 404 vérifications unitaires, quarante-huit
étapes) : trois échecs, dans « blessures » et « foule ». Les deux arrivent aussi souvent sur la version
d'avant, et ont été corrigés ensuite. « blessures » : le mort du test ne regardait pas toujours le
joueur. « foule » : un vrai défaut du jeu, un seul mort bloqué au bord d'une grande foule rappelait sans
cesse ceux qui s'étaient calmés. Désormais, toucher un mort arrivé sur un bruit, c'est y être arrivé, et
un mort qui a déjà fouillé un endroit n'y est rappelé que si le voisin voit quelqu'un
(`Horde.already_there`). Vérifié dans 24 mondes : plus aucun des soixante-dix ne marche au bout de dix secondes.

La série complète rejouée ensuite passe, sauf « faune », qui échouait déjà à l'identique avant l'audit
(6 mondes sur 9) : le test comptait sur un tir chanceux, attendait 40 secondes une bête qui en met 41 à
tomber, tuait le rat au fusil en croyant tenir le couteau, et le frappait parfois à travers un tronc.
Test corrigé, 45 mondes sur 45.

## Défauts connus

- Les sauvegardes d'avant le 14 décembre 2026 ne sont plus compatibles (les bâtiments des villes ont changé de numéro).
- Les meubles glissent mais ne tournent pas et ne basculent pas. Un mort jeté contre une fenêtre peut basculer dans l'ouverture : il est alors recouché d'un bloc à sa place. Un corps tombé trop loin de sa place y revient d'un petit saut. Les portes ne battent pas sous les coups.
- Pendant la fouille, l'établi n'est pas disponible. La vitre brisée d'une voiture ne se voit pas.
- Dans le panneau de santé, l'objet qu'on glisse masque en partie la partie visée.
- N'importe qui décloue n'importe quelles planches. Les fenêtres ne se barricadent que de l'intérieur ; une planche posée contre une fenêtre ne tombe pas quand on l'ouvre. Pas de volets. Aucune porte de bâtiment n'est fermée à clé ; une voiture forcée ne se distingue pas à l'œil.
- De loin, une fenêtre éclairée est un carreau lumineux ; de près, un voile à travers lequel on devine la pièce. Six plafonniers au plus éclairent vraiment, les plus proches ; sans ombre portée (qualité basse, ou au-delà des deux premiers) leur lumière passe les cloisons et ourle les gouttières.
- Un habitant va s'asseoir là où était le canapé du plan, même si un joueur l'a poussé ailleurs.
- 4 maisons sur 108 n'ont aucune fenêtre ; entrepôts et usine non plus.
- Immeubles : seul le rez-de-chaussée se visite.
- De près, les fougères sont des étoiles plates.
- Pour boire à la rivière il faut viser l'eau de près, donc regarder vers le bas depuis la berge.
- Dans une ancienne sauvegarde, cinq poêles sont au milieu du passage et les fours sont vides. Se laver à l'eau contaminée du robinet est sans conséquence.
- Une clé de maison ne dit pas quelle maison elle ouvre. L'ambulance ne se conduit pas. Les passagers sont vus debout et abaissés, pas assis ; ni portière qui s'ouvre ni roues qui tournent. Les balles ne brisent pas les vitres. Entre deux lieux, personne ne contourne une voiture garée. Les employés qui dorment dans un commerce repoussent la porte qu'on vient de forcer.
- Un fusil posé sur une table par la scène d'images dépassait du bord (à vérifier en jeu).
- La viande cuite par un cuisinier compte deux parts. Les actions à un meuble proche (évier, lit) ne vérifient que la distance, pas la vue.
- L'occlusion ambiante reste active en qualité basse ; les distances d'affichage de la forêt ne dépendent pas de la qualité ; le chargement avec fenêtre prend une vingtaine de secondes sur la machine du cloud.
- Le corps d'un joueur qui ne se relève pas ne disparaît jamais. Le contenu d'un mort ordinaire fouillé disparaît quand il pourrit. Un avertissement « ObjectDB instances leaked at exit » apparaît parfois à la fermeture.
- Les ruines sont des tas sommaires.
- Les habitants n'ont pas de voix : ils disent une phrase quand on leur parle, et causent entre eux par gestes seulement.
- On ne peut ni grimper ni nager. Un joueur mort attend devant un écran fixe qu'un autre survivant arrive ; il ne voit pas ses amis.
- Chez les autres joueurs, le sac au dos paraît gros et raide, la boiterie et la fouille sont approximatives.
- Les capacités des sacs et le seuil d'encombrement sont réglés au jugé.
- Aucun livre n'éclaire la couture, le combat à l'objet lourd, la discrétion, l'endurance, la force ni la fouille. Seul et sans animal, l'abattement n'atteint jamais le seuil où le jeu en parle.
- Un avertissement « ObjectDB instances were leaked at exit » apparaît parfois à la sortie, sans cause trouvée.

## Recettes (ne pas lire pour garder la découverte)

| Résultat | Sur l'établi | Outil | Geste | Condition |
|---|---|---|---|---|
| Conserve ouverte | conserve | ouvre-boîte | tourner | |
| Conserve ouverte | conserve | couteau | frapper | risque de coupure, bruit |
| Conserve ouverte | conserve | rien | frotter longtemps | bruit |
| Lance | bâton | lame | tailler | |
| Lance à lame | bâton, couteau | corde ou ruban adhésif | tourner | |
| Batte cloutée | batte, 6 clous | marteau | frapper | bruit |
| Bandes | tissu | lame (ou à la main, plus long) | tailler | |
| Tissu | pull | lame | tailler | |
| Bâtons | planche | scie (frotter) ou lame (tailler) | | |
| Torche | bâton, tissu, alcool | | tourner | |
| Feu | 2 planches, ou 2 bâtons, ou planche + livre | allumettes ou briquet | frotter | à l'abri |
| Eau sûre | casserole d'eau | | tourner | près d'un feu |
| Viande cuite, riz cuit | viande ; riz + casserole d'eau | | tourner | près d'un feu |
| Collecteur de pluie | bâche, seau | corde ou ruban adhésif | tourner | |
| Attelle | 2 bâtons, bandes (ou un lien) | | tourner | |
| Bandes propres | bandes sales, casserole d'eau | | tourner | près d'un feu |
| Parcelle | (sur terre nue, dehors) | bêche | frapper | |
| Graines de tomate | tomate | | frotter | |
| Légumes émincés | pomme de terre, carotte, tomate, haricots ou chou | lame | tailler | |
| Soupe | 2 légumes émincés, casserole d'eau | | tourner | près d'un feu |
| Ragoût | 2 légumes émincés, viande, casserole d'eau | | tourner | près d'un feu |
| Bocal de légumes | bocal, 2 légumes émincés | casserole d'eau | tourner | près d'un feu |
| Viande salée | viande, sel | | frotter | |
| Viande séchée, poisson fumé | viande ; poisson | | frotter | près d'un feu |
| Poisson cuit, pomme de terre cuite | poisson ; pomme de terre | | tourner | près d'un feu |
| Viande | lapin | lame | tailler | |
| Hameçon | clou | marteau | frapper | |
| Canne à pêche | bâton, hameçon, fil | | tourner | |
| Collet | fil de fer, ou corde | | tourner | |
| Filtre | bouteille, tissu, charbon | | tourner | |
| Eau filtrée | casserole d'eau | filtre | tourner | à bouillir ensuite |
| Alarme | 2 boîtes vides | corde ou ruban adhésif | tourner | |
| Lampe rechargée | lampe, piles | | tourner | |
| Remède | échantillon, réactif | notes, centrifugeuse | tourner longtemps | à la station, générateur en marche |
