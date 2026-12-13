# install-lfs-windows.ps1
# Downloads the latest LFS build (system + VulnBox security labs) from
# GitHub Releases and imports it as a WSL distro.
#
# Usage (PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\install-lfs-windows.ps1
# Optional: -DistroName LFS-VulnBox -InstallDir C:\Users\<you>\LFS-VulnBox
#
# Requires: Windows 10/11 with WSL2 enabled (wsl --install), curl.exe
# (built into Windows 10 1803+). No GitHub account or token needed:
# the release assets are public.

param(
    [string]$DistroName = 'LFS-VulnBox',
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'LFS-VulnBox'),
    [string]$DownloadDir = (Join-Path $env:USERPROFILE 'LFS-VulnBox-dl')
)

$ErrorActionPreference = 'Stop'
$Repo = '0xDracarys/lfs-automated-build'

function Log($m) { Write-Host "[LFS] $m" }

# --- 1. Find the latest release and its assets -------------------------
Log "Querying latest release of $Repo ..."
$headers = @{ 'User-Agent' = 'lfs-installer' }
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers
Log "Latest release: $($release.tag_name)"

$system = $release.assets | Where-Object { $_.name -like 'lfs-system-*.tar.gz' } | Select-Object -First 1
$labs   = $release.assets | Where-Object { $_.name -like 'vuln-labs-*.tar.gz' }  | Select-Object -First 1
if (-not $system) { throw "No lfs-system-*.tar.gz asset in release $($release.tag_name)" }
if (-not $labs)   { Log "WARNING: no vuln-labs-*.tar.gz asset - installing clean system only" }

# --- 2. Download with resume + exact-size verification -----------------
New-Item -ItemType Directory -Force $DownloadDir | Out-Null

function Fetch($asset, $file) {
    while ($true) {
        $have = 0
        if (Test-Path $file) { $have = (Get-Item $file).Length }
        if ($have -eq $asset.size) { Log "$($asset.name) complete ($($asset.size) bytes)"; break }
        if ($have -gt $asset.size) { Remove-Item $file -Force; $have = 0 }
        Log "Downloading $($asset.name): $have / $($asset.size) bytes"
        curl.exe -L -C - -o $file $asset.browser_download_url
        Start-Sleep -Seconds 3
    }
}

$systemFile = Join-Path $DownloadDir 'system.tar.gz'
Fetch $system $systemFile

$labsFile = $null
if ($labs) {
    $labsFile = Join-Path $DownloadDir 'labs.tar.gz'
    Fetch $labs $labsFile
}

# --- 3. Import as WSL distro -------------------------------------------
$existing = wsl.exe -l -q
if ($existing -contains $DistroName) {
    Log "Distro '$DistroName' already exists - skipping import."
    Log "To reinstall: wsl --unregister $DistroName  (this deletes it), then re-run."
} else {
    Log "Importing distro '$DistroName' into $InstallDir ..."
    New-Item -ItemType Directory -Force $InstallDir | Out-Null
    wsl.exe --import $DistroName $InstallDir $systemFile
    if ($LASTEXITCODE -ne 0) { throw "wsl --import failed (exit $LASTEXITCODE)" }
    Log "Import done."
}

# --- 4. Extract security labs into the distro root ---------------------
if ($labsFile) {
    Log "Extracting security labs into distro root ..."
    cmd.exe /c "type `"$labsFile`" | wsl.exe -d $DistroName -- tar -xzf - -C /"
    if ($LASTEXITCODE -ne 0) { throw "Labs extraction failed (exit $LASTEXITCODE)" }
    Log "Labs extracted. Contents of /opt:"
    wsl.exe -d $DistroName -- sh -c 'ls /opt; ls -l /usr/bin/vulnbox-start'
}

# --- 5. Next steps ------------------------------------------------------
Write-Host ''
Write-Host '============================================================'
Write-Host " LFS installed as WSL distro: $DistroName"
Write-Host '============================================================'
Write-Host " Open it:            wsl -d $DistroName"
if ($labsFile) {
    Write-Host ' Start the labs:     vulnbox-start'
    Write-Host '   OWASP Juice Shop  http://localhost:3000'
    Write-Host '   DVWA              http://localhost:80'
    Write-Host '   WebGoat           http://localhost:8080/WebGoat'
    Write-Host ' Stop the labs:      vulnbox-stop'
}
Write-Host " Remove everything:  wsl --unregister $DistroName"
Write-Host ''
