#requires -Version 7.0
<#
Run the existing Hunt tests against the working tree. No game files are edited.
Example: ./tools/hunt/verify-balance.ps1 -Label trialB -Baseline trialA -Suite Full
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]{0,62}\z')][string]$Label,
    [ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9_-]{0,62}\z')][string]$Baseline,
    [ValidateSet('Quick','Full')][string]$Suite = 'Quick',
    [string]$Godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$outRoot = Join-Path $root 'build/hunt-balance'
$dest = Join-Path $outRoot $Label
$testRoot = Join-Path $root 'scenes/hunt/tests'
$engine = (Get-Item -LiteralPath $Godot).FullName
$version = & $engine --version
if ($LASTEXITCODE -ne 0 -or !$version) { throw "无法读取 Godot 版本" }
Write-Host "工程 $root / 输出 $dest"
foreach ($folder in @((Join-Path $root 'build'), $outRoot)) {
    if ((Test-Path -LiteralPath $folder) -and (Get-Item -LiteralPath $folder).LinkType) {
        throw "请使用工程内的实际目录 $folder"
    }
}
if (Test-Path -LiteralPath $dest) { throw "实验编号已用过，请更换 -Label。保留原记录 $dest" }

function Get-HuntSnapshot {
    $files = @(Get-Item -LiteralPath "$root/project.godot", "$root/combat/core.gd", $PSCommandPath)
    foreach ($mode in 'hunt','arena_trial','frontline','wave_trial') {
        $files += Get-ChildItem -LiteralPath "$root/scenes/$mode" -Recurse -File -Include '*.gd','*.tscn'
    }
    foreach ($file in ($files | Sort-Object FullName)) {
        $name = [IO.Path]::GetRelativePath($root, $file.FullName).Replace('\','/')
        "$name $((Get-FileHash -LiteralPath $file.FullName).Hash)"
    }
}

function Get-HuntMedian($values) {
    $sorted = @($values | Sort-Object)
    if (!$sorted.Count) { return '—' }
    $mid = [int][Math]::Floor($sorted.Count / 2)
    [Math]::Round(($sorted[$mid] + $sorted[$sorted.Count-1-$mid]) / 2, 2)
}

$snapshot = @(Get-HuntSnapshot)
$changes = @()
if ($Baseline) {
    $previous = Get-Content -Raw -LiteralPath "$outRoot/$Baseline/result.json" | ConvertFrom-Json
    if (!$previous.passed -or $previous.suite -ne $Suite -or $previous.engine -ne $version) {
        throw '基线须通过测试且使用同一套件和引擎版本。'
    }
    $changes = @(Compare-Object $previous.snapshot $snapshot | ForEach-Object {
        $_.InputObject -replace ' [0-9a-f]{64}$',''
    } | Sort-Object -Unique)
    if ($changes -match '/tests/|verify-balance\.ps1$') { throw '测试或报告脚本已变更，请用相同脚本重新建立基线。' }
}
$cases = @('battle_test','skill_draft_test','skill_runtime_test','draft_progression_test')
if ($Suite -eq 'Full') {
    $cases = @(Get-ChildItem -LiteralPath $testRoot -Filter '*_test.gd' | Sort-Object Name | ForEach-Object BaseName)
}
New-Item -Path $dest -ItemType Directory | Out-Null
$checks = @($cases | ForEach-Object -ThrottleLimit 4 -Parallel {
    $ErrorActionPreference = 'Stop'
    $case = $_
    $log = Join-Path $using:dest "$case.log"
    $output = & $using:engine --headless --path $using:root --log-file $log --script "res://scenes/hunt/tests/$case.gd" --quit-after 3500 2>&1
    $code = $LASTEXITCODE
    $lines = @($output | ForEach-Object { "$_".Trim() })
    $end = $lines -match '^Hunt .+, 0 (failures|failure\(s\)|failed checks|errors)$'
    $errors = $lines -match '^(SCRIPT ERROR|ERROR|FATAL):' -cne 'ERROR: Failed to read the root certificate store.'
    [pscustomobject]@{
        test = $case
        ok = ($code -eq 0 -and $end.Count -eq 1 -and !$errors.Count)
        code = $code
        summary = ($lines -match '^Hunt ' | Select-Object -Last 1)
        diagnostics = @($errors) + @($lines -match '^WARNING:')
    }
} | Sort-Object test)
if ($checks.Count -ne $cases.Count -or (Compare-Object $snapshot @(Get-HuntSnapshot))) {
    throw '测试未跑齐或测试期间源文件有变动。请检查日志后换编号重跑。'
}
$failed = @($checks | Where-Object { !$_.ok })
$passed = !$failed.Count
$checks | Format-Table test, ok, summary -AutoSize
if (!$passed) { Write-Warning "请核查 $($failed.test -join ', ') 的原始日志。此轮不可作基线。" }

# Read per-run records from Godot's file log to preserve Chinese names.
$rows = @(foreach ($line in Get-Content -LiteralPath "$dest/draft_progression_test.log") {
    if ($line -match '^(.+) seed (\d+), (?:at 180s Lv\.(\d+)|before first hunt), (cleared|lost|fight) ([\d.]+)s, (\d+) picks, (\d+) boxes, slots (.+)$') {
        [pscustomobject]@{
            hero=$Matches[1]; seed=[int]$Matches[2]; level=if ($Matches[3]) { [int]$Matches[3] }
            outcome=$Matches[4]; seconds=[double]$Matches[5]; picks=[int]$Matches[6]
            boxes=[int]$Matches[7]; slots=$Matches[8]
        }
    }
})
$keys = @($rows | ForEach-Object { "$($_.hero)/$($_.seed)" })
$draft = ($checks | Where-Object test -eq 'draft_progression_test').summary
if ($draft -notmatch '^Hunt free build: (\d+) runs, (\d+) reached 180s, (\d+) cleared first hunt,' -or
    !$rows.Count -or $rows.Count -ne [int]$Matches[1] -or ($keys | Sort-Object -Unique).Count -ne $rows.Count -or
    @($rows | Where-Object level).Count -ne [int]$Matches[2] -or @($rows | Where-Object outcome -eq cleared).Count -ne [int]$Matches[3]) {
    throw "自由构筑逐局数据与测试汇总不一致，请核查 $dest/draft_progression_test.log"
}
$rows | Export-Csv -LiteralPath "$dest/runs.csv" -Encoding utf8BOM
$clears = @($rows | Where-Object outcome -eq cleared)
$report = @(
    "# 荒野追猎 · $Label"
    ''
    "Godot $version · $Suite · $($checks.Count-$failed.Count)/$($checks.Count) 组测试通过。"
    "固定策略清完首轮 $($clears.Count)/$($rows.Count) 局，过关局从开局算起的中位时间为 $(Get-HuntMedian $clears.seconds) 秒。"
    "时间包含赶路和清随从。lost 为死亡，fight 为到时仍未清完。此结果不能估算真人胜率。"
    ''
)
if ($Suite -eq 'Full') {
    $report += @(
        '## 追猎压力与实局出装'
        ''
        '按新经济下的装备快照，分别模拟持续输出和主动反制。每波 9 对，阵亡记零血，保留超时。'
        ''
        '| 出兵 | 硬吃跌破半血或阵亡 | 反制后最低生命提高至少 20 个百分点 | 反制清队（术士 / 卫士 / 游侠） |'
        '|---|---:|---:|---|'
        foreach ($line in Get-Content -LiteralPath "$dest/pressure_test.log") {
            if ($line -match '^Wave (\d+): below half (\d+/\d+), gained 20pp (\d+/\d+), active clears \[(\d+), (\d+), (\d+)\]') {
                "| $([int]$Matches[1]/60) 分钟 | $($Matches[2]) | $($Matches[3]) | $($Matches[4]) / $($Matches[5]) / $($Matches[6]) |"
            }
        }
        ''
        '[查看每场接敌时间、施法、最低生命和用药](pressure_test.log)'
        ''
        $route = ($checks | Where-Object test -eq 'build_route_test').summary
        if ($route -match '^Hunt build route: (\d+) runs, (\d+) equipped builds, (\d+) reached 360s, (\d+) cleared both hunts') {
            "[另跑 $($Matches[1]) 局自由构筑](build_route_test.log)，$($Matches[2]) 局完成换牌、出售和合成大炮，$($Matches[3]) 局活到第二波，$($Matches[4]) 局清完两波。"
        }
        ''
    )
}
if ($Baseline) {
    $prior = @{}
    foreach ($row in $previous.runs) { $prior["$($row.hero)/$($row.seed)"] = $row }
    if (Compare-Object @($prior.Keys) $keys) { throw '英雄或种子不同，不能逐局配对。' }
    $pairs = @(foreach ($row in $rows) {
        $a = $prior["$($row.hero)/$($row.seed)"]
        [pscustomobject]@{
            hero=$row.hero; seed=$row.seed; old=$a.outcome; new=$row.outcome
            oldLevel=$a.level; newLevel=$row.level; oldTime=$a.seconds; newTime=$row.seconds
            delta=if ($a.outcome -eq 'cleared' -and $row.outcome -eq 'cleared') { [Math]::Round($row.seconds-$a.seconds,1) }
            slotsChanged=($a.slots -ne $row.slots)
        }
    })
    $pairs | Export-Csv -LiteralPath "$dest/pairs.csv" -Encoding utf8BOM
    $both = @($pairs | Where-Object { $null -ne $_.delta })
    $lost = @($pairs | Where-Object { $_.old -eq 'cleared' -and $_.new -ne 'cleared' })
    $gained = @($pairs | Where-Object { $_.old -ne 'cleared' -and $_.new -eq 'cleared' })
    $report += @(
        "## 与 $Baseline 对照"
        ''
        $(if ($changes.Count) { "记录范围内变动文件有 $($changes -join '、')。" } else {
            $different = @($rows | Where-Object {
                ($prior["$($_.hero)/$($_.seed)"] | ConvertTo-Json -Compress) -ne ($_ | ConvertTo-Json -Compress)
            })
            "记录范围内源码相同，自由构筑有 $($different.Count) 局记录不同。"
        })
        "新增过关 $($gained.Count) 局，失去过关 $($lost.Count) 局。双过 $($both.Count) 局的逐对时间差中位数为 $(Get-HuntMedian $both.delta) 秒，负值表示变快。"
        ''
        '| 英雄 | 种子 | 结果 A → 本轮 | 首轮出现时等级 | 结束秒数 | 差值（秒） | 技能栏变化 |'
        '|---|---:|---|---|---|---:|---|'
        foreach ($p in $pairs) {
            "| $($p.hero) | $($p.seed) | $($p.old) → $($p.new) | $($p.oldLevel) → $($p.newLevel) | $($p.oldTime) → $($p.newTime) | $($p.delta) | $(if ($p.slotsChanged) {'有'} else {'无'}) |"
        }
    )
} else {
    $report += @(
        '| 英雄 | 种子 | 首轮出现时等级 | 结果 | 结束秒数 | 选技次数 | 开箱数 |'
        '|---|---:|---:|---|---:|---:|---:|'
        foreach ($r in $rows) { "| $($r.hero) | $($r.seed) | $($r.level) | $($r.outcome) | $($r.seconds) | $($r.picks) | $($r.boxes) |" }
    )
}

# Growth uses another pilot. Never join its outcomes to the free-build rows.
$growth = @()
if ($Suite -eq 'Full') {
    $growth = @(foreach ($line in Get-Content -LiteralPath "$dest/growth_test.log") {
        if ($line -match '^(.+) seed (\d+), ([\d.]+)s (fight|lost), kills (\d+), bosses (\d+), boxes (\d+), bounty (\d+), sales (\d+), spent (\d+), materials (\d+), balance (\d+), crafted (.+)$') {
            if ($Matches[4] -ne 'lost' -and $Matches[3] -ne '540.0') { continue }
            $crafts = @($Matches[13] | ConvertFrom-Json)
            [pscustomobject]@{
                hero=$Matches[1]; seed=[int]$Matches[2]; seconds=[double]$Matches[3]; phase=$Matches[4]
                kills=[int]$Matches[5]; bosses=[int]$Matches[6]; boxes=[int]$Matches[7]; bounty=[int]$Matches[8]
                sales=[int]$Matches[9]; spent=[int]$Matches[10]; discount=[int]$Matches[11]; balance=[int]$Matches[12]
                first=$crafts[0]; second=$crafts[1]
            }
        }
    })
    $end = ($checks | Where-Object test -eq 'growth_test').summary
    if ($end -notmatch '^Hunt growth: (\d+) runs, (\d+) first weapons, (\d+) second weapons, (\d+) alive' -or
        $growth.Count -ne [int]$Matches[1] -or @($growth | Where-Object first).Count -ne [int]$Matches[2] -or
        @($growth | Where-Object second).Count -ne [int]$Matches[3] -or @($growth | Where-Object phase -eq fight).Count -ne [int]$Matches[4]) {
        throw "成长逐局数据与测试汇总不一致，请核查 $dest/growth_test.log"
    }
    $growth | Export-Csv -LiteralPath "$dest/growth.csv" -Encoding utf8BOM
    $report += @(
        ''
        '## 九分钟成长 · 固定加点和购买路线'
        ''
        '只统计该策略。括号内为已有材料抵扣，空白为未做出。余额含变卖和消费。'
        ''
        '| 英雄 | 种子 | 结束秒数 | 首件 | 第二件 | 余额 |'
        '|---|---:|---:|---|---|---:|'
        foreach ($g in $growth) { "| $($g.hero) | $($g.seed) | $($g.seconds) | $($g.first) | $($g.second) | $($g.balance) |" }
    )
}
$report += @(
    ''
    '## 测试与原始日志'
    ''
    '离线测试仅排除 Windows 根证书库读取错误，原日志保留。growth 采用另一套加点和采购策略，勿与自由构筑合并。'
    ''
    foreach ($c in $checks) {
        "- [$(if ($c.ok) {'通过'} else {'失败'}) · $($c.test)]($($c.test).log)　$($c.summary)"
        foreach ($note in $c.diagnostics) { "  - $note" }
    }
)
$report | Set-Content -LiteralPath "$dest/报告.md" -Encoding utf8
[ordered]@{
    label=$Label; baseline=$Baseline; suite=$Suite; engine=$version; utc=[DateTime]::UtcNow.ToString('o')
    passed=$passed; checks=$checks; runs=$rows; growth=$growth; snapshot=$snapshot; changed=$changes
} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$dest/result.json" -Encoding utf8
Write-Host (Join-Path $dest '报告.md')
if (!$passed) { exit 1 }
