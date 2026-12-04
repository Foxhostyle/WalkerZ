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
    Start-Sleep -Seconds 4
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

"=== 1. Hote seul : combat ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test1.sav', '--test=combat')

"=== 2. Hote + client : combat ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test2.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--tenue=4,9,7,1,8,5', '--test=combat')
Stop-TestHost $h

"=== 3. Hote relance + meme client : persistance ==="
$h = Start-TestHost @('--host', '--name=Hote', '--save=user://test2.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=persistance')
Stop-TestHost $h

"=== 4. Hote + client : mort et reapparition ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test3.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Lea', '--test=mort')
Stop-TestHost $h

"=== 5. Hote seul : mort et reapparition ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test4.sav', '--test=mort')

"=== 6. Hote seul : poursuite jusque dans une maison ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test5.sav', '--test=poursuite')

"=== 7. Hote seul : le corps (souffle, soif, plaies, soins, maladie) ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test6.sav', '--test=survie')

"=== 8. Hote seul : portes et fenetres ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test7.sav', '--test=lieux')

"=== 9. Hote seul : le combat, seule la tete tue ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test8.sav', '--test=cerveau')

"=== 10. Hote seul : le grand monde, par dalles ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test9.sav', '--test=monde')

"=== 11. Hote + client : le grand monde, vu d'un invite ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test10.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=monde')
Stop-TestHost $h

"=== 12. Hote seul : le gibier, la chasse, la piste ==="
Invoke-Game @('--host', '--new', '--name=Hote', '--save=user://test11.sav', '--test=chasse')

"=== 13. Hote + client : le gibier vu d'un invite ==="
$h = Start-TestHost @('--host', '--new', '--name=Hote', '--save=user://test12.sav')
Invoke-Game @('--join=127.0.0.1', '--name=Ami', '--test=chasse')
Stop-TestHost $h

Remove-Item "$env:APPDATA\Godot\app_userdata\Walker Z\test*.sav*" -Recurse -ErrorAction SilentlyContinue
"=== Total des echecs : $total ==="
exit $total
