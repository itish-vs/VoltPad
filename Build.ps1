[CmdletBinding()]
param([switch]$Release, [switch]$Bundle, [string]$SdkPath, [string]$JavaPath = 'C:\Program Files\Java\jdk-21.0.12.1')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = $PSScriptRoot
$gradleVersion = '8.13'
$expectedHash = '20f1b1176237254a6fc204d8434196fa11a4cfb387567519c61556e8710aed78'
function Invoke-Checked([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe exited with code $LASTEXITCODE" }
}
Push-Location $root
try {
    if (-not $JavaPath) {
        $studioJdk = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
        if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) { $JavaPath = $env:JAVA_HOME }
        elseif (Test-Path (Join-Path $studioJdk 'bin\java.exe')) { $JavaPath = $studioJdk }
        else {
            $java = Get-Command java.exe -ErrorAction SilentlyContinue
            if ($java) { $JavaPath = Split-Path (Split-Path $java.Source -Parent) -Parent }
        }
    }
    if (-not $JavaPath -or -not (Test-Path (Join-Path $JavaPath 'bin\javac.exe'))) { throw 'Install Android Studio (bundled JDK) or JDK 17/21. Set JAVA_HOME or pass -JavaPath.' }
    $env:JAVA_HOME = (Resolve-Path $JavaPath).Path
    $env:Path = "$env:JAVA_HOME\bin;$env:Path"
    if (-not $SdkPath) {
        $candidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))
        $SdkPath = $candidates | Where-Object { $_ -and (Test-Path $_ -PathType Container) } | Select-Object -First 1
    }
    if (-not $SdkPath -or -not (Test-Path $SdkPath -PathType Container)) { throw 'Install Android Studio and Android SDK. Set ANDROID_HOME or pass -SdkPath.' }
    $sdk = (Resolve-Path $SdkPath).Path
    $env:ANDROID_HOME = $sdk
    $env:ANDROID_SDK_ROOT = $sdk
    $sdkProperty = $sdk.Replace('\','/').Replace(':','\:')
    Set-Content -Path (Join-Path $root 'local.properties') -Value "sdk.dir=$sdkProperty" -Encoding ASCII
    $missing = @()
    if (-not (Test-Path (Join-Path $sdk 'platforms\android-37.0\android.jar'))) { $missing += 'platforms;android-37.0' }
    if (-not (Test-Path (Join-Path $sdk 'build-tools\36.0.0\aapt2.exe'))) { $missing += 'build-tools;36.0.0' }
    if ($missing.Count -gt 0) {
        $sdkManager = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
        if (-not (Test-Path $sdkManager)) { throw ('Install these SDK components in Android Studio SDK Manager: ' + ($missing -join ', ') + '. Or install Android SDK Command-line Tools (latest).') }
        Write-Host 'Installing required SDK components. Accept SDK licences if prompted.'
        Invoke-Checked $sdkManager (@("--sdk_root=$sdk") + $missing)
    }
    $cache = Join-Path $env:LOCALAPPDATA 'VoltPad\BuildTools'
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    $gradle = Join-Path $cache "gradle-$gradleVersion\bin\gradle.bat"
    if (-not (Test-Path $gradle)) {
        $zip = Join-Path $cache "gradle-$gradleVersion-bin.zip"
        if (-not (Test-Path $zip) -or (Get-FileHash $zip -Algorithm SHA256).Hash -ne $expectedHash) {
            Write-Host "Downloading Gradle $gradleVersion..."
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing -Uri "https://services.gradle.org/distributions/gradle-$gradleVersion-bin.zip" -OutFile $zip
        }
        if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $expectedHash) { Remove-Item $zip -Force; throw 'Gradle download SHA-256 mismatch.' }
        Expand-Archive -Path $zip -DestinationPath $cache -Force
    }
    $tasks = @(':app:assembleDebug')
    if ($Release -or $Bundle) {
        foreach ($name in @('VOLTPAD_KEYSTORE','VOLTPAD_STORE_PASSWORD','VOLTPAD_KEY_ALIAS','VOLTPAD_KEY_PASSWORD')) {
            if (-not [Environment]::GetEnvironmentVariable($name)) { throw "Set $name before building a signed release. See README.md." }
        }
        $env:VOLTPAD_KEYSTORE = (Resolve-Path $env:VOLTPAD_KEYSTORE).Path
        $tasks = @(':app:assembleRelease')
        if ($Bundle) { $tasks += ':app:bundleRelease' }
    }
    Invoke-Checked $gradle (@('--no-daemon') + $tasks)
    $out = Join-Path $root 'out'
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    if ($Release -or $Bundle) {
        $apk = Join-Path $out 'VoltPad-release.apk'
        Copy-Item 'app\build\outputs\apk\release\app-release.apk' $apk -Force
        if ($Bundle) { Copy-Item 'app\build\outputs\bundle\release\app-release.aab' (Join-Path $out 'VoltPad-release.aab') -Force }
    } else {
        $apk = Join-Path $out 'VoltPad.apk'
        Copy-Item 'app\build\outputs\apk\debug\app-debug.apk' $apk -Force
    }
    Write-Host "APK: $apk" -ForegroundColor Green
    Get-FileHash $apk -Algorithm SHA256 | Format-List
    if ($Bundle) { Write-Host "AAB: $(Join-Path $out 'VoltPad-release.aab')" -ForegroundColor Green }
} finally { Pop-Location }
