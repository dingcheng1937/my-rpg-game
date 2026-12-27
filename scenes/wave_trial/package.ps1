# Run with: pwsh -File .\scenes\wave_trial\package.ps1
[CmdletBinding()]
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$scene = 'scenes/wave_trial/main.tscn'
$build = Join-Path $root 'build'
$release = 'WaveTrial-v2'
$destination = Join-Path $build "$release\$release.exe"
$temp = Join-Path ([IO.Path]::GetFullPath($env:TEMP)) ('WaveTrial-' + [guid]::NewGuid().ToString('N'))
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
        $relative -cnotmatch '^(scenes/wave_trial/(main\.tscn|[A-Za-z0-9_]+\.gd)|Sprites/.+\.png|Audio/Sounds/.+\.wav)$') {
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
Get-Item -LiteralPath $destination | Select-Object FullName, Length, LastWriteTime
