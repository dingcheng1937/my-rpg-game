#requires -Version 7.0
param(
    [Parameter(Mandatory)] [ValidateSet('controls', 'combat', 'skills', 'enemies', 'expedition')] [string] $Lab,
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [switch] $ExportWindows,
    [switch] $KeepStage
)
$ErrorActionPreference = 'Stop'
$timer = [Diagnostics.Stopwatch]::StartNew()
$root = (Resolve-Path -LiteralPath "$PSScriptRoot/..").Path
$cache = Join-Path $root '.godot'
$work = Join-Path $cache ("$Lab-" + [guid]::NewGuid().ToString('N'))
$project = Join-Path $work 'project'
$app = @{
    controls='ControlsLab'; combat='CombatLab'; skills='SkillsLab'; enemies='EnemiesLab'
    expedition='SongfengExpedition'
}[$Lab]
$ready = @{
    controls='ControlsLab ready 3'
    combat='CombatLab ready 弓手 木桩'
    skills='SkillsLab ready 弓手 铁索飞钩'
    enemies='EnemiesLab ready 弓手 冲锋兵'
    expedition='Expedition ready 松风远征'
}[$Lab]
$entry = "prototypes/$Lab/$Lab.tscn"
$tests = Get-ChildItem -LiteralPath "$PSScriptRoot/$Lab/tests" -Filter '*_test.gd' -File
if (!$tests) { throw "No $Lab tests found" }

# Copy only the scene's static dependencies and tests, without the RPG autoloads.
$pending = [Collections.Generic.Queue[string]]::new()
$pending.Enqueue($entry)
foreach ($test in $tests) { $pending.Enqueue("prototypes/$Lab/tests/$($test.Name)") }
$seen = [Collections.Generic.HashSet[string]]::new()
while ($pending.Count) {
    $file = $pending.Dequeue()
    if (!$seen.Add($file)) { continue }
    $shared = $file -cmatch '^(prototypes/controls/[\w/]+\.(gd|tscn)|scenes/(rpg/tactics/(formation|command_queue)|hunt/terrain|wave_trial/arena)\.gd|Sprites/[\w/]+\.png)$'
    $combat = $Lab -in 'combat','skills','enemies','expedition' -and $file -cmatch '^(prototypes/combat/[\w/]+\.(gd|tscn)|combat/core\.gd|Audio/Sounds/[\w& /]+\.wav)$'
    $skills = $Lab -in 'skills','enemies','expedition' -and $file -cmatch '^prototypes/skills/[\w/]+\.(gd|tscn)$'
    $enemies = $Lab -in 'enemies','expedition' -and $file -cmatch '^prototypes/enemies/[\w/]+\.(gd|tscn)$'
    $expedition = $Lab -eq 'expedition' -and $file -cmatch '^(prototypes/expedition/[\w/]+\.(gd|tscn)|Sprites/Ui/Skill Icon/[\w& /]+\.png)$'
    if (!$shared -and !$combat -and !$skills -and !$enemies -and !$expedition) { throw "Unexpected $Lab dependency: $file" }
    $target = Join-Path $project $file
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    [IO.File]::Copy((Join-Path $root $file), $target)
    if ($file -match '\.(png|wav)$') { continue }
    foreach ($link in [regex]::Matches([IO.File]::ReadAllText($target), '"res://([^"\r\n]+)"')) {
        $ref = $link.Groups[1].Value
        if (!$ref.StartsWith('.godot/')) { $pending.Enqueue($ref) }
    }
}
@"
config_version=5
[application]
config/name="$app"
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

function Assert-LabLog([string] $log, [int] $code, [string] $expected) {
    if ($code -ne 0 -or !(Test-Path -LiteralPath $log) -or
        (Select-String -LiteralPath $log -Pattern '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -Quiet) -or
        ($expected -and !(Select-String -LiteralPath $log -Pattern $expected -Quiet))) {
        throw "$Lab check failed. Inspect $log"
    }
}

function Invoke-LabCheck([string] $name, [string[]] $options, [string] $expected = '') {
    $log = Join-Path $work "$name.log"
    $output = & $Godot --headless --path $project --log-file $log @options 2>&1
    Assert-LabLog $log $LASTEXITCODE $expected
    $output | Where-Object { $_ -match '^(Combat|Controls|Skills|Enemies|Expedition) .+ checks,' }
}

Invoke-LabCheck 'import' @('--import')
Invoke-LabCheck 'scene' @('--verbose','--quit-after','10') $ready
foreach ($test in $tests) {
    Invoke-LabCheck $test.BaseName @('--script',"res://prototypes/$Lab/tests/$($test.Name)",'--quit-after','180') '\b[1-9]\d* checks, 0 failures$'
}
Write-Output ("$app passed | {0} files, {1} tests, {2:F2}s" -f $seen.Count, $tests.Count, $timer.Elapsed.TotalSeconds)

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
exclude_filter="prototypes/*/tests/*"
[preset.0.options]
custom_template/release="$custom"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
"@ | Set-Content -LiteralPath "$project/export_presets.cfg"
    $exe = Join-Path $work "$app.exe"
    Invoke-LabCheck 'export' @('--export-release','Windows Desktop',$exe) "$Lab\.gdc"
    if (Select-String -LiteralPath "$work/export.log" -SimpleMatch '/tests/' -Quiet) {
        throw "Test scripts included in export. Inspect $work/export.log"
    }
    $run = Start-Process -FilePath $exe -WorkingDirectory $work -WindowStyle Hidden -Wait -PassThru -ArgumentList @(
        '--headless','--verbose','--quit-after','12','--log-file','standalone.log')
    Assert-LabLog "$work/standalone.log" $run.ExitCode $ready
    $build = [IO.Directory]::CreateDirectory("$root/build/$app").FullName
    $name = if (Test-Path -LiteralPath "$build/$app.exe") { "$app-" + (Get-Date -Format 'yyyyMMdd-HHmmss') } else { $app }
    Move-Item -LiteralPath $exe -Destination "$build/$name.exe"
    Write-Output "Windows startup passed | $build\$name.exe"
}

if ($KeepStage) {
    Write-Output "Stage: $project"
    return
}

# Only remove this run's disposable snapshot. A failed run keeps its logs.
$created = Get-Item -LiteralPath $work
if ($created.Parent.FullName -eq $cache -and $created.Name -match "^$Lab-[a-f0-9]{32}$" -and !$created.LinkType) {
    Remove-Item -LiteralPath $created.FullName -Recurse -Force
}
