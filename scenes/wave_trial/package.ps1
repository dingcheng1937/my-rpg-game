# Run with: pwsh -File .\scenes\wave_trial\package.ps1 [-Frontline | -FirstWave | -Arena | -Hunt | -ClassicHunt]
[CmdletBinding()]
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [switch] $Frontline,
    [switch] $FirstWave,
    [switch] $Arena,
    [switch] $Hunt,
    [switch] $ClassicHunt
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (([int]$Arena.IsPresent + [int]$Frontline.IsPresent + [int]$Hunt.IsPresent + [int]$FirstWave.IsPresent + [int]$ClassicHunt.IsPresent) -gt 1) { throw 'Choose only one scene per build.' }
$scene = if ($Hunt) { 'scenes/hunt/main.tscn' } elseif ($Arena) { 'scenes/arena_trial/main.tscn' } elseif ($Frontline) { 'scenes/frontline/main.tscn' } else { 'scenes/wave_trial/main.tscn' }
$build = Join-Path $root 'build'
$release = if ($Hunt) { 'EmberHunt-v4' } elseif ($Arena) { 'EmberOath-v2' } elseif ($Frontline) { 'EmberFront-v5' } else { 'WaveTrial-v2' }
if ($FirstWave) {
    $scene = 'scenes/frontline/first_wave.tscn'
    $release = 'FirstWave-683d'
}
if ($ClassicHunt) {
    $scene = 'scenes/hunt/classic.tscn'
    $release = 'EmberHunt-683d'
}
$destination = Join-Path $build "$release\$release.exe"
$temp = Join-Path ([IO.Path]::GetFullPath($env:TEMP)) ($release + '-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $temp 'project'
$binary = Join-Path $temp "$release.exe"
$utf8 = [Text.UTF8Encoding]::new($false)

if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) { throw "Missing Godot executable: $Godot" }
if (-not (Test-Path -LiteralPath (Join-Path $root $scene) -PathType Leaf)) { throw "Missing $scene" }
Write-Host "Staging in $temp"
Write-Host "Destination: $destination"

# Follow literal references from the entry point. Never include unrelated test
# scripts, project autoloads, import caches, or audio outside the sound library.
$pending = [Collections.Generic.Queue[string]]::new()
$pending.Enqueue($scene)
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
while ($pending.Count -gt 0) {
    $relative = $pending.Dequeue()
    if (-not $seen.Add($relative)) { continue }
    if ($relative -match '(^|/)\.\.?(?:/|$)|[\\:]' -or
        $relative -cnotmatch '^(scenes/frontline/first_wave\.tscn|scenes/hunt/classic(\.tscn|/[A-Za-z0-9_]+\.gd)|scenes/(wave_trial|frontline|arena_trial|hunt)/(main\.tscn|[A-Za-z0-9_]+\.gd)|Sprites/.+\.png|Audio/Sounds/.+\.wav)$') {
        throw "Unexpected resource in the demo: $relative"
    }
    $source = Join-Path $root $relative
    $target = Join-Path $project $relative
    [void] [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy($source, $target)
    if ($relative -match '\.(gd|tscn)$') {
        $text = [IO.File]::ReadAllText($target)
        foreach ($ref in [regex]::Matches($text, '["'']res://([^"''\r\n]+)["'']')) {
            $pending.Enqueue($ref.Groups[1].Value)
        }
    }
}
Write-Host "Staged $($seen.Count) files."
$settings = @"
config_version=5
[application]
config/name="$release"
run/main_scene="res://$scene"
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
$presets = @'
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
[IO.File]::WriteAllText((Join-Path $project 'project.godot'), $settings, $utf8)
[IO.File]::WriteAllText((Join-Path $project 'export_presets.cfg'), $presets, $utf8)

function Invoke-TrialGodot([string] $step, [string[]] $arguments) {
    $log = Join-Path $temp "$step.log"
    & $Godot --headless --path $project --log-file $log @arguments
    # This offline scene does not use TLS. Check other engine and script errors.
    $fatal = '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)'
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern $fatal -Quiet)) {
        throw "Godot $step failed. See $log"
    }
}
Invoke-TrialGodot 'import' @('--import')
Invoke-TrialGodot 'smoke' @('--quit-after', '3')
Invoke-TrialGodot 'export' @('--export-release', 'Windows Desktop', $binary)

if ($Hunt -or $ClassicHunt) {
    # Generate the index against the staged game data after export. The
    # generator itself is never included in the embedded game.
    $indexScript = 'scenes/hunt/tests/catalogue.gd'
    [IO.File]::Copy((Join-Path $root $indexScript), (Join-Path $project 'scenes/hunt/catalogue.gd'))
    Invoke-TrialGodot 'catalogue' @('--script', 'res://scenes/hunt/catalogue.gd') | Out-Null
    $markdown = [IO.File]::ReadAllText((Join-Path $temp 'catalogue.log'), $utf8)
    $heading = $markdown.IndexOf('# ', [StringComparison]::Ordinal)
    if ($heading -lt 0 -or -not $markdown.Contains('| 物品 |')) { throw 'Missing equipment index' }
    $markdown = $markdown.Substring($heading).TrimEnd() + [Environment]::NewLine
    if ($ClassicHunt) {
        $markdown = $markdown.Replace('# 烬林 · 荒野追猎 v4 装备与配方', '# 烬林 · 荒野追猎 6.83d 装备与配方')
    }
}

# Don't replace a previous build unless this executable contains a PCK.
$stream = [IO.File]::OpenRead($binary)
try {
    [void] $stream.Seek(-4, [IO.SeekOrigin]::End)
    $footer = [byte[]]::new(4)
    if ($stream.Read($footer, 0, 4) -ne 4 -or [Text.Encoding]::ASCII.GetString($footer) -ne 'GDPC') {
        throw "Embedded PCK missing from $binary"
    }
} finally {
    $stream.Dispose()
}
[void] [IO.Directory]::CreateDirectory($build)
$ignore = Join-Path $build '.gdignore'
if (-not (Test-Path -LiteralPath $ignore)) { [IO.File]::WriteAllText($ignore, '', $utf8) }
[void] [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
[IO.File]::Copy($binary, $destination, $true)
if ($Hunt -or $ClassicHunt) {
    $guide = Join-Path ([IO.Path]::GetDirectoryName($destination)) '试玩说明.md'
    $guideSource = if ($ClassicHunt) { 'scenes/hunt/classic/README.md' } else { 'scenes/hunt/README.md' }
    $guideText = [IO.File]::ReadAllText((Join-Path $root $guideSource), $utf8)
    if ($ClassicHunt) {
        # The portable guide and the video are siblings in the release.
        $guideText = $guideText.Replace('../../../build/EmberHunt-683d/', '')
    } else {
        $guideText = $guideText.Replace('[试玩一页](classic/README.md)和[验收记录](../../docs/hunt/classic-683d.md)', '工程内的试玩一页和验收记录')
    }
    [IO.File]::WriteAllText($guide, $guideText, $utf8)
    [IO.File]::WriteAllText((Join-Path ([IO.Path]::GetDirectoryName($destination)) '装备与配方.md'), $markdown, $utf8)
}
Get-Item -LiteralPath $destination | Select-Object FullName, Length, LastWriteTime
