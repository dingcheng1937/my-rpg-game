#requires -Version 7.0
# $stage = & .\tools\rpg\stage.ps1
# & $godot --headless --path $stage --import
# Stage the actual working files, including any uncommitted changes.
[CmdletBinding()]
param([switch] $Tactics, [switch] $Journey, [switch] $Defense, [switch] $Survival, [switch] $Trilane)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if ($Trilane) { $Survival = $true }
$main = if ($Trilane) { 'scenes/trilane/trilane.tscn' } elseif ($Survival) { 'scenes/rpg/survival/survival.tscn' } elseif ($Defense) { 'scenes/rpg/tactics/defense.tscn' } elseif ($Journey) { 'scenes/rpg/tactics/journey.tscn' } elseif ($Tactics) { 'scenes/rpg/tactics/tactics.tscn' } else { 'scenes/rpg/main.tscn' }
$rpg = @(Get-ChildItem -LiteralPath "$root/scenes/rpg" -Recurse -File |
    Where-Object Extension -In '.gd','.tscn' |
    ForEach-Object { [IO.Path]::GetRelativePath($root, $_.FullName).Replace('\','/') } | Sort-Object)
$entries = @('scenes/rpg/main.tscn', 'scenes/rpg/hunt_party.tscn', 'scenes/rpg/tactics/tactics.tscn', 'scenes/rpg/tactics/journey.tscn', 'scenes/rpg/tactics/defense.tscn')
$entries += 'scenes/rpg/survival/survival.tscn'
if ($Trilane) {
    $entries += $main
    $rpg += @(Get-ChildItem -LiteralPath "$root/scenes/trilane" -Recurse -File |
        Where-Object Extension -In '.gd','.tscn' |
        ForEach-Object { [IO.Path]::GetRelativePath($root, $_.FullName).Replace('\','/') } | Sort-Object)
}
foreach ($entry in $entries) {
    if ($entry -cnotin $rpg) { throw "Missing RPG scene: $entry" }
}
$huntTests = @('controls_test', 'enemy_ai_test', 'run_test')
if ($Survival) {
    $huntTests += 'battle_test','skill_draft_test','skill_runtime_test','recipes_test','item_effects_test',
        'gear_ui_test','forge_ui_test','supplies_test'
}
$hunt = $huntTests | ForEach-Object { "scenes/hunt/tests/$_.gd" }
$pending = [Collections.Generic.Queue[string]]::new()
foreach ($path in $rpg + $hunt) { $pending.Enqueue($path) }

# A different directory and application name isolate imports, logs and user://.
$id = [guid]::NewGuid().ToString('N')
$folder = Join-Path $root ".godot/rpg-stage-$id"
$project = Join-Path $folder 'project'
New-Item -Path $project -ItemType Directory | Out-Null
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
while ($pending.Count) {
    $path = $pending.Dequeue()
    if (!$seen.Add($path)) { continue }
    $valley = $Trilane -and $path -cmatch '^scenes/trilane/([\w/-]+\.(gd|tscn)|valley\.tres)$'
    if ($path -match '(^|/)\.\.?(/|$)|[\\:]' -or
        (!$valley -and $path -cnotmatch '^(combat/core\.gd|scenes/rpg/[\w/-]+\.(gd|tscn|gdshader)|scenes/hero_lab/(roster_data|encounter_data|costumes|symbols|pixels|companions)\.gd|scenes/hunt/(main\.tscn|tests/\w+\.gd|classic/(arsenal|encounters|battle_art)\.gd)|scenes/(hunt|arena_trial|frontline|wave_trial)/\w+\.gd|tools/wave_trial/headless\.gd|Sprites/.+\.png|Audio/Sounds/.+\.wav)$')) {
        throw "Unexpected dependency: $path"
    }
    $target = Join-Path $project $path
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy((Join-Path $root $path), $target)
    if ($path -notmatch '\.(gd|tscn|gdshader)$') { continue }
    foreach ($match in [regex]::Matches([IO.File]::ReadAllText($target), '["'']res://([^"''\r\n]+)["'']')) {
        $ref = $match.Groups[1].Value
        # Test output directories and the optional F4 mode are not inputs.
        if ($ref -match '^(build|\.godot)/') { continue }
        if ($path -eq 'scenes/hunt/main.tscn' -and $ref -eq 'scenes/hunt/classic.tscn') { continue }
        $pending.Enqueue($ref)
    }
}
foreach ($required in @('scenes/hunt/combat.gd','scenes/hunt/hero_profiles.gd',
    'scenes/hunt/spellcraft.gd','scenes/hunt/ranger_pose.gd','Sprites/Hunt/Guard/Idle.png',
    'Sprites/Hunt/Guard/Walk.png','Sprites/Hunt/Guard/Attack.png')) {
    if (!$seen.Contains($required)) { throw "Hunt v4 dependency missing: $required" }
}

$config = @"
config_version=5
[application]
config/name="RpgSquad-$id"
run/main_scene="res://$main"
config/features=PackedStringArray("4.8", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"@
[IO.File]::WriteAllText("$project/project.godot", $config)

# Publish the manifest only if the sources still match the snapshot.
$files = foreach ($path in ($seen | Sort-Object)) {
    $hash = (Get-FileHash -LiteralPath "$project/$path" -Algorithm SHA256).Hash
    if ($hash -ne (Get-FileHash -LiteralPath "$root/$path" -Algorithm SHA256).Hash) {
        throw "Source changed while staging: $path. Run stage.ps1 again."
    }
    [ordered]@{path=$path; sha256=$hash}
}
$baseCommit = if (Test-Path -LiteralPath "$root/.git") { git -C $root rev-parse HEAD }
[ordered]@{
    baseline = 'Hunt v4 (working tree)'
    base_commit = $baseCommit
    main = $main
    entries = $entries
    tests = @($rpg | Where-Object { $_ -match '/tests/.*_test\.gd$' }) + $hunt
    files = $files
} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$folder/manifest.json" -Encoding utf8
$project
