#!/usr/bin/env bash
# Rejoue les scénarios de scripts/autotest.gd sans fenêtre et affiche les échecs.
# Même déroulé que lancer-tests.ps1, pour Linux (sessions dans le cloud, intégration continue).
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
		grep -E 'TEST|ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$1"
	else
		grep -E 'TEST|ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$1" | grep -v ': OK$'
	fi
}

jouer() {
	timeout 150 "$godot" --headless --path "$proj" -- "$@" "--port=$port" >"$tmp/jeu.log" 2>&1
	local code=$?
	montrer "$tmp/jeu.log"
	total=$((total + code))
	echo "   -> code de sortie $code"
}

hote_pid=0
demarrer_hote() {
	"$godot" --headless --path "$proj" -- "$@" "--port=$port" >"$tmp/hote.log" 2>&1 &
	hote_pid=$!
	sleep 4
}

arreter_hote() {
	kill -9 "$hote_pid" 2>/dev/null
	wait "$hote_pid" 2>/dev/null
	sleep 0.5
	if grep -qE 'ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$tmp/hote.log"; then
		echo "   journal de l'hôte :"
		grep -E 'ERROR|SCRIPT|WARNING|at:|\[[0-9]+\]' "$tmp/hote.log" | head -30
		total=$((total + 1))
	else
		echo "   journal de l'hôte : aucune erreur"
	fi
}

echo "=== 1. Hôte seul : combat ==="
jouer --host --new --name=Hote --save=user://test1.sav --test=combat

echo "=== 2. Hôte + client : combat ==="
demarrer_hote --host --new --name=Hote --save=user://test2.sav
jouer --join=127.0.0.1 --name=Ami --test=combat
arreter_hote

echo "=== 3. Hôte relancé + même client : persistance ==="
demarrer_hote --host --name=Hote --save=user://test2.sav
jouer --join=127.0.0.1 --name=Ami --test=persistance
arreter_hote

echo "=== 4. Hôte + client : mort et réapparition ==="
demarrer_hote --host --new --name=Hote --save=user://test3.sav
jouer --join=127.0.0.1 --name=Lea --test=mort
arreter_hote

echo "=== 5. Hôte seul : mort et réapparition ==="
jouer --host --new --name=Hote --save=user://test4.sav --test=mort

echo "=== 6. Hôte seul : poursuite jusque dans une maison ==="
jouer --host --new --name=Hote --save=user://test5.sav --test=poursuite

rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Walker Z"/test*.sav
rm -rf "$tmp"
echo "=== Total des échecs : $total ==="
exit "$total"
