#!/usr/bin/env bash
# Lance les vérifications sans fenêtre : les tests unitaires (tests/unit.gd), puis les scénarios
# de scripts/autotest.gd, et affiche les échecs. Même déroulé que lancer-tests.ps1, pour Linux.
#   GODOT=/chemin/vers/godot tests/lancer-tests.sh        (par défaut : la commande "godot")
#   tests/lancer-tests.sh --tout                          affiche aussi les vérifications réussies
# Utilise un port et des sauvegardes de test : une partie déjà ouverte n'est pas gênée.
set -u

godot="${GODOT:-godot}"
command -v "$godot" >/dev/null || { echo "Godot est introuvable : indiquer son chemin avec GODOT=..."; exit 1; }
proj="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
port=24999
total=0
tout=0
[ "${1:-}" = "--tout" ] && tout=1

# Une copie fraîche du dépôt n'a pas de dossier .godot/ : Godot doit d'abord le créer.
[ -d "$proj/.godot" ] || "$godot" --headless --path "$proj" --import >/dev/null 2>&1

montrer() {
	if [ "$tout" = 1 ]; then
		grep -E 'TEST|UNIT|ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$1"
	else
		grep -E 'TEST|UNIT|ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$1" | grep -v ': OK$'
	fi
}

jouer() {
	timeout 220 "$godot" --headless --path "$proj" -- "$@" "--port=$port" >"$tmp/jeu.log" 2>&1
	local code=$?
	montrer "$tmp/jeu.log"
	total=$((total + code))
	echo "   -> code de sortie $code"
}

seul() {
	local scenario="$1"; shift
	jouer --host --new --name=Hote "--save=user://test_$scenario.sav" "--test=$scenario" "$@"
}

hote_pid=0
demarrer_hote() {
	"$godot" --headless --path "$proj" -- "$@" "--port=$port" >"$tmp/hote.log" 2>&1 &
	hote_pid=$!
	sleep 5
}

arreter_hote() {
	kill "$hote_pid" 2>/dev/null
	wait "$hote_pid" 2>/dev/null
	sleep 0.5
	if grep -qE 'ERROR|SCRIPT|at:|\[[0-9]+\]' "$tmp/hote.log"; then
		echo "   journal de l'hôte :"
		grep -E 'ERROR|SCRIPT|at:|\[[0-9]+\]' "$tmp/hote.log" | head -30
		total=$((total + 1))
	else
		echo "   journal de l'hôte : aucune erreur"
	fi
}

# Pour un hôte qui joue lui-même un scénario : on attend qu'il ait fini et on compte ses échecs.
attendre_hote() {
	wait "$hote_pid"
	local code=$?
	montrer "$tmp/hote.log"
	total=$((total + code))
	echo "   -> code de sortie de l'hôte $code"
}

echo "=== 0. Tests unitaires ==="
timeout 220 "$godot" --headless --path "$proj" --script res://tests/unit.gd >"$tmp/jeu.log" 2>&1
code=$?
montrer "$tmp/jeu.log"
total=$((total + code))
echo "   -> code de sortie $code"

echo "=== 1. Hôte seul : objets, inventaire, fabrication ==="
seul objets
echo "=== 2. Hôte + client : objets ==="
demarrer_hote --host --new --name=Hote --save=user://test_mp.sav
jouer --join=127.0.0.1 --name=Ami --test=objets
arreter_hote
echo "=== 3. Hôte relancé + même client : persistance ==="
demarrer_hote --host --name=Hote --save=user://test_mp.sav
jouer --join=127.0.0.1 --name=Ami --test=persistance
arreter_hote
echo "=== 3 bis. Hôte + client : les demandes d'un joueur qui a rejoint ==="
demarrer_hote --host --new --name=Hote --save=user://test_mp2.sav --fatigue=60
jouer --join=127.0.0.1 --name=Ami --test=reseau
arreter_hote
echo "=== 4. Combat ==="
seul combat --sans-habitants
echo "=== 5. Mort et retour ==="
seul mort --sans-habitants
echo "=== 6. Poursuite jusque dans une maison ==="
seul poursuite --sans-habitants
echo "=== 7. Le corps : soif, robinet, sommeil, morsure ==="
seul corps --sans-habitants
echo "=== 8. L'animal de compagnie ==="
seul animal --sans-habitants --profil=employe::chien
echo "=== 9. De la vie normale au bombardement ==="
seul epidemie --heure=17.6
echo "=== 10. Le remède ==="
seul remede --sans-habitants
echo "=== 11. La forêt : cueillette, rivière, vue sous les arbres ==="
seul foret --sans-habitants
echo "=== 12. Fouiller les meubles : placard, frigo, épicerie, pillards, bombe ==="
seul fouille
echo "=== 13. Hôte relancé : ce qui était rangé l'est resté ==="
jouer --host --name=Hote --save=user://test_fouille.sav --test=fouille-suite
echo "=== 14. Hôte + client : fouiller ==="
demarrer_hote --host --new --name=Hote --save=user://test_mp3.sav
jouer --join=127.0.0.1 --name=Ami --test=fouille
arreter_hote
echo "=== 15. Hôte relancé + même client : les meubles ont gardé leur contenu ==="
demarrer_hote --host --name=Hote --save=user://test_mp3.sav
jouer --join=127.0.0.1 --name=Ami --test=fouille-suite
arreter_hote

echo "=== 16. Blessures et soins : morsure au bras, pansements, attelle, boiterie ==="
seul blessures --sans-habitants
echo "=== 17. Hôte blessé + client infirmier : soigner un autre joueur ==="
demarrer_hote --host --new --name=Hote --save=user://test_mp4.sav --test=blesse --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=soigneur --profil=infirmier::aucun
attendre_hote

echo "=== 18. Les morts en nombre : bruit, dernier endroit connu, tête ou corps, rampant ==="
seul horde --sans-habitants
echo "=== 19. Les fenêtres : ouvrir, briser, enjamber, se couper, barricader ==="
seul fenetres --sans-habitants
echo "=== 20. Hôte relancé : l'état des fenêtres est resté ==="
jouer --host --name=Hote --save=user://test_fenetres.sav --test=fenetres-suite --sans-habitants
echo "=== 21. Hôte relancé + client : celui qui rejoint reçoit l'état des fenêtres ==="
demarrer_hote --host --name=Hote --save=user://test_fenetres.sav --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=fenetres-suite
arreter_hote

echo "=== 22. Savoir-faire et moral : apprendre en faisant, lire, l'arme qui s'use moins, panique et réconfort ==="
seul savoir --sans-habitants
echo "=== 23. Hôte relancé : ce qu'on a appris et le moral sont restés ==="
jouer --host --name=Hote --save=user://test_savoir.sav --test=savoir-suite --sans-habitants

echo "=== 24. Vivre en autonomie : groupe électrogène, potager, soupe, viande salée, pêche, collet, bûches, pompe, poêle ==="
seul autonomie --sans-habitants --vie-normale=100000
echo "=== 25. Hôte relancé : la parcelle, le groupe en marche, le collet et le poêle sont restés ==="
jouer --host --name=Hote --save=user://test_autonomie.sav --test=autonomie-suite --sans-habitants --vie-normale=100000
echo "=== 26. Hôte relancé + client : celui qui rejoint les voit, arrose et coupe le groupe ==="
demarrer_hote --host --name=Hote --save=user://test_autonomie.sav --sans-habitants --vie-normale=100000
jouer --join=127.0.0.1 --name=Ami --test=autonomie-suite
arreter_hote

echo "=== 27. Les deux mains, la planche posée puis clouée marteau en main, les clous arrachés un à un, le mort qui préfère la fenêtre brisée ==="
seul mains --sans-habitants
echo "=== 28. Sous l'évier, sous le lit, voitures, corps, frigo d'immeuble ; lampadaires et fenêtres éclairées ==="
seul finitions --sans-habitants --heure=20
echo "=== 29. Hôte + client : sac, batte, lampe allumée, placard ouvert et boiterie vus par l'autre ==="
demarrer_hote --host --new --name=Hote --save=user://test_mp5.sav --test=montre --sans-habitants --heure=22
jouer --join=127.0.0.1 --name=Ami --test=regarde
attendre_hote

echo "=== 30. La physique : corps qui tombent, table poussée contre la porte, frigo tiré à deux, bouteille lancée ==="
seul physique --sans-habitants
echo "=== 31. Hôte relancé : les meubles sont restés déplacés, avec leur contenu ==="
jouer --host --name=Hote --save=user://test_physique.sav --test=physique-suite --sans-habitants
echo "=== 32. Hôte relancé + client : celui qui rejoint voit les meubles déplacés et les pousse ==="
demarrer_hote --host --name=Hote --save=user://test_physique.sav --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=physique-suite
arreter_hote

echo "=== 33. La foule : douze morts au même point s'écartent, huit s'entassent devant une porte, soixante-dix en marche ==="
seul foule --sans-habitants
echo "=== 34. La table où l'on pose, la cuisinière à gaz ou électrique, le poêle et la pompe qu'on ne traverse plus ==="
seul cuisine --sans-habitants
echo "=== 35. Hôte relancé : la bouteille de gaz vidée l'est restée ==="
jouer --host --name=Hote --save=user://test_cuisine.sav --test=cuisine-suite --sans-habitants
echo "=== 36. Hôte relancé + client : celui qui rejoint pose sur la table, pose une planche, la cloue, l'arrache ; le gaz reste vide ==="
demarrer_hote --host --name=Hote --save=user://test_cuisine.sav --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=cuisine-suite
arreter_hote

echo "=== 37. Serrures : commerces et maisons fermés la nuit, la clé, le verrou, la batte, le pied-de-biche, l'alarme, le rideau à l'annonce ==="
seul serrures --heure=5
echo "=== 38. La voiture : les fils, le contact, rouler, l'essence, le mur, le mort fauché, le bidon, l'alarme ==="
seul voiture --sans-habitants
echo "=== 39. Hôte relancé : la voiture est restée où on l'a laissée, les serrures en l'état ; on repart avec ==="
jouer --host --name=Hote --save=user://test_voiture.sav --test=voiture-suite --sans-habitants
echo "=== 40. Hôte relancé + client : celui qui rejoint voit la voiture déplacée, y monte, démarre et roule ==="
demarrer_hote --host --name=Hote --save=user://test_voiture.sav --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=voiture-suite
arreter_hote
echo "=== 41. Les armes à feu : où l'on en trouve, tirer, le clic à vide, recharger, l'enrayement, la main qui tremble, le fusil ==="
seul armes --sans-habitants

echo "=== 42. Ce qui se croise : tirer endormi, porte à clé et barricadée, groupe emporté en marche, objet en vol sauvegardé, siphon et voiture partie, choc avec un passager ==="
seul interactions --sans-habitants

echo "=== 43. Les survivants : manger ses réserves, clouer, sortir chercher, se regrouper, mourir de faim, la lumière ; frapper, parler, tendre, faire signe, voler, les coups ==="
seul survivants --sans-habitants
echo "=== 44. Hôte relancé : planches, tempéraments, confiance, deuil et foyers sont restés ; un corps qui ne se relève pas pourrit ==="
jouer --host --name=Hote --save=user://test_survivants.sav --test=survivants-suite --sans-habitants
echo "=== 45. Hôte relancé + client : celui qui rejoint voit les planches et les gens, leur parle et leur fait signe ==="
demarrer_hote --host --name=Hote --save=user://test_survivants.sav --sans-habitants
jouer --join=127.0.0.1 --name=Ami --test=survivants-suite
arreter_hote

echo "=== 47. La faune : le chevreuil qui detale, le coup de fusil, depecer, le corbeau qui s'envole, le rat au couteau ==="
seul faune --sans-habitants

echo "=== 46. Le mode test : donner, faire apparaître, invisible, invincible, tuer, voler, aller ailleurs, l'heure, se soigner ; refusé hors du mode test ==="
seul triches --sans-habitants --triche

echo "=== 48. Le confort : menu d'Échap et pause, réglages, vue lissée, d'où vient un coup, un mur étouffe les sons ==="
seul confort --sans-habitants

echo "=== 49. Les gens : s'arrêter quand on leur parle, fuir ou se défendre, les témoins, l'arme pointée, le coup de feu ==="
seul gens --sans-habitants

echo "=== 50. L'éclairage des pièces : l'interrupteur, les habitants, les horaires, la coupure, le groupe ==="
seul lumieres --sans-habitants --vie-normale=100000

echo "=== 51. La vie de tous les jours : s'occuper chez soi, dormir au lit, travailler, causer ==="
seul quotidien --sans-habitants --vie-normale=100000

echo "=== 52. Se secourir : à terre, relevé, traîné, tendre un objet, celui qui vient après, le trot, les jours d'après ==="
seul secours --sans-habitants

rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Walker Z"/test*.sav
rm -rf "$tmp"
echo "=== Total des échecs : $total ==="
exit "$total"
