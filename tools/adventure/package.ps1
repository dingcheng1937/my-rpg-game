# pwsh -File tools/adventure/package.ps1 -Version 1
[CmdletBinding()]
param(
    [ValidateRange(1, 999999)] [int] $Version = 1,
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$scene = 'scenes/adventure/main.tscn'
$name = "EmberAdventure-v$Version"
$destination = Join-Path $root "build\$name"
if (Test-Path -LiteralPath $destination) { throw "$destination already exists. Choose a new -Version." }
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) { throw "Missing editor: $Godot" }

# Use an isolated project with no RPG autoloads and no changes to the main scene.
$temp = Join-Path $env:TEMP "$name-$([guid]::NewGuid().ToString('N'))"
$project = Join-Path $temp 'project'
$binary = Join-Path $temp "$name.exe"
Write-Host "Staging and logs: $temp"
$pending = [Collections.Generic.Queue[string]]::new()
$pending.Enqueue($scene)
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
while ($pending.Count -gt 0) {
    $path = $pending.Dequeue()
    if (-not $seen.Add($path)) { continue }
    if ($path -match '(^|/)\.\.?(/|$)|[\\:]' -or
        $path -cnotmatch '^(combat/core\.gd|scenes/adventure/(maps/)?[\w-]+\.(gd|tscn)|scenes/(hunt|arena_trial|frontline|wave_trial)/\w+\.gd|tools/wave_trial/csv_table\.gd|Sprites/.+\.png|Audio/Sounds/.+\.wav)$') {
        throw "Unexpected adventure dependency: $path"
    }
    $staged = Join-Path $project $path
    [void] [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($staged))
    [IO.File]::Copy((Join-Path $root $path), $staged)
    if ($path -match '\.(gd|tscn)$') {
        foreach ($ref in [regex]::Matches([IO.File]::ReadAllText($staged), '["'']res://([^"''\r\n]+)["'']')) {
            $pending.Enqueue($ref.Groups[1].Value)
        }
    }
}
Write-Host "Staged $($seen.Count) game resources."

# In a release Balance reads these next to the executable, outside the PCK.
$tables = 'heroes.csv', 'enemies.csv', 'items.csv', 'skills.csv'
$csv = Join-Path $temp 'design\adventure'
[void] [IO.Directory]::CreateDirectory($csv)
foreach ($table in $tables) {
    [IO.File]::Copy((Join-Path $root "design\adventure\$table"), (Join-Path $csv $table))
}
$settings = @"
config_version=5
[application]
config/name="$name"
run/main_scene="res://$scene"
config/features=PackedStringArray("4.8", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1152
window/size/window_height_override=648
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"@
$preset = @'
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
[preset.0.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
'@
[IO.File]::WriteAllText((Join-Path $project 'project.godot'), $settings)
[IO.File]::WriteAllText((Join-Path $project 'export_presets.cfg'), $preset)

function Invoke-AdventureStep([string] $step, [string] $program, [string[]] $arguments) {
    $log = Join-Path $temp "$step.log"
    Write-Host "$step ..."
    & $program --headless --log-file $log @arguments | Out-Null
    # The offline Windows build makes no TLS requests.
    $fatal = '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)'
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $log) -or
        (Select-String -LiteralPath $log -Pattern $fatal -Quiet)) {
        throw "Godot $step failed. Check $log"
    }
}
Invoke-AdventureStep 'import' $Godot @('--path', $project, '--import')
Invoke-AdventureStep 'export' $Godot @('--path', $project, '--export-release', 'Windows Desktop', $binary)
Invoke-AdventureStep 'smoke' $binary @('--quit-after', '6')

# Publish only the tested files, and refuse to replace another build.
New-Item -ItemType Directory -Path $destination | Out-Null
$distrib = Join-Path $destination 'design\adventure'
[void] [IO.Directory]::CreateDirectory($distrib)
foreach ($table in $tables) { [IO.File]::Copy((Join-Path $csv $table), (Join-Path $distrib $table)) }
[IO.File]::Copy($binary, (Join-Path $destination "$name.exe"))
Get-Item -LiteralPath (Join-Path $destination "$name.exe") | Select-Object FullName, Length
