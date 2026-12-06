param(
    [Parameter(Mandatory=$true)][string]$ApkPath,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9a-f]{40}$')][string]$Commit,
    [Parameter(Mandatory=$true)][ValidatePattern('^v[0-9]+\.[0-9]+\.[0-9]+-alpha\.[0-9]+$')][string]$Tag,
    [Parameter(Mandatory=$true)][string]$Notes,
    [string]$Gh = 'gh',
    [switch]$VerifyOnly
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$repo = '111nndel/ArtOfficeCraft-Mobile'
$apk = (Resolve-Path -LiteralPath $ApkPath).Path
$notesFile = (Resolve-Path -LiteralPath $Notes).Path
Push-Location $root
try {
    $resolved = & $Gh api "repos/$repo/commits/$Commit" --jq .sha
    if ($LASTEXITCODE -ne 0 -or $resolved -ne $Commit) {throw 'Source commit unavailable on GitHub'}
    python tools/verify_android_apk.py $apk
    if ($LASTEXITCODE -ne 0) {throw 'APK verification failed'}
    $sdk = $env:ANDROID_HOME
    if (-not $sdk) {$sdk = $env:ANDROID_SDK_ROOT}
    if (-not $sdk) {throw 'Set ANDROID_HOME or ANDROID_SDK_ROOT'}
    $buildTools = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory |
        Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
    $permissions = & (Join-Path $buildTools 'aapt.exe') dump permissions $apk
    if ($LASTEXITCODE -ne 0) {throw 'Could not inspect Android permissions'}
    $androidPermissions = [regex]::Matches(($permissions -join "`n"), "uses-permission(?:-sdk-23)?: name='(android\.permission\.[^']+)'") |
        ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    if (($androidPermissions -join ',') -ne 'android.permission.CAMERA,android.permission.INTERNET,android.permission.RECORD_AUDIO,android.permission.REQUEST_INSTALL_PACKAGES') {
        throw 'Expected only camera, Internet, microphone and package-installer permissions'
    }
    $badging = & (Join-Path $buildTools 'aapt.exe') dump badging $apk
    if ($LASTEXITCODE -ne 0 -or $badging -contains 'application-debuggable') {
        throw 'Public APK must have Android debugging disabled'
    }
    # Java warnings are stderr diagnostics, not signature failure. Windows
    # PowerShell can turn redirected native stderr into a terminating error.
    $previousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $signature = & (Join-Path $buildTools 'apksigner.bat') verify --print-certs $apk
        $signatureExit = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousErrorAction
    }
    if ($signatureExit -ne 0) {throw 'APK signature verification failed'}
    if (($signature -join "`n") -notmatch 'Signer #1 certificate SHA-256 digest: 4e16cc21d19cdcde840361cd34fbdcfbf901b48c6f8ff66ef473e7ddf4a05005') {
        throw 'Unexpected signing certificate: restore the established preview key; do not publish an incompatible update'
    }
    & (Join-Path $buildTools 'zipalign.exe') -c -P 16 4 $apk
    if ($LASTEXITCODE -ne 0) {throw 'APK ZIP alignment failed'}
    if ($VerifyOnly) {
        Write-Output 'APK checks and established preview certificate verified; nothing published'
        return
    }
    $folder = Join-Path $root "build\publish-$Tag"
    New-Item -ItemType Directory -Force $folder | Out-Null
    $version = [regex]::Match(($badging -join "`n"), "versionName='([^']+)'").Groups[1].Value
    $compatibility = "ArtOfficeCraft-Mobile-$version-arm64-preview.apk"
    $download = "Omnialldoc-$version-arm64-preview.apk"
    $compatibilityApk = Join-Path $folder $compatibility
    $downloadApk = Join-Path $folder $download
    foreach ($destination in @($compatibilityApk, $downloadApk)) {
        if ($apk -ne $destination) {Copy-Item -LiteralPath $apk -Destination $destination -Force}
    }
    $hash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
    $shaFile = Join-Path $folder 'SHA256SUMS.txt'
    @("$hash  $download", "$hash  $compatibility") | Set-Content $shaFile -Encoding Ascii
    $manifest = Join-Path $folder 'build-info.json'
    @{
        sourceCommit=$Commit; tag=$Tag; apk=$compatibility; sha256=$hash;
        signing='existing development certificate'; updatePermissionsVerified=$true; documentProcessing='on-device image OCR and dictation; bundled models';
        signingCertificateSha256='4e16cc21d19cdcde840361cd34fbdcfbf901b48c6f8ff66ef473e7ddf4a05005';
        version=$version;
        versionCode=[int]([regex]::Match(($badging -join "`n"), "versionCode='([0-9]+)'").Groups[1].Value);
        engines=(Get-Content upstream/engines.lock.json -Raw | ConvertFrom-Json).engines
    } | ConvertTo-Json -Depth 8 | Set-Content $manifest -Encoding UTF8
    & $Gh release create $Tag --repo $repo --target $Commit --draft --prerelease `
        --title "Omnialldoc $Tag (Android development preview)" --notes-file $notesFile
    if ($LASTEXITCODE -ne 0) {throw 'Could not create draft release'}
    & $Gh release upload $Tag $downloadApk $compatibilityApk $shaFile $manifest assets/legal/rust-licenses.json --repo $repo
    if ($LASTEXITCODE -ne 0) {throw 'Upload failed; release remains a draft'}
    & $Gh release edit $Tag --repo $repo --draft=false
    if ($LASTEXITCODE -ne 0) {throw 'Could not publish the prepared prerelease'}
    & $Gh release view $Tag --repo $repo --json url,assets
} finally {
    Pop-Location
}
