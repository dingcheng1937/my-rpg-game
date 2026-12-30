# Isolated 64-bit release. No editor settings, autoloads, test scripts or save data.
[CmdletBinding()]
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [string] $OutputDirectory,
    [string] $StageParent = $env:TEMP
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $root 'build\EmberArena' }
$destination = [IO.Path]::GetFullPath((Join-Path $OutputDirectory 'EmberArena-Teams.exe'))
$temp = Join-Path ([IO.Path]::GetFullPath($StageParent)) ('ember-teams-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $temp 'project'
$binary = Join-Path $temp 'EmberArena-Teams.exe'
$utf8 = [Text.UTF8Encoding]::new($false)
Write-Host "Staging in $temp"
Write-Host "Destination $destination"
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) { throw "Godot not found at $Godot" }
$queue = [Collections.Generic.Queue[string]]::new()
$queue.Enqueue('scenes/team_battle/main.tscn')
$included = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
while ($queue.Count) {
    $file = $queue.Dequeue()
    if (-not $included.Add($file)) { continue }
    if ($file -match '(^|/)\.\.?(?:/|$)|[\\:]' -or
        $file -cnotmatch '^(scenes/(team_battle|auto_battle|wave_trial|frontline|arena_trial|hunt)/(main\.tscn|[A-Za-z0-9_]+\.gd)|Sprites/.+\.png|Audio/Sounds/.+\.wav)$') {
        throw "Unexpected dependency $file"
    }
    $source = Join-Path $root $file
    $target = Join-Path $project $file
    [void] [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy($source, $target)
    if ($file -match '\.(gd|tscn)$') {
        $text = [IO.File]::ReadAllText($source)
        foreach ($ref in [regex]::Matches($text,'["'']res://([^"''\r\n]+)["'']')) { $queue.Enqueue($ref.Groups[1].Value) }
    }
}
Write-Host "Included $($included.Count) game files."
$settings = @"
config_version=5
[application]
config/name="EmberArena-Teams"
run/main_scene="res://scenes/team_battle/main.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1152
window/size/window_height_override=648
window/size/mode=0
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"@
$presets = @"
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
"@
[IO.File]::WriteAllText((Join-Path $project 'project.godot'),$settings,$utf8)
[IO.File]::WriteAllText((Join-Path $project 'export_presets.cfg'),$presets,$utf8)

function Invoke-TeamsGodot([string]$label, [string[]]$options) {
    $log = Join-Path $temp "$label.log"
    & $Godot --headless --path $project --log-file $log @options | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $log -PathType Leaf) -or
        (Select-String -LiteralPath $log -Pattern '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -Quiet)) {
        throw "Godot failed at $label, see $log"
    }
    Write-Host "Godot $label OK"
}
Invoke-TeamsGodot 'import' @('--import')
Invoke-TeamsGodot 'start' @('--quit-after','5')
Invoke-TeamsGodot 'export' @('--export-release','Windows Desktop',$binary)
$stream = [IO.File]::OpenRead($binary)
try {
    [void]$stream.Seek(-4,[IO.SeekOrigin]::End)
    $footer = [byte[]]::new(4)
    if ($stream.Read($footer,0,4) -ne 4 -or [Text.Encoding]::ASCII.GetString($footer) -ne 'GDPC') {
        throw 'The embedded pack is missing.'
    }
} finally { $stream.Dispose() }
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
[IO.File]::Copy($binary,$destination,$true)
Get-Item -LiteralPath $destination | Select-Object FullName, Length, LastWriteTime
