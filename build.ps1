# JBEdu 자동 로그인 빌드 스크립트
# AutoHotkey v1.1(Ahk2Exe 포함)이 설치되어 있어야 합니다.
# 결과물: dist\JBEdu_AutoLogin.exe  (GitHub에는 올리지 말고 Releases에 첨부)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $root 'src\JBEdu_AutoLogin.ahk'
$dist = Join-Path $root 'dist'
$out  = Join-Path $dist 'JBEdu_AutoLogin.exe'

$ahk2exe = 'C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe'
$base    = Get-ChildItem 'C:\Program Files\AutoHotkey' -Recurse -Filter 'AutoHotkeyU32.exe' |
           Where-Object { $_.FullName -match 'v1\.' } | Select-Object -First 1 -ExpandProperty FullName
if (-not (Test-Path $ahk2exe) -or -not $base) { throw 'AutoHotkey v1.1과 Ahk2Exe를 찾을 수 없습니다.' }

# 한글이 깨지지 않도록 스크립트를 UTF-8(BOM)으로 맞춤
$text = [IO.File]::ReadAllText($src)
[IO.File]::WriteAllText($src, $text, (New-Object Text.UTF8Encoding $true))

New-Item -ItemType Directory -Force $dist | Out-Null
if (Test-Path $out) { Remove-Item $out }

$p = Start-Process $ahk2exe -Wait -PassThru -ArgumentList @(
    '/in', "`"$src`"", '/out', "`"$out`"", '/base', "`"$base`"", '/silent')
if ($p.ExitCode -ne 0 -or -not (Test-Path $out)) { throw "빌드 실패 (exit $($p.ExitCode))" }

Get-Item $out | Select-Object Name, Length, LastWriteTime
