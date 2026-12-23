$flutterPaths = @(
    "C:\src\flutter\bin\flutter.bat",
    "C:\flutter\bin\flutter.bat",
    "C:\flutter\flutter\bin\flutter.bat",
    "$env:LOCALAPPDATA\flutter\bin\flutter.bat",
    "C:\flutter_sdk\bin\flutter.bat",
    "C:\tools\flutter\bin\flutter.bat"
)

$flutterBin = $null
foreach ($path in $flutterPaths) {
    if (Test-Path $path) {
        $flutterBin = $path
        break
    }
}

if (-not $flutterBin) {
    # Search C drive
    $found = Get-ChildItem -Path "C:\" -Filter "flutter.bat" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) {
        $flutterBin = $found.FullName
    }
}

if ($flutterBin) {
    Write-Host "Found Flutter at: $flutterBin" -ForegroundColor Green
    & $flutterBin clean
    & $flutterBin pub get
    & $flutterBin build apk --release
    Write-Host "Build complete!" -ForegroundColor Green
} else {
    Write-Error "Flutter SDK not found on this machine. Please check where Flutter is installed."
}
