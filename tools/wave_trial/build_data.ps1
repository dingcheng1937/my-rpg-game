#requires -Version 7.0
# Run anywhere: pwsh -File tools/wave_trial/build_data.ps1 -Balance
[CmdletBinding()]
param(
    [string] $Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe',
    [switch] $Balance,
    [switch] $Check,
    [switch] $Scan,
    [switch] $Import
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "找不到 Godot，请用 -Godot 指定控制台程序的完整路径。当前路径为 $Godot"
}
$logs = Join-Path ([IO.Path]::GetTempPath()) ('WaveTrial-check-' + [guid]::NewGuid().ToString('N'))
[void] [IO.Directory]::CreateDirectory($logs)

function Invoke-WaveTrialStep {
    param([string] $Name, [string[]] $Arguments, [string] $Expected)
    $log = Join-Path $logs "$Name.log"
    Write-Host "[$Name]"
    $lines = @(& $Godot --headless --path $root --log-file $log @Arguments 2>&1 | ForEach-Object { [string] $_ })
    $code = $LASTEXITCODE
    # Godot can exit with code 0 after a GDScript error. Require both clean
    # output and the final success marker. This offline demo never uses TLS.
    $errors = @($lines -match '^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)|^WARNING: .*leaked')
    $visible = @($lines -notmatch '^(Godot Engine v|ERROR: Failed to read the root certificate store\.|\s+at: get_system_ca_certificates |$)')
    if ($Name -eq 'import' -and $code -eq 0 -and $errors.Count -eq 0) {
        Write-Host '已导入项目资源。'
    } else {
        foreach ($line in $visible) { Write-Host $line }
    }
    if ($code -ne 0 -or $errors.Count -gt 0 -or ($Expected -and -not ($lines -match $Expected))) {
        throw "$Name 未通过，已停止后续步骤。Godot 日志位于 $log"
    }
    if ($Name -eq 'balance') {
        $baseline = Join-Path $root 'scenes\wave_trial\tests\baseline_balance.txt'
        $expectedLines = [IO.File]::ReadAllLines($baseline)
        if (($visible -join [Environment]::NewLine) -cne ($expectedLines -join [Environment]::NewLine)) {
            Compare-Object $expectedLines $visible -CaseSensitive -SyncWindow 0 | Format-Table | Out-Host
            throw "平衡模拟与 $baseline 不一致，请检查改动。"
        }
        Write-Host '平衡模拟与原始基线逐行一致。'
    }
}

if ($Import -or -not (Test-Path -LiteralPath (Join-Path $root '.godot\uid_cache.bin'))) {
    Invoke-WaveTrialStep 'import' @('--import')
}
if ($Scan) {
    Invoke-WaveTrialStep 'scan' @('--script', 'res://tools/wave_trial/scan_assets.gd') '^sounds: \d+'
}
$generator = @('--script', 'res://tools/wave_trial/gen_data.gd')
if (-not $Check) {
    Invoke-WaveTrialStep 'generate' $generator '^(已核对|已生成) wave_data\.gd'
}
Invoke-WaveTrialStep 'freshness' ($generator + @('--', '--check')) '^已核对 wave_data\.gd'
Invoke-WaveTrialStep 'generator-tests' @('--script', 'res://tools/wave_trial/test_generator.gd') '^Generator: \d+ checks, 0 failure'
Invoke-WaveTrialStep 'check' @('--script', 'res://scenes/wave_trial/tests/check.gd') '^Wave Trial: 88 checks, 0 failure'
Invoke-WaveTrialStep 'data' @('--script', 'res://scenes/wave_trial/tests/data.gd') '^Wave data: \d+ checks, 0 failure'
Invoke-WaveTrialStep 'ui' @('--quit-after', '600', '--script', 'res://scenes/wave_trial/tests/ui.gd') '^UI smoke test completed with 0 failure'
if ($Balance) {
    Invoke-WaveTrialStep 'balance' @('--script', 'res://scenes/wave_trial/tests/balance.gd') '^caster: \d+/10 wins'
}
Write-Host "WaveTrial 全部通过。日志目录 $logs"
