#requires -Version 7.0
# Each run snapshots the current v4 dependency set and tests it independently.
[CmdletBinding()]
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [switch] $ExportWindows,
    [switch] $Tactics,
    [switch] $Journey,
    [switch] $Defense,
    [switch] $Survival,
    [switch] $Trilane,
    [string[]] $Tests
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$selected = $PSBoundParameters.ContainsKey('Tests')
if ($selected -and $ExportWindows) { throw 'Windows export requires a full run. Omit -Tests.' }
if ($selected -and (!$Tests -or @($Tests -match '^\s*$').Count)) {
    throw 'Specify non-empty test names with -Tests.'
}
$timer = [Diagnostics.Stopwatch]::StartNew()
if ($Trilane) { $Survival = $true }
$project = & (Join-Path $PSScriptRoot 'stage.ps1') -Tactics:$Tactics -Journey:$Journey -Defense:$Defense -Survival:$Survival -Trilane:$Trilane
$folder = Split-Path -Parent $project
$profileRoot = [IO.Directory]::CreateDirectory("$folder/profile").FullName
if ($ExportWindows -and $Survival) {
    [IO.File]::Copy("$PSScriptRoot/survival-replay.txt","$folder/survival-replay.txt")
    $tape = if ($Trilane) { 'trilane-replay.txt' } else { 'survival-rogue-replay.txt' }
    [IO.File]::Copy("$PSScriptRoot/$tape","$folder/$tape")
}
$manifest = Get-Content -LiteralPath "$folder/manifest.json" -Raw | ConvertFrom-Json
Write-Output "Snapshot: $folder ($($manifest.files.Count) files)"
$entries = $manifest.entries
$cases = $manifest.tests
$scope = 'Full'
if ($selected) {
    $scope = 'Selected'
    $entries = @($manifest.main)
    $names = @($cases | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })
    foreach ($testName in $Tests) {
        if (@($names -ceq $testName).Count -ne 1) {
            throw "Unknown or ambiguous test '$testName'. Available: $($names -join ', ')"
        }
    }
    $cases = @($cases | Where-Object { $Tests -ccontains [IO.Path]::GetFileNameWithoutExtension($_) })
}
Write-Output "$scope | $($manifest.main) | $($cases.Count) tests: $($cases -join ', ')"
$stageTime = $timer.Elapsed.TotalSeconds

function Invoke-SquadCheck([string] $label, [string[]] $arguments) {
    $log = Join-Path $folder "$label.log"
    # Keep generated settings and caches in this snapshot. For an installed
    # export template, Godot must still be able to see its normal location.
    $previousProfile = $env:APPDATA
    try {
        if ($label -ne 'export' -or $custom) { $env:APPDATA = $profileRoot }
        $output = & $Godot --headless --path $project --log-file $log @arguments 2>&1
    } finally {
        $env:APPDATA = $previousProfile
    }
    $failed = $LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $log)
    if (!$failed) {
        $failed = Select-String -LiteralPath $log -Pattern '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -Quiet
    }
    if ($failed) {
        $output | Select-Object -Last 18 | Write-Host
        throw "Godot $label failed. Inspect $log"
    }
    if ($label.EndsWith('_test')) {
        if (!($output -match '\b[1-9]\d* checks, 0 failure(s|\(s\))$')) {
            throw "No passing test summary for $label. Inspect $log"
        }
        $output | Where-Object {$_ -match 'checks|failures|v4 | damage |camp won|^Journey |^Defense '}
    } else { Write-Output "$label OK" }
}
Invoke-SquadCheck 'import' @('--import')
$importTime = $timer.Elapsed.TotalSeconds
foreach ($entry in $entries) {
    Invoke-SquadCheck ([IO.Path]::GetFileNameWithoutExtension($entry)) @('--quit-after','8',"res://$entry")
}
$sceneTime = $timer.Elapsed.TotalSeconds
foreach ($test in $cases) {
    Invoke-SquadCheck ([IO.Path]::GetFileNameWithoutExtension($test)) @('--script',"res://$test")
}
$testTime = $timer.Elapsed.TotalSeconds
Write-Output ('{0} passed ({1} tests) | stage {2:F2}s, import {3:F2}s, scenes {4:F2}s, tests {5:F2}s, total {6:F2}s' -f
    $scope, $cases.Count, $stageTime, ($importTime-$stageTime), ($sceneTime-$importTime), ($testTime-$sceneTime), $testTime)
if (!$ExportWindows) { return }

# Godot's selected-scene export can omit GDScript preloads on a cold import.
# The stage has already followed the resource graph. Exclude the test harnesses.
$template = Join-Path (Split-Path -Parent $folder) 'export-env/Godot/export_templates/4.8.stable/windows_release_x86_64.exe'
$custom = if (Test-Path -LiteralPath $template) { $template.Replace('\','/') } else { '' }
$preset = @"
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter="scenes/rpg/tests/*,scenes/trilane/tests/*,scenes/hunt/tests/*,scenes/hunt/main.tscn,scenes/hunt/main.gd,tools/*"
[preset.0.options]
custom_template/release="$custom"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
"@
[IO.File]::WriteAllText("$project/export_presets.cfg",$preset)
$app = if ($Trilane) { 'EmberTrilane-683d' } elseif ($Survival) { 'EmberHuntSquad-683d' } elseif ($Defense) { 'EmberDefense' } elseif ($Journey) { 'EmberJourney' } elseif ($Tactics) { 'EmberTactics' } else { 'EmberSquad' }
if ($Survival) {
    # Stage tests get a fresh user:// directory. Releases share only this
    # mode's record across builds, independently of the larger RPG project.
    $settings = [IO.File]::ReadAllText("$project/project.godot")
    $identity = if ($Trilane) { 'EmberTrilane' } else { 'EmberSurvival' }
    $settings = $settings -replace 'config/name="RpgSquad-[0-9a-f]+"', ('config/name="' + $identity + '"')
    [IO.File]::WriteAllText("$project/project.godot", $settings)
}
$build = Join-Path $PSScriptRoot "../../build/$app"
# Keep each survival executable paired with its matching catalogue.
if ($Survival -and (Test-Path -LiteralPath "$build/$app.exe")) {
    $build += '-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
}
[void][IO.Directory]::CreateDirectory($build)
$name = $app
if (Test-Path -LiteralPath "$build/$name.exe") { $name += '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') }
$binary = Join-Path $folder "$name.exe"
Invoke-SquadCheck 'export' @('--export-release','Windows Desktop',$binary)
if (!(Test-Path -LiteralPath $binary)) { throw 'Missing Windows executable' }
$resources = @('combat/core.gdc','rpg/party_battle.gdc','rpg/party_field.gdc','rpg/hunt_battle.gdc','hunt/combat.gdc','hunt/spellcraft.gdc')
$hasTactics = $Defense -or $Journey -or $Tactics -or $Survival
if ($Survival) {
    $resources += 'rpg/survival/main.gdc','rpg/survival/hud.gdc','rpg/survival/dialogs.gdc',
        'rpg/survival/field.gdc','rpg/survival/battle.gdc','rpg/survival/member.gdc',
        'rpg/survival/party_items.gdc','rpg/survival/orders.gdc','rpg/survival/growth.gdc',
        'rpg/survival/loot.gdc','rpg/survival/gear_panel.gdc','rpg/survival/forge_panel.gdc','rpg/survival/team_forge.gdc',
        'rpg/survival/wilds.gdc','rpg/survival/team_magic.gdc','rpg/survival/replay.gdc',
        'rpg/survival/rogue_book.gdc','rpg/survival/rogue_magic.gdc','rpg/survival/rogue_allies.gdc',
        'rpg/survival/rogue_creeps_683d.gdc','rpg/survival/rogue_camps.gdc','rpg/survival/rogue_camp_ai.gdc','rpg/survival/rogue_art.gdc',
        'rpg/survival/rogue_guard_sprites.gdc',
        'hero_lab/roster_data.gdc','hero_lab/costumes.gdc',
        'hero_lab/symbols.gdc','hero_lab/companions.gdc','hero_lab/pixels.gdc',
        'hunt/classic/arsenal.gdc','hunt/classic/encounters.gdc','hunt/classic/battle_art.gdc',
        'hunt/hero_profiles.gdc','hunt/gear_panel.gdc','hunt/forge_panel.gdc','hunt/loadout.gdc',
        'hunt/items.gdc','hunt/item_effects.gdc','hunt/supplies.gdc','frontline/hero_data.gdc',
        'frontline/lane_data.gdc','frontline/forge_data.gdc','frontline/abilities.gdc','frontline/opening_art.gdc'
    if (Select-String -LiteralPath "$folder/export.log" -SimpleMatch '/tests/' -Quiet) {
        throw 'Unexpected test resources in export'
    }
}
if ($Trilane) {
    $resources += 'trilane/main.gdc','trilane/battle.gdc','trilane/camps.gdc','trilane/field.gdc',
        'trilane/hud.gdc','trilane/valley.gdc','trilane/valley.tres','Trilane/Valley.png','Trilane/Map.png'
}
if (Select-String -LiteralPath "$folder/export.log" -Pattern '\.w3x|war3map\.|tools/trilane/|node_modules/' -Quiet) {
    throw 'Unexpected source map or conversion tools in export'
}
if (!$Trilane -and (Select-String -LiteralPath "$folder/export.log" -Pattern '/(scenes|Sprites)/trilane/' -Quiet)) {
    throw 'Original mode unexpectedly includes trilane resources'
}
if ($hasTactics) {
    $resources += 'rpg/journey_battle.gdc','rpg/tactics/journey_art.gdc','rpg/tactics/journey_hud.gdc'
    $resources += 'rpg/defense_battle.gdc','rpg/defense/abilities.gdc','rpg/defense/economy.gdc','rpg/tactics/defense_hud.gdc'
}
foreach ($resource in $resources) {
    if (!(Select-String -LiteralPath "$folder/export.log" -SimpleMatch $resource -Quiet)) {
        throw "Export is missing $resource"
    }
}
$defaultScene = if ($Defense) { 'defense' } elseif ($Journey) { 'journey' } elseif ($Tactics) { 'hunt' } else { 'practice' }
$startupName = if ($hasTactics) { 'EmberTactics' } else { 'EmberSquad' }
$modes = @('practice','hunt','pressure')
if ($hasTactics) { $modes += 'journey','defense' }
if ($Survival) {
    $modes = @('survival')
    $defaultScene = 'survival'
    $startupName = 'EmberSurvival'
}
foreach ($scene in $modes) {
    $log = "standalone-$scene.log"
    $arguments = @('--headless','--verbose','--quit-after','12','--log-file',$log)
    if ($scene -ne $defaultScene) { $arguments += @('--',"--$scene") }
    $run = Start-Process -FilePath $binary -WorkingDirectory $folder -ArgumentList $arguments -WindowStyle Hidden -PassThru -Wait
    if ($run.ExitCode -ne 0 -or !(Test-Path -LiteralPath "$folder/$log") -or
        !(Select-String -LiteralPath "$folder/$log" -SimpleMatch "$startupName ready $scene 3" -Quiet) -or
        (Select-String -LiteralPath "$folder/$log" -Pattern '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -Quiet)) {
        throw "Standalone $scene failed. Inspect $folder/$log"
    }
    Write-Output "standalone $scene OK"
}
if ($Survival) {
    $ready = 'EmberSurvival ready survival 3 6.83d 斧王 / 矮人狙击手 / DOTA 术士  skills=30  items=188  neutrals=2'
    if (!(Select-String -LiteralPath "$folder/standalone-survival.log" -SimpleMatch $ready -Quiet)) {
        throw 'Unexpected survival roster or data'
    }
    if ($Trilane -and !(Select-String -LiteralPath "$folder/standalone-survival.log" -SimpleMatch 'EmberTrilane ready true camps=37' -Quiet)) {
        throw 'Standalone did not start the trilane map'
    }
    & "$PSScriptRoot/verify-replay.ps1" -Binary $binary -Trilane:$Trilane
    Invoke-SquadCheck 'catalogue' @('--script','res://scenes/rpg/tests/survival_catalogue.gd')
    $index = [IO.File]::ReadAllText("$folder/catalogue.log")
    $heading = $index.IndexOf('# 烬林 · 小队追猎 6.83d 装备与配方',[StringComparison]::Ordinal)
    if ($heading -lt 0 -or [regex]::Matches($index,'(?m)^\| (?!物品 \||---)').Count -ne 188 -or
        !$index.Contains('Z、X、C、V、N、M') -or !$index.Contains('主动惠及 260 范围内的队友')) {
        throw 'Incorrect equipment index'
    }
    $launcher = [IO.File]::ReadAllText("$PSScriptRoot/portable.cmd").Replace('EmberHuntSquad-683d.exe',"$name.exe")
    [IO.File]::WriteAllText("$build/便携启动.cmd",($launcher -replace '\r?\n',"`r`n"),[Text.Encoding]::ASCII)
    [IO.File]::WriteAllText("$build/装备与配方.md",$index.Substring($heading).TrimEnd() + [Environment]::NewLine)
}
$release = Join-Path (Resolve-Path -LiteralPath $build).Path "$name.exe"
[IO.File]::Copy($binary,$release)
Write-Output "Windows: $release"
Write-Output ('Export and startup {0:F2}s' -f ($timer.Elapsed.TotalSeconds-$testTime))
