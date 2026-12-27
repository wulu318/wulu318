[CmdletBinding()]
param(
    [string]$Destination = (Join-Path (Get-Location) "vendor\nv-uefi-unlocker-v2.2.1"),
    [switch]$NoExtract
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$version = "v2.2.1"
$baseUrl = "https://github.com/physicsdolphin/nv-uefi-unlocker/releases/download/$version"
$hashFile = Join-Path $Destination "SHA256SUMS.txt"
$assets = @(
    @{ Name = "nv-uefi-unlocker-v2.2.1.zip"; Sha256 = "581fb4106a884c38f5a3b5049dab4aef88f32c3c396c35744068806eac19584e" },
    @{ Name = "ssdiag-x86_64-windows-0.8.24.exe"; Sha256 = "38efa4da231ebbd38c39fd0c4a79857f1b1a3b18f0484a58ec39ddb69ccd32de" },
    @{ Name = "BOOTX64.EFI.2.2.1"; Sha256 = "3aa2b2c36b2bcc51af8053718df68d5c696b4e7dcad472bd661d72e83deba976" },
    @{ Name = "BOOTX64.EFI.readonly.2.2.1"; Sha256 = "f3d3c1d188ee1b7364423d88b5eee3331665fe0df9e7c5b24f12059f2b959573" },
    @{ Name = "falcgen-x86_64-windows-0.3.1.exe"; Sha256 = "836fbf492d707e1cbb2e01045f50d6ec814430cd234f431cdc982213dc449634" },
    @{ Name = "falcgen-x86_64-linux-0.3.1"; Sha256 = "4f97a58b66b8b5a4da03f04221269b779b7be1d16e63a1e48828f11e5f4ea74b" },
    @{ Name = "make-secureboot-cert.ps1"; Sha256 = "33d23673607d7d597c6973823908c19a9f0e2f17965c96268677d7aeffe7b526" },
    @{ Name = "make-secureboot-cert.sh"; Sha256 = "de59cdcb7d9769850943e80526cea29e359858ada731ce1944ca28b83c474a33" }
)

function Get-PinnedFile {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Sha256
    )

    $target = Join-Path $Destination $Name
    if (Test-Path -LiteralPath $target) {
        $existing = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($existing -eq $Sha256) {
            Write-Host "OK (cached) $Name"
            return
        }
        Remove-Item -LiteralPath $target -Force
    }

    $part = "$target.part"
    if (Test-Path -LiteralPath $part) {
        Remove-Item -LiteralPath $part -Force
    }

    $url = "$baseUrl/$Name"
    Write-Host "Downloading $Name"
    Invoke-WebRequest -Uri $url -OutFile $part -UseBasicParsing
    $actual = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $Sha256) {
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
        throw "SHA-256 mismatch for $Name. Expected $Sha256, got $actual"
    }
    Move-Item -LiteralPath $part -Destination $target -Force
    Write-Host "OK $Name"
}

New-Item -ItemType Directory -Force -Path $Destination | Out-Null
Get-PinnedFile -Name "SHA256SUMS.2.2.1" -Sha256 "3aa96f932867246db34514f9fa5e9701c8d15208d7dfdd4d6b1e7ae53a459205"
Copy-Item -LiteralPath (Join-Path $Destination "SHA256SUMS.2.2.1") -Destination $hashFile -Force

foreach ($asset in $assets) {
    Get-PinnedFile -Name $asset.Name -Sha256 $asset.Sha256
}

if (-not $NoExtract) {
    $releaseDir = Join-Path $Destination "release"
    if (Test-Path -LiteralPath $releaseDir) {
        Remove-Item -LiteralPath $releaseDir -Recurse -Force
    }
    Expand-Archive -LiteralPath (Join-Path $Destination "nv-uefi-unlocker-v2.2.1.zip") -DestinationPath $releaseDir -Force
    Write-Host "Extracted to $releaseDir"
}

Write-Host "Pinned release v2.2.1 verified in $Destination"
