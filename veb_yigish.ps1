# Ilovani o'zgartirgandan keyin veb versiyani qayta yig'adi.
# Yo'lda apostrof (Navro'z) bo'lsa Flutter test/build buzilishi mumkin,
# shuning uchun C:\reksai_build papkasida yig'iladi.
# Server manzili: .\veb_yigish.ps1 -Api https://sizning-space.hf.space
param([string]$Api = "http://localhost:7860")

$src = Join-Path $PSScriptRoot "app"
$tmp = "C:\reksai_build"
$env:PUB_CACHE = "C:\pub-cache"
$flutter = "C:\flutter\bin\flutter.bat"

New-Item -ItemType Directory -Force $tmp | Out-Null
foreach ($item in "lib", "test", "assets", "web", "android", "ios", "pubspec.yaml", "pubspec.lock", "analysis_options.yaml", "firebase.json", ".metadata") {
    $target = Join-Path $tmp $item
    if (Test-Path $target) { Remove-Item -Recurse -Force $target }
    Copy-Item -Recurse (Join-Path $src $item) $target
}

Push-Location $tmp
& $flutter pub get
& $flutter test
if ($LASTEXITCODE -eq 0) { & $flutter build web --release "--dart-define=REKS_API=$Api" }
$ok = $LASTEXITCODE -eq 0
Pop-Location

if ($ok) {
    New-Item -ItemType Directory -Force "$src\build" | Out-Null
    if (Test-Path "$src\build\web") { Remove-Item -Recurse -Force "$src\build\web" }
    Copy-Item -Recurse "$tmp\build\web" "$src\build\web"
    Write-Host "Tayyor: app\build\web"
}
