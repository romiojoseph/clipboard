$ErrorActionPreference = 'Stop'

# Build the React frontend first
Push-Location .\web
npm run build
Pop-Location

# Build the Rust project in release mode
$targetDir = Join-Path $env:TEMP "clipboard_rust_target"
# A cancelled/interrupted Cargo build can leave generated bindgen files missing
# while preserving the rest of the target cache. Start from a clean, explicit
# temporary target directory so we never package a stale executable.
if (Test-Path -LiteralPath $targetDir) {
    Remove-Item -LiteralPath $targetDir -Recurse -Force
}
cargo build --release --target-dir $targetDir
if ($LASTEXITCODE -ne 0) {
    throw "Rust release build failed with exit code $LASTEXITCODE"
}

# Copy output to ./bin/
if (-not (Test-Path .\bin)) { New-Item -ItemType Directory -Path .\bin }
Get-Process -Name clipboard -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1
Copy-Item -Force (Join-Path $targetDir "release\Clipboard.exe") .\bin\

# Compress with UPX if installed
if (Get-Command upx -ErrorAction SilentlyContinue) {
    Write-Host "Compressing with UPX..." -ForegroundColor Yellow
    upx --best ".\bin\Clipboard.exe"
} else {
    Write-Host "UPX not found on PATH. Skipping compression." -ForegroundColor Gray
}

Write-Host "Build complete. Executable at .\bin\Clipboard.exe"
