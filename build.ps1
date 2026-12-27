#Requires -Version 7
<#
.SYNOPSIS
  plugins/*.json に登録されたプラグインを検査し、アプリが読む一覧（artifacts/plugins.json）を作る。
  zip の中のプログラムは実行しない。gh（GitHub CLI）でのログインが必要。
.PARAMETER LocalPackages
  開発用。登録の代わりに、このフォルダーの zip から一覧を作り、同じフォルダーに置く。証明書は検査しない。
#>
param([string]$LocalPackages = '')

$ErrorActionPreference = 'Stop'

# この並びのまま、アプリの画面に出る。ほかは ID の順で後ろに続く
$order = 'steam', 'epic', 'gog', 'ubisoft', 'battlenet', 'view-cards', 'view-tiles', 'view-list', 'search', 'tag-filter', 'filter-sets', 'igdb'

# zip は、この手順（の公開した版）で作られたものに限る。手順のファイル名だけを見ると、
# フォークや PR に置いた偽の手順も通ってしまうので、タグまで含めて一致を確かめる
$signers = @('https://github.com/upnt/GameCont-plugins/.github/workflows/release-plugin.yml@refs/tags/v1')

$maxSize = 64MB # アプリがダウンロードできる上限

# zip の中の plugin.json を読み、アプリと同じ条件で確かめる
function Read-Manifest([string]$Zip) {
    if ((Get-Item $Zip).Length -ge $maxSize) { throw 'zip が大きすぎます（64 MB 未満にしてください）' }
    $archive = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        $names = $archive.Entries.FullName
        $entry = $archive.GetEntry('plugin.json')
        if (-not $entry) { throw 'zip の直下に plugin.json がありません' }
        $reader = [IO.StreamReader]::new($entry.Open())
        $manifest = $reader.ReadToEnd() | ConvertFrom-Json
        $reader.Dispose()
    }
    finally { $archive.Dispose() }

    $version = $null
    if ($manifest.id -cnotmatch '\A[a-z0-9]+(-[a-z0-9]+)*\z') { throw "id が正しくありません: $($manifest.id)" }
    if (-not [version]::TryParse($manifest.version, [ref]$version)) { throw "version が正しくありません: $($manifest.version)" }
    foreach ($key in 'name', 'description', 'author') { if (-not "$($manifest.$key)".Trim()) { throw "$key がありません" } }
    if ($manifest.category -cnotin 'store', 'view', 'filter', 'metadata') { throw "category が正しくありません: $($manifest.category)" }
    if ($manifest.apiVersion -isnot [long] -or $manifest.apiVersion -lt 1) { throw 'apiVersion が正しくありません' }
    if ($manifest.assembly -cnotmatch '\A[^/\\:]+\.dll\z' -or $manifest.assembly -cnotin $names) { throw "zip に $($manifest.assembly) がありません" }
    $manifest
}

# アプリの一覧の 1 項目
function New-Entry($Manifest, [string]$Url, [string]$Sha256) {
    [pscustomobject][ordered]@{
        id = $Manifest.id; name = $Manifest.name; version = $Manifest.version; category = $Manifest.category
        description = $Manifest.description; author = $Manifest.author
        apiVersion = $Manifest.apiVersion; assembly = $Manifest.assembly
        url = $Url; sha256 = $Sha256
    }
}

function Get-Sha256([string]$Path) { (Get-FileHash $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

function Test-Registration([IO.FileInfo]$File, [string]$Work) {
    $entry = Get-Content $File -Raw | ConvertFrom-Json
    $id = $File.BaseName
    if ($id -cnotmatch '\A[a-z0-9]+(-[a-z0-9]+)*\z') { throw 'ファイル名は <ID>.json にしてください' }
    if ($entry.repository -cnotmatch '\A[A-Za-z0-9-]+/[A-Za-z0-9._-]+\z') { throw "repository が正しくありません: $($entry.repository)" }
    if ($entry.version -cnotmatch '\A\d+(\.\d+){1,3}\z') { throw "version が正しくありません: $($entry.version)" }
    if ($entry.commit -cnotmatch '\A[0-9a-f]{40}\z') { throw 'commit は 40 桁で書いてください' }
    if ($entry.sha256 -cnotmatch '\A[0-9a-f]{64}\z') { throw 'sha256 は小文字の 64 桁で書いてください' }

    $url = "https://github.com/$($entry.repository)/releases/download/v$($entry.version)/$id-$($entry.version).zip"
    $zip = Join-Path $Work "$id.zip"
    Invoke-WebRequest $url -OutFile $zip
    if ((Get-Sha256 $zip) -cne $entry.sha256) { throw 'zip の SHA-256 が登録と違います' }

    # 登録されたリポジトリの、登録されたコミットとタグから、決められた手順で作られたことを確かめる
    $verified = $false
    foreach ($signer in $signers) {
        $log = gh attestation verify $zip --repo $entry.repository --cert-identity $signer --source-digest $entry.commit `
            --source-ref "refs/tags/v$($entry.version)" --deny-self-hosted-runners 2>&1
        if ($LASTEXITCODE -eq 0) { $verified = $true; break }
    }
    if (-not $verified) { throw "証明書を確認できません: $($log -join ' ')" }

    $manifest = Read-Manifest $zip
    if ($manifest.id -cne $id) { throw "ファイル名と plugin.json の id が違います: $($manifest.id)" }
    if ($manifest.version -cne $entry.version) { throw "登録と plugin.json の version が違います: $($manifest.version)" }
    # 画面に出る作者名で、ほかの人になりすませないようにする
    $owner = $entry.repository.Split('/')[0]
    if ($manifest.author -ne $owner) { throw "plugin.json の author は、リポジトリの所有者（$owner）にしてください" }
    New-Entry $manifest $url $entry.sha256
}

if ($LocalPackages) {
    $folder = (Resolve-Path $LocalPackages).Path
    $output = Join-Path $folder 'plugins.json'
    $entries = foreach ($zip in Get-ChildItem $folder -Filter *.zip) { New-Entry (Read-Manifest $zip.FullName) $zip.Name (Get-Sha256 $zip.FullName) }
}
else {
    $output = Join-Path (New-Item (Join-Path $PSScriptRoot 'artifacts') -ItemType Directory -Force) 'plugins.json'
    $work = [IO.Directory]::CreateTempSubdirectory('gamecont-plugins-').FullName
    $failed = $false
    try {
        $entries = foreach ($file in Get-ChildItem (Join-Path $PSScriptRoot 'plugins') -Filter *.json) {
            try { Test-Registration $file $work; Write-Host "OK  $($file.BaseName)" }
            catch { $failed = $true; Write-Host "NG  $($file.BaseName): $_" }
        }
    }
    finally { [IO.Directory]::Delete($work, $true) }
    if ($failed) { throw '検査に通らないプラグインがあります' }
}

$sorted = @($entries | Where-Object { $_ } | Sort-Object { $i = $order.IndexOf($_.id); $i -lt 0 ? $order.Count : $i }, id)
[ordered]@{ plugins = $sorted } | ConvertTo-Json -Depth 5 | Set-Content $output
Write-Host "$($sorted.Count) 個: $output"
