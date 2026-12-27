$ErrorActionPreference = 'Stop'
$update = Join-Path $PSScriptRoot '../scripts/Update-PluginManifest.ps1'
$manifest = New-TemporaryFile
$entry = New-TemporaryFile

try {
    $plugin = Get-Content (Join-Path $PSScriptRoot '../manifest.json') -Raw | ConvertFrom-Json
    $release = $plugin.versions[0]
    $expected = $release.checksum
    $release.checksum = ''
    ConvertTo-Json -InputObject @($plugin) -Depth 10 | Set-Content $manifest.FullName
    $plugin.versions[1] | ConvertTo-Json | Set-Content $entry.FullName
    $before = Get-Content $manifest.FullName -Raw

    # Updating a different version must leave the broken catalog untouched.
    try {
        & $update -ManifestPath $manifest.FullName -EntryPath $entry.FullName -ErrorAction Stop
        throw 'Accepted a blank checksum.'
    } catch {
        if ($_.Exception.Message -notlike '*invalid MD5 checksum*') { throw }
    }
    if ((Get-Content $manifest.FullName -Raw) -cne $before) { throw 'Modified invalid catalog.' }

    $release.checksum = $expected.ToLowerInvariant()
    $release | ConvertTo-Json | Set-Content $entry.FullName
    & $update -ManifestPath $manifest.FullName -EntryPath $entry.FullName
    $result = Get-Content $manifest.FullName -Raw | ConvertFrom-Json
    if ($result.versions[0].checksum -cne $expected) { throw 'Failed to repair checksum.' }
} finally {
    Remove-Item -LiteralPath $manifest.FullName, $entry.FullName
}
