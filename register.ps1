#Requires -Version 7
<#
.SYNOPSIS
  公開済みの Release から、plugins/<ID>.json を作る（更新する）。gh（GitHub CLI）でのログインが必要。
.EXAMPLE
  ./register.ps1 upnt/GameCont-plugin-steam 1.0.0
#>
param([Parameter(Mandatory)][string]$Repository, [Parameter(Mandatory)][string]$Version)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$suffix = "-$Version.zip"
$assets = @((gh api "repos/$Repository/releases/tags/v$Version" | ConvertFrom-Json).assets | Where-Object { $_.name.EndsWith($suffix) })
if ($assets.Count -ne 1) { throw "v$Version の Release に、<ID>$suffix が 1 つだけある状態にしてください" }
$id = $assets[0].name.Substring(0, $assets[0].name.Length - $suffix.Length)
$file = Join-Path $PSScriptRoot "plugins/$id.json"
[ordered]@{
    repository = $Repository
    version = $Version
    commit = gh api "repos/$Repository/commits/v$Version" --jq .sha
    sha256 = $assets[0].digest -replace '^sha256:', ''
} | ConvertTo-Json | Set-Content $file
Get-Content $file
