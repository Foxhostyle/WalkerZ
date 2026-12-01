# Walker Z — étape 3 : les lieux qui se fouillent

*L'étape se fait en trois tranches. La première est faite : les portes et les fenêtres.*

## Tranche 1 : portes et fenêtres (faite)

| | |
|---|---|
| ![Porte fermée, fenêtre condamnée, fenêtre vitrée](etape3/porte-fermee.jpg) | ![Fenêtre barricadée](etape3/planches.jpg) |

### Les portes

- **E** ouvre et ferme. Une porte fermée arrête le regard des zombies et leur passage.
- Certaines sont **verrouillées**. De l'intérieur, on les ouvre normalement. De l'extérieur, il faut les **forcer** : garder E enfoncé quatre secondes. C'est très bruyant (les zombies l'entendent à 14 m) et la porte en ressort abîmée.
- De l'intérieur, **F** verrouille et déverrouille. Le verrou n'arrête pas les zombies, il arrête les autres joueurs.
- **Un zombie ne sait pas ouvrir une porte.** En chasse, il cogne dessus : une porte intacte tient une douzaine de secondes face à un seul zombie, moins si elle a été forcée, moins encore s'ils sont plusieurs. Une porte défoncée ne se referme plus.

Au départ, trois maisons sont ouvertes (dont celle en face du point de départ), deux sont fermées, une est verrouillée.

### Les fenêtres

- Ce sont de **vraies ouvertures** : on voit à travers la vitre, et les zombies aussi. Se cacher dans une maison demande maintenant de rester hors de vue des fenêtres.
- **E** casse la vitre. Les zombies l'entendent à 18 m, c'est le bruit le plus fort du jeu. À mains nues, une fois sur deux on s'ouvre la main.
- Vitre cassée, **E** enjambe la fenêtre, dans les deux sens.
- **Les planches** : certaines fenêtres sont condamnées au départ. Garder E enfoncé trois secondes arrache une planche, qui va dans le sac (1,5 kg, trois cases). Avec une planche dans le sac, garder **F** enfoncé trois secondes la cloue sur une fenêtre. Une seule planche suffit à boucher la vue ; il en tient trois.
- Les zombies ne passent pas par les fenêtres.

### Les sons

Six sons nouveaux, réglables dans Paramètres > Sons comme les autres : porte qui s'ouvre, qui se ferme, porte forcée ou défoncée, zombie qui cogne, vitre brisée, planche clouée ou arrachée.

### Vérifications

- Huit scénarios de tests passent. Le huitième, nouveau, vérifie tout ce qui précède, jusqu'au zombie qui cogne, défonce la porte, entre et frappe.
- Deux images du jeu ont été regardées : portes fermées, vitres, planches.

### Ce qui n'est pas fait dans cette tranche

- **Les mondes sauvegardés avant cette version ne sont plus lisibles** : le jeu les met de côté et repart d'un monde neuf, comme convenu.
- **Je n'ai pas vu les portes pivoter ni un joueur enjamber** : l'animation du battant et le passage par la fenêtre sont vérifiés par les règles, pas à l'image.
- **Les zombies ne s'attaquent ni aux fenêtres ni aux planches.** Une maison aux portes fermées et aux fenêtres barricadées n'est donc menacée que par ses portes.
- **Enjamber ne vérifie pas ce qu'il y a derrière** : si un meuble est juste sous la fenêtre, on peut atterrir dedans.
- **Un zombie qui erre** (sans chasser) bute contre une porte fermée sans cogner.
- **Pas de planches à ramasser** ailleurs que sur les fenêtres condamnées.
- **Les volets** restent un décor.

## Tranche 2 : pièces et meubles (à faire)

Plusieurs plans de maisons avec des cloisons et des portes intérieures ; placards, tiroirs, frigo, armoire à pharmacie qui s'ouvrent ; butin rangé par pièce, invisible avant d'ouvrir.

## Tranche 3 : objets (à faire)

Catalogue élargi, nourriture qui périme, eau du robinet, outils, de quoi barricader.
