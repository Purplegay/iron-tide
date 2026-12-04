param(
    [string]$NativeDir = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
$inc = Join-Path $NativeDir 'include'
$src = Join-Path $NativeDir 'src\irontide_native.cpp'
$bin = Join-Path $NativeDir 'bin'
New-Item -ItemType Directory -Force -Path $bin | Out-Null
$out = Join-Path $bin 'libirontide_native.windows.x86_64.dll'
$gxx = 'C:\msys64\ucrt64\bin\g++.exe'
if (-not (Test-Path $gxx)) { throw "Missing UCRT64 g++ at $gxx" }
$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
& $gxx '-std=c++20' '-O3' '-msse4.2' '-fno-exceptions' '-fno-rtti' '-Wall' '-Wextra' '-shared' '-s' `
    '-I' $inc $src '-o' $out `
    '-static-libgcc' '-static-libstdc++' '-Wl,-Bstatic' '-lstdc++' '-lwinpthread' '-Wl,-Bdynamic'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$fi = Get-Item $out
Write-Host ("BUILT_OK: {0} ({1:N0} bytes)" -f $fi.Name, $fi.Length)
& 'C:\msys64\ucrt64\bin\objdump.exe' -p $out | Select-String 'DLL Name:'
