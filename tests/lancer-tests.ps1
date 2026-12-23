# Rejoue les scenarios de scripts/autotest.gd sans fenetre et affiche les echecs.
# Utilise un port et des sauvegardes de test : une partie deja ouverte n'est pas genee.
#   powershell -ExecutionPolicy Bypass -File tests\lancer-tests.ps1
# Ajouter -Tout pour afficher aussi les verifications reussies.
param([switch]$Tout)

$ErrorActionPreference = 'Continue'
$godot = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v*_win64_console.exe" | Select-Object -First 1).FullName
if (-not $godot) { "Godot est introuvable (winget install GodotEngine.GodotEngine)."; exit 1 }
$proj = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path $env:TEMP 'walkerz-tests'
New-Item -ItemType Directory -Force $tmp | Out-Null
$port = 24999
$total = 0

function Show-Lines {
    param($Lines)
    $kept = $Lines | Where-Object { $_ -match 'TEST|ERROR|SCRIPT|WARNING|at:|\[\d+\]' }
    if (-not $Tout) { $kept = $kept | Where-Object { $_ -notmatch ': OK$' } }
    $kept
}

function Invoke-Game {
    param([string[]]$GameArgs)
    $out = & $godot --headless --path $proj -- @GameArgs "--port=$port" 2>&1 | ForEach-Object { "$_" }
    Show-Lines $out
    $script:total += $LASTEXITCODE
    "   -> code de sortie $LASTEXITCODE"
}

function Start-TestHost {
    param([string[]]$GameArgs)
    $all = @('--headless', '--path', "`"$proj`"", '--') + $GameArgs + @("--port=$port")
    $p = Start-Process -FilePath $godot -ArgumentList $all -RedirectStandardOutput "$tmp\host.log" -RedirectStandardError "$tmp\host.err" -PassThru -WindowStyle Hidden
    Start-Sleep -Seconds 6
    return $p
}

function Stop-TestHost {
    param($Process)
    Stop-Process -Id $Process.Id -Force
    Start-Sleep -Milliseconds 500
    $log = @(Get-Content "$tmp\host.log" -ErrorAction SilentlyContinue) + @(Get-Content "$tmp\host.err" -ErrorAction SilentlyContinue)
    $bad = $log | Where-Object { $_ -match 'ERROR|SCRIPT|WARNING|at:|\[\d+\]' }
    if ($bad) { "   journal de l'hote :"; $bad | Select-Object -First 30; $script:total += 1 } else { "   journal de l'hote : aucune erreur" }
}

# Pour un hote qui joue lui-meme un scenario : on attend qu'il ait fini et on compte ses echecs.
function Wait-TestHost {
    param($Process)
    if (-not $Process.WaitForExit(120000)) { Stop-Process -Id $Process.Id -Force; "   l'hote n'a pas fini a temps"; $script:total += 1; return }
    $log = @(Get-Content "$tmp\host.log" -ErrorAction SilentlyContinue) + @(Get-Content "$tmp\host.err" -ErrorAction SilentlyContinue)
    Show-Lines $log
    $script:total += $Process.ExitCode
    "   -> code de sortie de l'hote $($Process.ExitCode)"
}

function Invoke-Solo {
    param([string]$Scenario, [string[]]$More = @())
    Invoke-Game (@('--host', '--new', '--name=Hote', "--save=user://test_$Scenario.sav", "--test=$Scenario") + $More)
}

"=== 0. Tests unitaires ==="
$out = & $godot --headless --path $proj --script res://tests/unit.gd 2>&1 | ForEach-Object { "$_" }
$out | Where-Object { $_ -match 'UNIT|ERROR|SCRIPT' }
$total += $LASTEXITCODE
"   -> code de sortie $LASTEXITCODE"

"=== 1. Hote seul : objets, inventaire, fabrication ==="
Invoke-Solo 'objets'

"=== 2. Hote + client : objets ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=objets')
Stop-TestHost $h

"=== 3. Hote relance + meme client : persistance ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_mp.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=persistance')
Stop-TestHost $h

"=== 3 bis. Hote + client : les demandes d'un joueur qui a rejoint ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp2.sav', '--fatigue=60')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=reseau')
Stop-TestHost $h

"=== 4. Combat ==="
Invoke-Solo 'combat' @('--sans-habitants')
"=== 5. Mort et retour ==="
Invoke-Solo 'mort' @('--sans-habitants')
"=== 6. Poursuite jusque dans une maison ==="
Invoke-Solo 'poursuite' @('--sans-habitants')
"=== 7. Le corps : soif, robinet, sommeil, morsure ==="
Invoke-Solo 'corps' @('--sans-habitants')
"=== 8. L'animal de compagnie ==="
Invoke-Solo 'animal' @('--sans-habitants', '--profil=employe::chien')
"=== 9. De la vie normale au bombardement ==="
Invoke-Solo 'epidemie' @('--heure=17.6')
"=== 10. Le remede ==="
Invoke-Solo 'remede' @('--sans-habitants')
"=== 11. La foret : cueillette, riviere, vue sous les arbres ==="
Invoke-Solo 'foret' @('--sans-habitants')
"=== 12. Fouiller les meubles : placard, frigo, epicerie, pillards, bombe ==="
Invoke-Solo 'fouille'
"=== 13. Hote relance : ce qui etait range l'est reste ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_fouille.sav', '--test=fouille-suite')
"=== 14. Hote + client : fouiller ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp3.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=fouille')
Stop-TestHost $h
"=== 15. Hote relance + meme client : les meubles ont garde leur contenu ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_mp3.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=fouille-suite')
Stop-TestHost $h

"=== 16. Blessures et soins : morsure au bras, pansements, attelle, boiterie ==="
Invoke-Solo 'blessures' @('--sans-habitants')
"=== 17. Hote blesse + client infirmier : soigner un autre joueur ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp4.sav', '--test=blesse', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=soigneur', '--profil=infirmier::aucun')
Wait-TestHost $h

"=== 18. Les morts en nombre : bruit, dernier endroit connu, tete ou corps, rampant ==="
Invoke-Solo 'horde' @('--sans-habitants')
"=== 19. Les fenetres : ouvrir, briser, enjamber, se couper, barricader ==="
Invoke-Solo 'fenetres' @('--sans-habitants')
"=== 20. Hote relance : l'etat des fenetres est reste ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_fenetres.sav', '--test=fenetres-suite', '--sans-habitants')
"=== 21. Hote relance + client : celui qui rejoint recoit l'etat des fenetres ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_fenetres.sav', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=fenetres-suite')
Stop-TestHost $h

"=== 22. Savoir-faire et moral : apprendre en faisant, lire, l'arme qui s'use moins, panique et reconfort ==="
Invoke-Solo 'savoir' @('--sans-habitants')
"=== 23. Hote relance : ce qu'on a appris et le moral sont restes ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_savoir.sav', '--test=savoir-suite', '--sans-habitants')

"=== 24. Vivre en autonomie : groupe electrogene, potager, soupe, viande salee, peche, collet, buches, pompe, poele ==="
Invoke-Solo 'autonomie' @('--sans-habitants', '--vie-normale=100000')
"=== 25. Hote relance : la parcelle, le groupe en marche, le collet et le poele sont restes ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_autonomie.sav', '--test=autonomie-suite', '--sans-habitants', '--vie-normale=100000')
"=== 26. Hote relance + client : celui qui rejoint les voit, arrose et coupe le groupe ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_autonomie.sav', '--sans-habitants', '--vie-normale=100000')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=autonomie-suite')
Stop-TestHost $h

"=== 27. Les deux mains, la planche posee puis clouee marteau en main, les clous arraches un a un, le mort qui prefere la fenetre brisee ==="
Invoke-Solo 'mains' @('--sans-habitants')
"=== 28. Sous l'evier, sous le lit, voitures, corps, frigo d'immeuble ; lampadaires et fenetres eclairees ==="
Invoke-Solo 'finitions' @('--sans-habitants', '--heure=20')
"=== 29. Hote + client : sac, batte, lampe allumee, placard ouvert et boiterie vus par l'autre ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp5.sav', '--test=montre', '--sans-habitants', '--heure=22')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=regarde')
Wait-TestHost $h

"=== 30. La physique : corps qui tombent, table poussee contre la porte, frigo tire a deux, bouteille lancee ==="
Invoke-Solo 'physique' @('--sans-habitants')
"=== 31. Hote relance : les meubles sont restes deplaces, avec leur contenu ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_physique.sav', '--test=physique-suite', '--sans-habitants')
"=== 32. Hote relance + client : celui qui rejoint voit les meubles deplaces et les pousse ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_physique.sav', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=physique-suite')
Stop-TestHost $h

"=== 33. La foule : douze morts au meme point s'ecartent, huit s'entassent devant une porte, soixante-dix en marche ==="
Invoke-Solo 'foule' @('--sans-habitants')
"=== 34. La table ou l'on pose, la cuisiniere a gaz ou electrique, le poele et la pompe qu'on ne traverse plus ==="
Invoke-Solo 'cuisine' @('--sans-habitants')
"=== 35. Hote relance : la bouteille de gaz videe l'est restee ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_cuisine.sav', '--test=cuisine-suite', '--sans-habitants')
"=== 36. Hote relance + client : celui qui rejoint pose sur la table, pose une planche, la cloue, l'arrache ; le gaz reste vide ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_cuisine.sav', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=cuisine-suite')
Stop-TestHost $h

"=== 37. Serrures : commerces et maisons fermes la nuit, la cle, le verrou, la batte, le pied-de-biche, l'alarme, le rideau a l'annonce ==="
Invoke-Solo 'serrures' @('--heure=5')
"=== 38. La voiture : les fils, le contact, rouler, l'essence, le mur, le mort fauche, le bidon, l'alarme ==="
Invoke-Solo 'voiture' @('--sans-habitants')
"=== 39. Hote relance : la voiture est restee ou on l'a laissee, les serrures en l'etat ; on repart avec ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_voiture.sav', '--test=voiture-suite', '--sans-habitants')
"=== 40. Hote relance + client : celui qui rejoint voit la voiture deplacee, y monte, demarre et roule ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_voiture.sav', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=voiture-suite')
Stop-TestHost $h
"=== 41. Les armes a feu : ou l'on en trouve, tirer, le clic a vide, recharger, l'enrayement, la main qui tremble, le fusil ==="
Invoke-Solo 'armes' @('--sans-habitants')

"=== 42. Ce qui se croise : tirer endormi, porte a cle et barricadee, groupe emporte en marche, objet en vol sauvegarde, siphon et voiture partie, choc avec un passager ==="
Invoke-Solo 'interactions' @('--sans-habitants')

"=== 43. Les survivants : manger ses reserves, clouer, sortir chercher, se regrouper, mourir de faim, la lumiere ; frapper, parler, tendre, faire signe, voler, les coups ==="
Invoke-Solo 'survivants' @('--sans-habitants')
"=== 44. Hote relance : planches, temperaments, confiance, deuil et foyers sont restes ; un corps qui ne se releve pas pourrit ==="
Invoke-Game @('--host', '--name=Hote', '--save=user://test_survivants.sav', '--test=survivants-suite', '--sans-habitants')
"=== 45. Hote relance + client : celui qui rejoint voit les planches et les gens, leur parle et leur fait signe ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test_survivants.sav', '--sans-habitants')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=survivants-suite')
Stop-TestHost $h
"=== 47. La faune : le chevreuil qui detale, le coup de fusil, depecer, le corbeau qui s'envole, le rat au couteau ==="
Invoke-Solo 'faune' @('--sans-habitants')

"=== 46. Le mode test : donner, faire apparaitre, invisible, invincible, tuer, voler, aller ailleurs, l'heure, se soigner ; refuse hors du mode test ==="
Invoke-Solo 'triches' @('--sans-habitants', '--triche')

"=== 48. Le confort : menu d'Echap et pause, reglages, vue lissee, d'ou vient un coup, un mur etouffe les sons ==="
Invoke-Solo 'confort' @('--sans-habitants')

"=== 49. Les gens : s'arreter quand on leur parle, fuir ou se defendre, les temoins, l'arme pointee, le coup de feu ==="
Invoke-Solo 'gens' @('--sans-habitants')

"=== 50. L'eclairage des pieces : l'interrupteur, les habitants, les horaires, la coupure, le groupe ==="
Invoke-Solo 'lumieres' @('--sans-habitants', '--vie-normale=100000')

"=== 51. La vie de tous les jours : s'occuper chez soi, dormir au lit, travailler, causer ==="
Invoke-Solo 'quotidien' @('--sans-habitants', '--vie-normale=100000')

"=== 52. Se secourir : a terre, releve, traine, tendre un objet, celui qui vient apres, le trot, les jours d'apres ==="
Invoke-Solo 'secours' @('--sans-habitants')

Remove-Item "$env:APPDATA\Godot\app_userdata\Walker Z\test*.sav" -ErrorAction SilentlyContinue
"=== Total des echecs : $total ==="
exit $total
