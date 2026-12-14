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
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test_mp2.sav')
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

Remove-Item "$env:APPDATA\Godot\app_userdata\Walker Z\test*.sav" -ErrorAction SilentlyContinue
"=== Total des echecs : $total ==="
exit $total
