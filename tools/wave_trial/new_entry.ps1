#requires -Version 7.0
# Example: pwsh -File tools/wave_trial/new_entry.ps1 enemy slime_king -From mouse
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidateSet('hero', 'skill', 'enemy', 'item', 'boon')]
    [string] $Type,
    [Parameter(Mandatory, Position = 1)]
    [string] $Id,
    [Parameter(Mandatory)]
    [string] $From
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Id -cnotmatch '^[a-z][a-z0-9_]*$') { throw 'ID 必须以小写字母开头，只含小写字母、数字和下划线。' }
$tables = @{ hero = 'heroes'; skill = 'skills'; enemy = 'enemies'; item = 'items'; boon = 'boons' }
$path = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..\..\design\wave_trial\$($tables[$Type]).csv")).Path
# Preserve existing rows, comments, column order, BOM and line endings verbatim.
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$original = [IO.File]::ReadAllText($path, $utf8)
$rows = @(Import-Csv -LiteralPath $path -Encoding utf8)
if ($rows.Count -eq 0) { throw "$path 没有可复制的数据行。" }
if ($rows.id -contains $Id) { throw "ID 已存在，未写入 $Id" }
$source = @($rows | Where-Object { $_.id -ceq $From })
if ($source.Count -ne 1) { throw "需要唯一的模板行，找到 $($source.Count) 条 $From" }
$entry = $source[0].PSObject.Copy()
$entry.id = $Id
$entry.name = "待填写_$Id"
$line = @($entry | ConvertTo-Csv -UseQuotes AsNeeded)[1]
$newline = if ($original.Contains([Environment]::NewLine)) { [Environment]::NewLine } else { [char]10 }
if (-not $original.EndsWith([char]10)) { $line = [string]$newline + $line }
if ([IO.File]::ReadAllText($path, $utf8) -cne $original) { throw '表格已被其他程序修改，请重新执行。' }
[IO.File]::AppendAllText($path, $line + $newline, $utf8)
Write-Host "已从 $From 复制 $Id。请在 $path 修改名称和参数，保存后运行 build_data.ps1。"
