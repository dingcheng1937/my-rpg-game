#requires -Version 7.0
# Exercise only the staged release. Replay has no API for editing combat state.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Binary, [switch]$Trilane)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$folder = Split-Path -Parent $Binary
$tape = [IO.File]::ReadAllText("$folder/survival-replay.txt")

function Invoke-Playback([string]$label, [string]$variant,
        [string]$checkpoint = 'Replay wave 180.00 影魔 hidden=true level=5 items=[62, 73, 42]',
        [switch]$Rogue) {
    $program = $Binary
    $work = $folder
    if ($variant) {
        # Keep input files beside separate copies of the exact same executable.
        $work = Join-Path $folder $label
        [void][IO.Directory]::CreateDirectory($work)
        $program = Join-Path $work (Split-Path -Leaf $Binary)
        [IO.File]::Copy($Binary,$program)
        [IO.File]::WriteAllText("$work/survival-replay.txt",$variant)
    }
    $log = "standalone-$label.log"
    $arguments = @('--headless','--verbose','--quit-after','12','--log-file',$log,'--','--seed=683','--replay')
    if (!$Rogue) { $arguments += '--preset=expedition' }
    $run = Start-Process -FilePath $program -WorkingDirectory $work -ArgumentList $arguments -WindowStyle Hidden -PassThru -Wait
    $report = [IO.File]::ReadAllText("$work/$log")
    if ($run.ExitCode -ne 0 -or $report -match '(?m)^(SCRIPT )?ERROR: (?!Failed to read the root certificate store\.)' -or
        !$report.Contains('Replay complete ') -or !$report.Contains($checkpoint)) {
        throw "Playback failed. Inspect $work/$log"
    }
    return $report
}

$rogue = Invoke-Playback 'rogue' '' 'Replay wave 180.00 影魔 hidden=true level=8 items=[73, 62, 42, 24]' -Rogue
$departure = 'Replay scene start 0.0 gold=625 picks=0 kills=0 chests=0 groups=0 hunts=0 seed=683 bag=1 roles=[5, 6, 7]'
if ([regex]::Matches($rogue,[regex]::Escape($departure)).Count -ne 2) { throw 'Default party failed to restart' }
$checkpoints = if ($Trilane) {
    @(
        'EmberTrilane ready true camps=37',
        'Replay pause true time=0.00 step=0',
        'Replay pause false time=0.00 step=6',
        'Replay spell 1.50 矮人狙击手 榴霰弹',
        'Replay offer 2 xp=230 ',
        'Replay spell 10.60 DOTA 术士 致命连接',
        'Replay offer 3 xp=500 ',
        'Replay spell 20.47 矮人狙击手 离子外壳',
        'Replay offer 4 xp=900 ',
        'Replay offer 5 xp=1400 ',
        'Replay offer 6 xp=2000 ',
        'Replay spell 51.05 斧王 战斗专注',
        'Replay warning 168.00 影魔',
        'Replay contact 1 影魔 远影压',
        'Replay wipe 199.35 alive=0 level=6 picks=5 kills=14',
        'Replay complete 126 inputs, 1042 steps, panel=start team_hp=1685'
    )
} else {
    @(
        'Replay spell 0.30 矮人狙击手 榴霰弹',
        'Replay spell 1.53 DOTA 术士 致命连接',
        'Replay offer 2 xp=230 ',
        'Replay spell 10.72 斧王 狂战士的怒吼',
        'Replay offer 3 xp=500 ',
        'Replay offer 4 xp=900 ',
        'Replay offer 5 xp=1400 ',
        # 6.83d Shrapnel radius 475 -> 400 changes the fixed tape's fifth-camp clear timing.
        'Replay spell 36.02 斧王 狂战士的怒吼',
        'Replay spell 41.52 矮人狙击手 榴霰弹',
        'Replay warning 168.00 影魔',
        'Replay wipe 198.60 alive=0 level=5 picks=4 kills=12 chests=0',
        'Replay complete 70 inputs, 1600 steps, panel=start team_hp=1685'
    )
}
foreach ($line in $checkpoints) {
    if (!$rogue.Contains($line)) { throw "Missing default release checkpoint $line" }
}
if ($Trilane) {
    Write-Output 'Trilane | 126 inputs, 2000 XP, ultimate at 51.05s, Lv.8 SF pursuit and clean restart'
} else {
    Write-Output 'Rogue | authentic 6.83d radii (Shrapnel 400), 1400 XP, Lv.8 SF pursuit and clean restart'
}

$full = Invoke-Playback 'replay' ''
$initial = 'Replay scene start 0.0 gold=625 picks=0 kills=0 chests=0 groups=0 hunts=0 seed=683 bag=1 roles=[1, 3, 4]'
if ([regex]::Matches($full,[regex]::Escape($initial)).Count -ne 2) { throw 'Run did not restart cleanly' }
foreach ($line in @(
    'Replay gear 铁誓卫士 [-1, -1, 36, 18, 42, -1]',
    'Replay gear 铁誓卫士 [-1, -1, 36, 18, 42, 48]',
    'Replay gear 铁誓卫士 [-1, -1, 36, 18, 107, 48]',
    'Replay gear 火女 [104, -1, 36, 18, -1, -1]',
    'Replay warning 168.00 影魔',
    'Replay warning 348.00 火女',
    'Replay wave 360.00 火女 hidden=true level=8 items=[31, 74, 59, 62]',
    'Replay wave 540.00 影魔 hidden=true level=11 items=[136, 73, 59, 61, 58, 31]',
    'Replay captain 影魔 spells=["远影压", "中影压", "近影压"]',
    'Replay captain 火女 spells=["光击阵", "龙破斩", "神灭斩"',
    'alive=0 level=13 picks=12 kills=74 chests=21 sales=21 rests=3 potions=19 activations=3 interrupts=1 cleared=2',
    'Replay complete 610 inputs, 2760 steps, panel=start'
)) {
    if (!$full.Contains($line)) { throw "Missing release checkpoint $line" }
}
if ($full -notmatch 'Replay use [\d.]+ 火女 104 ' -or
    $full -notmatch 'Replay wipe [\d.]+ alive=0 level=\d+ picks=[1-9]\d* kills=[1-9]\d* chests=[1-9]\d* sales=[1-9]\d* rests=[1-9]\d* potions=[1-9]\d* activations=[1-9]\d* interrupts=[1-9]\d* cleared=2') {
    throw 'Missing active item, combat, loot or progression. Inspect standalone-replay.log'
}
Write-Output $Matches[0]

# Follow the original route to five chests. Let F3 receive the first one,
# move it back to storage and sell it. Equip the ring on a different member
# after selecting it, then drag it back across the last pair of slots.
$actions = $tape.Substring(0,$tape.IndexOf('324 F1 F'))
$actions = $actions.Replace('F Escape F Escape F l721,367 B l354,379',
    'F Escape F Escape F F3 d529,194 m433,550 u433,550 B l170,355 d279,233 m354,379 u354,379 l354,379')
$actions = $actions.Replace('B l279,379 l654,233 B 1 r925,236',
    'B l279,379 F3 l654,233 d654,233 m279,379 u279,379 F1 d279,379 m619,233 u619,233 B 1 r925,236')
# F1 opens the shop. F3 uses F1's mail, moves the finished item without
# activating it and pauses long enough to check that the clock really stops.
$actions += "324 F1 F l721,367 B l279,379 l1071,567 l739,413 B G F3 l545,290 l1047,424 l1030,569 l821,553 G F3 d525,687 m783,688 u783,688 Space r746,360`n337 Space`n339 F1"
$controls = Invoke-Playback 'controls' $actions 'Replay complete 174 inputs, 339 steps, panel= team_hp=1807'
foreach ($line in @(
    'Replay gear 火女 [24, -1, 36, 18, -1, -1] gold=673',
    'Replay gear 火女 [-1, -1, 36, 18, -1, 48] gold=397',
    'Replay gear 铁誓卫士 [-1, -1, 36, 18, 42, 48] gold=397',
    'Replay gear 铁誓卫士 [-1, -1, 36, 18, -1, 48] gold=90',
    'Replay gear 火女 [107, -1, 36, 18, -1, -1] gold=90',
    'Replay gear 火女 [-1, -1, 36, 18, -1, 107] gold=90',
    'Replay pause true time=32.27 step=324',
    'Replay pause false time=32.27 step=337'
)) {
    if (!$controls.Contains($line)) { throw "Missing controls checkpoint $line" }
}
if ($controls.Contains('Replay use ')) { throw 'Dragging gear activated an item' }
Write-Output 'Controls | 174 inputs, F1 mail to F3 Mekansm, 90 gold, clock held at 32.27'

# At the same instant, stow the fifth item before hitting its hotkey.
$stow = Invoke-Playback 'stow' ($tape.Substring(0,$tape.IndexOf('1638 F1 N')) + '1638 F1 B l579,233 l804,567 B N')
if ($full -notmatch 'Replay use [\d.]+ 铁誓卫士 107 team_hp=(\d+)') { throw 'Mekansm was not activated' }
$with = [int]$Matches[1]
if (!$stow.Contains('Replay gear 铁誓卫士 [-1, -1, 36, 18, -1, 48]') -or $stow.Contains('Replay use ') -or
    $stow -notmatch '1638 steps, panel= team_hp=(\d+)' -or [int]$Matches[1] -ge $with) {
    throw 'Stowing Mekansm did not change the outcome'
}
Write-Output "Mekansm | party HP $with vs $($Matches[1]) unequipped"

# Same seed, same hunters, but move away just after departure.
$move = Invoke-Playback 'move' ($tape.Substring(0,$tape.IndexOf('1614 l1203')) + "1591 1 r350,510`n1740 F1")
$first = 'Replay contact 1 影魔 远影压 at=(\(\d+, \d+\)) time=([\d.]+)'
if ($full -notmatch $first) { throw 'No first contact' }
$at = $Matches[1]
$time = [double]$Matches[2]
if ($move -notmatch $first -or $Matches[1] -eq $at -or [double]$Matches[2] -le $time) {
    throw 'Retreat did not change first contact'
}
Write-Output "Pursuit | $at @ $time vs $($Matches[1]) @ $($Matches[2]) after moving"
