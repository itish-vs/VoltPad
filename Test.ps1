$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dest = Join-Path $env:TEMP ('VoltPadTests-' + [Guid]::NewGuid())
New-Item -ItemType Directory $dest | Out-Null
try {
    $javac = 'javac.exe'; $java = 'java.exe'
    if ($env:JAVA_HOME) { $javac = Join-Path $env:JAVA_HOME 'bin\javac.exe'; $java = Join-Path $env:JAVA_HOME 'bin\java.exe' }
    & $javac -d $dest (Join-Path $root 'app\src\main\java\com\voltpad\controller\PadReport.java') (Join-Path $root 'tests\PadReportTest.java')
    if ($LASTEXITCODE -ne 0) { throw 'Test compilation failed.' }
    & $java -cp $dest com.voltpad.controller.PadReportTest
    if ($LASTEXITCODE -ne 0) { throw 'Test failed.' }
} finally { Remove-Item $dest -Recurse -Force }
