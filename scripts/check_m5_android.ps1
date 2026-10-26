param(
    [string]$Device = 'emulator-5554',
    [string]$Jdk = 'C:\Program Files\Eclipse Adoptium\jdk-21.0.7.6-hotspot',
    [string]$Adb = 'C:\Users\anand\AppData\Local\Android\sdk\platform-tools\adb.exe'
)
$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent $PSScriptRoot
if ($Device -notmatch '^emulator-[0-9]+$') { throw 'Use the isolated synthetic emulator.' }
$taskAvd = & $Adb -s $Device emu avd name
if ($taskAvd -notcontains 'HEBAT_M0_API_36_1') { throw 'Expected the owned HEBAT_M0_API_36_1 AVD.' }
if (-not (Test-Path -LiteralPath $Jdk)) { throw 'JDK21 path is unavailable.' }
$ready = Invoke-RestMethod -Uri 'http://127.0.0.1:8005/api/v1/health/ready' -TimeoutSec 5
if ($ready.status -ne 'ready') { throw 'Local API8005 PostgreSQL/Redis are not ready.' }
if (-not (Test-Path -LiteralPath (Join-Path $taskRoot 'tmp'))) {
    New-Item -ItemType Directory -Path (Join-Path $taskRoot 'tmp') | Out-Null
}

function Invoke-M5Phase {
    $phaseName = 'grant'
    $runFile = Join-Path $taskRoot "tmp/m5-$phaseName.cmd"
    $outFile = Join-Path $taskRoot "tmp/m5-$phaseName.log"
    $errFile = Join-Path $taskRoot "tmp/m5-$phaseName.err"
    $exitFile = Join-Path $taskRoot ("tmp/m5-" + [guid]::NewGuid().ToString('N') + '.exit')
    @"
@echo off
set JAVA_HOME=$Jdk
set GRADLE_OPTS=-Dorg.gradle.java.home="$Jdk" -Dorg.gradle.internal.http.connectionTimeout=15000 -Dorg.gradle.internal.http.socketTimeout=15000
cd /d "$taskRoot\mobile"
call flutter test integration_test/warnings_flow_test.dart -d $Device --no-pub
set "M5_TEST_EXIT=%ERRORLEVEL%"
> "$exitFile" echo %M5_TEST_EXIT%
exit /b %M5_TEST_EXIT%
"@ | Set-Content -LiteralPath $runFile -Encoding ASCII
    $child = Start-Process -FilePath 'cmd.exe' -ArgumentList @('/d','/c',"`"$runFile`"") -WindowStyle Hidden -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    $granted = $false
    $deadline = (Get-Date).AddMinutes(8)
    while (-not $child.HasExited -and (Get-Date) -lt $deadline) {
        $output = Get-Content -LiteralPath $outFile -Raw -ErrorAction SilentlyContinue
        if (-not $granted -and $output -and $output.Contains('M5_READY_FOR_GRANT')) {
            & $Adb -s $Device shell appops set --uid id.ac.ui.hebat POST_NOTIFICATION allow
            & $Adb -s $Device shell appops set id.ac.ui.hebat POST_NOTIFICATION allow
            & $Adb -s $Device shell pm grant id.ac.ui.hebat android.permission.POST_NOTIFICATIONS
            if ($LASTEXITCODE -ne 0) { throw 'Synthetic app permission grant failed.' }
            $granted = $true
        }
        Start-Sleep -Milliseconds 250
        $child.Refresh()
    }
    if (-not $child.HasExited) {
        # Only terminate the process tree launched by this harness.
        & taskkill.exe /PID $child.Id /T /F | Out-Null
        throw 'Android test exceeded the harness deadline.'
    }
    Get-Content -LiteralPath $outFile -Tail 25
    Get-Content -LiteralPath $errFile -Tail 10
    if (-not (Test-Path -LiteralPath $exitFile)) { throw "M5 $phaseName process exited without a result." }
    $testExit = [int](Get-Content -LiteralPath $exitFile -Raw).Trim()
    if ($testExit -ne 0) { throw "M5 $phaseName flow failed (exit $testExit)." }
}

Invoke-M5Phase
