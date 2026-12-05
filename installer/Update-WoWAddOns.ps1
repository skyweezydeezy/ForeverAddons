param([switch]$SkipSelfUpdate)

# Bump this and "updater.version" in addons.json together whenever this file changes,
# so copies people already have replace themselves. scripts/manifest.py checks they match.
$UpdaterVersion = [version]'2.0.0'
$ManifestSchema = 1
$SuiteBase = 'https://raw.githubusercontent.com/skyweezydeezy/WoW-AddOns/refs/heads/main'

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Assert-GameClosed {
    if (Get-Process -Name 'Wow', 'WowClassic', 'WowClassicT', 'WowForever', 'WowT' -ErrorAction SilentlyContinue) {
        throw 'Close World of Warcraft and run the updater again.'
    }
}

function Get-AddonVersion([string]$Manifest) {
    $match = [regex]::Match($Manifest, '(?m)^## Version: ([0-9]+\.[0-9]+\.[0-9]+)\s*$')
    if (-not $match.Success) { throw 'Invalid addon version in manifest.' }
    return [version]$match.Groups[1].Value
}

function Get-ZipAddonVersion([string]$ZipPath, [string]$Name) {
    $archive = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $entry = $archive.GetEntry("$Name/$Name.toc")
        if (-not $entry) { throw "$Name is missing from $([IO.Path]::GetFileName($ZipPath))." }
        $reader = New-Object IO.StreamReader($entry.Open())
        try { return Get-AddonVersion $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $archive.Dispose() }
}

# Copies shipped inside the installer, in the addons folder next to this script.
function Get-BundledPackage([string]$Name) {
    $folder = Join-Path $PSScriptRoot 'addons'
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) { return $null }
    $best = $null
    foreach ($file in @(Get-ChildItem -LiteralPath $folder -Filter "$Name-*.zip" -File)) {
        try { $version = Get-ZipAddonVersion $file.FullName $Name } catch { continue }
        if (-not $best -or $version -gt $best.Version) { $best = @{ Version = $version; Path = $file.FullName } }
    }
    return $best
}

function Find-AddOnsFolder {
    $settings = Join-Path $PSScriptRoot 'forever-path.txt'
    if (Test-Path -LiteralPath $settings) {
        $forever = ([IO.File]::ReadAllText($settings)).Trim()
    } else {
        $forever = Join-Path ${env:ProgramFiles(x86)} 'World of Warcraft\_forever_'
        if (-not (Test-Path -LiteralPath $forever -PathType Container)) {
            $forever = (Read-Host 'Enter the full path to your _forever_ folder').Trim().Trim('"')
        }
    }
    if (-not (Test-Path -LiteralPath $forever -PathType Container)) {
        throw 'The _forever_ folder does not exist. Correct forever-path.txt or remove it and retry.'
    }
    $forever = (Resolve-Path -LiteralPath $forever).Path
    if ((Split-Path -Leaf $forever) -ne '_forever_') { throw 'Choose the _forever_ folder itself.' }
    $folder = Join-Path $forever 'Interface\AddOns'
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    if (-not (Test-Path -LiteralPath $settings)) {
        [IO.File]::WriteAllText($settings, $forever)
    }
    return $folder
}

function Get-QuestieDBPackage {
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/Questie/QuestieDB/releases/latest'
    if ($release.tag_name -cnotmatch '^v([0-9]+\.[0-9]+\.[0-9]+)$') {
        throw 'QuestieDB published an unexpected release version.'
    }
    $version = [version]($release.tag_name.Substring(1))
    $file = "QuestieDB-$version-Forever.zip"
    $url = "https://github.com/Questie/QuestieDB/releases/download/v$version/$file"
    $asset = @($release.assets | Where-Object { $_.name -ceq $file -and $_.browser_download_url -ceq $url })
    if ($asset.Count -ne 1 -or $asset[0].digest -cnotmatch '^sha256:[a-f0-9]{64}$') {
        throw 'The official QuestieDB Forever ZIP or its SHA-256 digest was not found.'
    }
    return @{ Version = $version; Url = $url; Hash = $asset[0].digest.Substring(7) }
}

# The addon list. These rules match scripts/manifest.py, so a list from GitHub can
# only name skyweezydeezy's own addon repositories and plain ZIP paths inside them.
function Assert-Manifest($Manifest) {
    if (($Manifest.schema -as [int]) -lt 1) { throw 'The addon list has no schema.' }
    if ($Manifest.schema -gt $ManifestSchema) { throw 'The addon list needs a newer updater. Download Update-WoW-AddOns.zip again.' }
    $names = @{}
    $addons = @($Manifest.addons)
    if ($addons.Count -eq 0) { throw 'The addon list is empty.' }
    foreach ($addon in $addons) {
        if ("$($addon.name)" -cnotmatch '^[A-Za-z][A-Za-z0-9]{0,39}$' -or $names.ContainsKey("$($addon.name)")) {
            throw 'The addon list has a bad or repeated name.'
        }
        $names["$($addon.name)"] = $true
        if ($addon.source -ceq 'questiedb') {
            if ($addon.name -cne 'QuestieDB') { throw 'Only QuestieDB comes from the QuestieDB release.' }
        } elseif ($addon.source -ceq 'github') {
            if ("$($addon.repo)" -cnotmatch '^skyweezydeezy/[A-Za-z0-9._-]+$') { throw "The addon list has a bad repository for $($addon.name)." }
            if ("$($addon.zip)" -cnotmatch '^([A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+(-\{version\})?\.zip$') { throw "The addon list has a bad download for $($addon.name)." }
        }
        foreach ($extra in @($addon.ignore)) {
            if ($null -ne $extra -and "$extra" -cnotmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]*$') { throw "The addon list has a bad file name for $($addon.name)." }
        }
    }
    foreach ($addon in $addons) {
        foreach ($needed in @($addon.needs)) {
            if ($null -ne $needed -and -not $names.ContainsKey("$needed")) { throw "$($addon.name) needs $needed, which isn't in the addon list." }
        }
    }
}

# The newest list from GitHub, or the copy that came with this updater when offline.
function Get-Manifest {
    try {
        $manifest = (Invoke-WebRequest -UseBasicParsing -Uri "$SuiteBase/addons.json").Content | ConvertFrom-Json
        # A list for a newer updater is passed on as is, so Update-Updater can fetch that updater.
        if (-not (($manifest.schema -as [int]) -gt $ManifestSchema)) { Assert-Manifest $manifest }
        return $manifest
    } catch {
        Write-Host "Couldn't read the addon list from GitHub, so using the one that came with the updater. $($_.Exception.Message)" -ForegroundColor Yellow
    }
    $local = Join-Path $PSScriptRoot 'addons.json'
    if (-not (Test-Path -LiteralPath $local -PathType Leaf)) { throw 'No addon list found. Download Update-WoW-AddOns.zip again.' }
    $manifest = [IO.File]::ReadAllText($local) | ConvertFrom-Json
    Assert-Manifest $manifest
    return $manifest
}

# Replaces this script with the newer one on GitHub when the addon list says there is one.
# The download must parse, say it's the expected version and be complete; otherwise this
# copy stays. The copy it replaces is kept as Update-WoWAddOns.previous.ps1.
function Update-Updater($Manifest) {
    if ($SkipSelfUpdate -or -not $PSCommandPath) { return $false }
    $offered = "$($Manifest.updater.version)"
    if ($offered -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+$' -or [version]$offered -le $UpdaterVersion) { return $false }
    $self = $PSCommandPath
    $new = "$self.new"
    $previous = Join-Path $PSScriptRoot 'Update-WoWAddOns.previous.ps1'
    try {
        Invoke-WebRequest -UseBasicParsing -Uri "$SuiteBase/installer/Update-WoWAddOns.ps1" -OutFile $new
        $text = [IO.File]::ReadAllText($new)
        $errors = $null
        [Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$errors) | Out-Null
        if ($errors -and $errors.Count -gt 0) { throw 'the download is damaged.' }
        if (-not $text.TrimEnd().EndsWith('# End of Update-WoWAddOns.ps1')) { throw 'the download is incomplete.' }
        $match = [regex]::Match($text, "(?m)^\`$UpdaterVersion = \[version\]'([0-9]+\.[0-9]+\.[0-9]+)'")
        if (-not $match.Success -or [version]$match.Groups[1].Value -ne [version]$offered) { throw "the download isn't version $offered." }
        if (Test-Path -LiteralPath $previous) { Remove-Item -LiteralPath $previous -Force }
        [IO.File]::Replace($new, $self, $previous)
        Write-Host "Updated the updater to $offered."
        return $true
    } catch {
        Write-Host "Couldn't update the updater, so this copy will run. $($_.Exception.Message)" -ForegroundColor Yellow
        if (-not (Test-Path -LiteralPath $self) -and (Test-Path -LiteralPath $previous)) { Copy-Item -LiteralPath $previous -Destination $self }
        return $false
    } finally {
        if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force }
    }
}

function Update-Addon($Addon, [string]$AddOns) {
    $Name = $Addon.name
    $ZipPath = $Addon.zip
    $ignore = @($Addon.ignore | Where-Object { $_ })
    $digest = $null
    $source = $null
    if ($Addon.source -ceq 'questiedb') {
        $package = Get-QuestieDBPackage
        $latest = $package.Version
        $url = $package.Url
        $digest = $package.Hash
        $tocName = 'QuestieDB_Forever.toc'
    } else {
        $base = "https://raw.githubusercontent.com/$($Addon.repo)/refs/heads/main"
        $tocName = "$Name.toc"
        $bundled = Get-BundledPackage $Name
        $latest = $null
        try {
            $latest = Get-AddonVersion (Invoke-WebRequest -UseBasicParsing -Uri "$base/$Name/$tocName").Content
            $download = $ZipPath.Replace('{version}', $latest.ToString())
            $url = "$base/$download"
        } catch {
            if (-not $bundled) { throw }
        }
        # Use whichever is newer: GitHub or the copy included with this installer.
        if ($bundled -and (-not $latest -or $bundled.Version -gt $latest)) {
            $latest = $bundled.Version
            $source = $bundled.Path
        }
    }
    $target = Join-Path $AddOns $Name
    $toc = Join-Path $target $tocName
    if (Test-Path -LiteralPath $target) {
        $existing = Get-Item -LiteralPath $target -Force
        if ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "$Name is linked to another folder. Update that copy directly."
        }
        if (-not (Test-Path -LiteralPath $toc -PathType Leaf)) {
            throw "$Name already exists without an addon manifest. Move that folder aside and retry."
        }
        if ((Get-AddonVersion ([IO.File]::ReadAllText($toc))) -ge $latest) {
            Write-Host "$Name is up to date."
            return
        }
    }
    $stage = Join-Path $AddOns ('.addon-update-' + [guid]::NewGuid())
    $backup = Join-Path $stage 'previous'
    $ready = Join-Path $stage $Name
    [IO.Directory]::CreateDirectory($ready) | Out-Null
    $installed = $false
    try {
        $zip = Join-Path $stage 'addon.zip'
        if ($source) {
            Copy-Item -LiteralPath $source -Destination $zip
        } else {
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
        }
        if ($digest -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $digest) {
            throw 'The QuestieDB download failed its SHA-256 check.'
        }
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            $prefix = "$Name/"
            foreach ($entry in $archive.Entries) {
                if ($ignore -ccontains $entry.FullName) { continue }
                if (-not $entry.FullName.StartsWith($prefix, [StringComparison]::Ordinal)) {
                    throw 'Unexpected path in addon archive.'
                }
                $relative = $entry.FullName.Substring($prefix.Length)
                $path = $relative.TrimEnd('/')
                if ($relative -eq '') { continue }
                foreach ($part in $path.Split('/')) {
                    if ($part -notmatch '^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$' -or $part.EndsWith('.') -or
                        $part -match '^(CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])(\.|$)') {
                        throw 'Unsafe path in addon archive.'
                    }
                }
                $destination = Join-Path $ready ($path.Replace('/', [IO.Path]::DirectorySeparatorChar))
                if ($relative.EndsWith('/')) {
                    [IO.Directory]::CreateDirectory($destination) | Out-Null
                } else {
                    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination)) | Out-Null
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $destination)
                }
            }
        } finally { $archive.Dispose() }
        $newManifest = Join-Path $ready $tocName
        if ((Get-AddonVersion ([IO.File]::ReadAllText($newManifest))) -ne $latest) {
            throw "$Name changed while downloading. Run the updater again."
        }
        Assert-GameClosed
        if (Test-Path -LiteralPath $target) { [IO.Directory]::Move($target, $backup) }
        try {
            [IO.Directory]::Move($ready, $target)
            $installed = $true
        } catch {
            if (Test-Path -LiteralPath $backup) { [IO.Directory]::Move($backup, $target) }
            throw
        }
        Write-Host "$Name $latest installed."
    } finally {
        if ($installed -or -not (Test-Path -LiteralPath $backup)) {
            Remove-Item -LiteralPath $stage -Recurse -Force
        } else {
            Write-Warning "Previous files are available at $backup"
        }
    }
}

try {
    Assert-GameClosed
    $manifest = Get-Manifest
    if (Update-Updater $manifest) {
        # Run the new copy for the rest of this update.
        & (Get-Process -Id $PID).Path -NoLogo -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -SkipSelfUpdate
        exit $LASTEXITCODE
    }
    Assert-Manifest $manifest
    Write-Host 'Wayflare NPC data by the QuestieDB team and contributors.'
    Write-Host 'https://github.com/Questie/QuestieDB'
    $addons = Find-AddOnsFolder
    $failed = $false
    $ready = @{}
    foreach ($addon in @($manifest.addons)) {
        if ($addon.source -cne 'github' -and $addon.source -cne 'questiedb') {
            Write-Host "$($addon.name) needs a newer updater. Download Update-WoW-AddOns.zip again." -ForegroundColor Yellow
            $failed = $true
            continue
        }
        foreach ($needed in @($addon.needs | Where-Object { $_ })) {
            if (-not $ready[$needed]) {
                Write-Host "$($addon.name) uses $needed, which isn't installed yet. Run the updater again later to install it." -ForegroundColor Yellow
            }
        }
        try {
            Update-Addon $addon $addons
            $ready[$addon.name] = $true
        } catch {
            Write-Host "$($addon.name) update failed. $($_.Exception.Message)" -ForegroundColor Red
            $failed = $true
        }
    }
    if ($failed) { exit 1 }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# End of Update-WoWAddOns.ps1
