#requires -Version 7.0
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [switch] $ExportWindows
)
$ErrorActionPreference = 'Stop'
$timer = [Diagnostics.Stopwatch]::StartNew()
$root = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$cache = Join-Path $root '.godot'
$work = Join-Path $cache ('controls-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $work 'project'
$entry = 'prototypes/controls/controls.tscn'
$tests = Get-ChildItem -LiteralPath "$PSScriptRoot/tests" -Filter '*_test.gd' -File
if (!$tests) { throw 'No controls tests found' }

# Copy only the scene's static dependencies and tests, without the RPG autoloads.
$pending = [Collections.Generic.Queue[string]]::new()
$pending.Enqueue($entry)
foreach ($test in $tests) { $pending.Enqueue("prototypes/controls/tests/$($test.Name)") }
$seen = [Collections.Generic.HashSet[string]]::new()
while ($pending.Count) {
    $file = $pending.Dequeue()
    if (!$seen.Add($file)) { continue }
    if ($file -cnotmatch '^(prototypes/controls/[\w/]+\.(gd|tscn)|scenes/(rpg/tactics/(formation|command_queue)|hunt/terrain|wave_trial/arena)\.gd|Sprites/[\w/]+\.png)$') {
        throw "Unexpected controls dependency: $file"
    }
    $target = Join-Path $project $file
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy((Join-Path $root $file), $target)
    if ($file.EndsWith('.png')) { continue }
    foreach ($link in [regex]::Matches([IO.File]::ReadAllText($target), '"res://([^"\r\n]+)"')) {
        $ref = $link.Groups[1].Value
        if (!$ref.StartsWith('.godot/')) { $pending.Enqueue($ref) }
    }
}
@"
config_version=5
[application]
config/name="ControlsLab"
run/main_scene="res://$entry"
config/features=PackedStringArray("4.8", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"@ | Set-Content -LiteralPath "$project/project.godot"

function Assert-ControlsLog([string] $log, [int] $code, [string] $expected) {
    if ($code -ne 0 -or !(Test-Path -LiteralPath $log) -or
        (Select-String -LiteralPath $log -Pattern '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -Quiet) -or
        ($expected -and !(Select-String -LiteralPath $log -Pattern $expected -Quiet))) {
        throw "Controls check failed. Inspect $log"
    }
}

function Invoke-ControlsCheck([string] $name, [string[]] $options, [string] $expected = '') {
    $log = Join-Path $work "$name.log"
    $output = & $Godot --headless --path $project --log-file $log @options 2>&1
    Assert-ControlsLog $log $LASTEXITCODE $expected
    $output | Where-Object { $_ -match '^Controls .+ checks,' }
}

Invoke-ControlsCheck 'import' @('--import')
Invoke-ControlsCheck 'scene' @('--verbose','--quit-after','10') 'ControlsLab ready 3'
foreach ($test in $tests) {
    Invoke-ControlsCheck $test.BaseName @('--script',"res://prototypes/controls/tests/$($test.Name)",'--quit-after','180') '\b[1-9]\d* checks, 0 failures$'
}
Write-Output ('Controls passed | {0} files, {1} tests, {2:F2}s' -f $seen.Count, $tests.Count, $timer.Elapsed.TotalSeconds)

if ($ExportWindows) {
    # Use the local cached Windows template if present, otherwise Godot's installation.
    $template = "$cache/export-env/Godot/export_templates/4.8.stable/windows_release_x86_64.exe"
    $custom = if (Test-Path -LiteralPath $template) { $template.Replace('\','/') } else { '' }
    @"
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter="prototypes/controls/tests/*"
[preset.0.options]
custom_template/release="$custom"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
"@ | Set-Content -LiteralPath "$project/export_presets.cfg"
    $exe = Join-Path $work 'ControlsLab.exe'
    Invoke-ControlsCheck 'export' @('--export-release','Windows Desktop',$exe) 'controls\.gdc'
    if (Select-String -LiteralPath "$work/export.log" -SimpleMatch 'res://prototypes/controls/tests/' -Quiet) {
        throw "Test scripts included in export. Inspect $work/export.log"
    }
    $run = Start-Process -FilePath $exe -WorkingDirectory $work -WindowStyle Hidden -Wait -PassThru -ArgumentList @(
        '--headless','--verbose','--quit-after','12','--log-file','standalone.log')
    Assert-ControlsLog "$work/standalone.log" $run.ExitCode 'ControlsLab ready 3'
    $build = [IO.Directory]::CreateDirectory("$root/build/ControlsLab").FullName
    $name = if (Test-Path -LiteralPath "$build/ControlsLab.exe") { 'ControlsLab-' + (Get-Date -Format 'yyyyMMdd-HHmmss') } else { 'ControlsLab' }
    Move-Item -LiteralPath $exe -Destination "$build/$name.exe"
    Write-Output "Windows startup passed | $build\$name.exe"
}

# Only remove this run's disposable snapshot. A failed run keeps its logs.
$created = Get-Item -LiteralPath $work
if ($created.Parent.FullName -eq $cache -and $created.Name -match '^controls-[a-f0-9]{32}$' -and !$created.LinkType) {
    Remove-Item -LiteralPath $created.FullName -Recurse -Force
}
