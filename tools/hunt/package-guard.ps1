# Internal post-export step. Use scenes/wave_trial/package.ps1 -GuardArt [-GuardRevision 2].
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Project,
    [Parameter(Mandatory)][string] $Binary,
    [Parameter(Mandatory)][string] $Destination,
    [Parameter(Mandatory)][string[]] $Sheets
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$stage = Split-Path -Parent $Binary
$release = [IO.Path]::GetFileNameWithoutExtension($Binary)
$outDir = Split-Path -Parent $Destination
$log = Join-Path $stage 'guard-exe.log'

# Check the embedded game outside the editor and the source project. Idle.png
# and Walk.png exist in other folders, so check each exact imported texture too.
$process = Start-Process -FilePath $Binary -WorkingDirectory $stage -WindowStyle Hidden -Wait -PassThru `
    -ArgumentList ('--headless --verbose --quit-after 5 --log-file "' + $log + '"')
$trace = Get-Content -LiteralPath $log -Raw -Encoding utf8
if ($process.ExitCode -ne 0 -or !$trace -or
    $trace -match '(?m)^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -or
    $trace -notmatch 'Loading resource: res://scenes/hunt/main\.gd' -or
    $trace -match 'Loading resource: res://scenes/hunt/(classic[./]|tests/)') {
    throw "Guard executable failed its startup check. See $log"
}
foreach ($sheet in $Sheets) {
    $remap = Get-Content -LiteralPath (Join-Path $Project "$sheet.import") -Raw -Encoding utf8
    if ($remap -cnotmatch '(?m)^path="(res://\.godot/imported/[^"]+\.ctex)"' -or
        !$trace.Contains("Loading resource: res://$sheet ") -or
        !$trace.Contains("Loading resource: $($Matches[1]) ")) {
        throw "Guard sheet was not loaded from the exported game: $sheet. See $log"
    }
}
Write-Host "Verified Hunt and all three guard sheets. See $log"

$guide = Join-Path $stage '试玩说明.md'
@"
# 烬林 · 荒野追猎 ｜ 盾卫试玩版

本地验证版。请完整解压，再双击 $release.exe。无需安装 Godot。本版使用独立的设置和战绩。

1. 按 H 选英雄，按空格出发。右键点地走向右上方的 1 级营地。青钢斗笠、短红巾的是普通盾卫，队长保留原造型。
2. 右键点击敌人攻击。按 Q 瞄准，左键施放。试着辨认冲锋方向，躲开后再反击。
3. 按 Esc 暂停，点「重新开始」并确认。阵亡结算后也可按空格回到选人页。

复测提示　看到橙色冲锋带时，右键点侧方空地。若没有看清方向或时机，请记下本版编号、英雄和当时的画面。
"@ | Set-Content -LiteralPath $guide -Encoding utf8NoBOM
$zip = Join-Path $stage "$release.zip"
Compress-Archive -LiteralPath $Binary,$guide -DestinationPath $zip -CompressionLevel Fastest
$files = @($Binary, $guide, $zip)
$manifest = Join-Path $stage 'SHA256SUMS.txt'
Get-FileHash -LiteralPath $files -Algorithm SHA256 | ForEach-Object {
    "$($_.Hash)  $([IO.Path]::GetFileName($_.Path))"
} | Set-Content -LiteralPath $manifest -Encoding utf8NoBOM

# Reserve this revision only after the checks pass. Never overwrite a concurrent build.
[void](New-Item -ItemType Directory -Path $outDir -ErrorAction Stop)
foreach ($file in ($files + $manifest)) {
    [IO.File]::Copy($file, (Join-Path $outDir ([IO.Path]::GetFileName($file))))
}
Get-Item -LiteralPath $Destination | Select-Object FullName, Length, LastWriteTime
