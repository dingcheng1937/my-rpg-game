# Clean local untracked artifacts under build/, keeping the single HeroLab-683d delivery line.
# Usage:
#   pwsh -File .\tools\dota\practice\clean_build.ps1 -DryRun
#   pwsh -File .\tools\dota\practice\clean_build.ps1
[CmdletBinding()]
param(
    [switch] $DryRun,
    [string[]] $KeepDirs = @('HeroLab-683d')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..\..')).Path
$build = Join-Path $root 'build'
if (-not (Test-Path -LiteralPath $build -PathType Container)) {
    Write-Host "Nothing to clean: $build does not exist."
    exit 0
}

$tracked = @(git -C $root ls-files build 2>$null)
if ($tracked.Count -gt 0) {
    throw "Refusing to clean because git tracks files under build/: $($tracked -join ', ')"
}

$keepFiles = @('.gdignore')
$items = Get-ChildItem -LiteralPath $build -Force
$targets = @()
$totalBytes = [long]0

foreach ($item in $items) {
    if ($item.PSIsContainer -and ($KeepDirs -contains $item.Name)) { continue }
    if (-not $item.PSIsContainer -and ($keepFiles -contains $item.Name)) { continue }
    $bytes = if ($item.PSIsContainer) {
        $sum = (Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
        if ($null -eq $sum) { [long]0 } else { [long]$sum }
    } else {
        [long]$item.Length
    }
    $totalBytes += $bytes
    $targets += [PSCustomObject]@{
        Name  = $item.Name
        Kind  = if ($item.PSIsContainer) { 'dir' } else { 'file' }
        Bytes = $bytes
        Path  = $item.FullName
    }
}

$mb = [math]::Round($totalBytes / 1MB, 1)
if ($DryRun) {
    Write-Host "[DryRun] Would remove $($targets.Count) entries (~$mb MB), keeping: $($KeepDirs -join ', ')"
    $targets | Sort-Object Bytes -Descending | Select-Object -First 20 Name, Kind, @{N='MB';E={[math]::Round($_.Bytes/1MB,1)}} | Format-Table -AutoSize
    exit 0
}

$removed = 0
$freedBytes = [long]0
$skipped = @()
foreach ($t in $targets) {
    try {
        Remove-Item -LiteralPath $t.Path -Recurse -Force -ErrorAction Stop
        $removed++
        $freedBytes += $t.Bytes
    } catch {
        $skipped += "$($t.Name): $($_.Exception.Message)"
    }
}

$freedMb = [math]::Round($freedBytes / 1MB, 1)
$remaining = Get-ChildItem -LiteralPath $build -Force | Select-Object -ExpandProperty Name
Write-Host "Cleaned $removed / $($targets.Count) entries (~$freedMb MB freed). Remaining in build/: $($remaining -join ', ')"
if ($skipped.Count -gt 0) {
    Write-Warning "Skipped $($skipped.Count) locked entries:`n$($skipped -join "`n")"
}
