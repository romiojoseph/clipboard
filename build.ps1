$ErrorActionPreference = 'Stop'

# Pre-build options
Write-Host "Select an option before building:" -ForegroundColor Cyan
Write-Host "  1. Build directly (Rust + Flutter + UPX)"
Write-Host "  2. Update safe dependencies first (cargo update + flutter pub upgrade), then build"
Write-Host "  3. Check outdated packages only (no build)"
Write-Host "  4. Exit"
$choice = Read-Host "Enter choice [1-4] (default: 1)"
if ([string]::IsNullOrWhiteSpace($choice)) { $choice = '1' }

switch ($choice) {
    '1' {
        # Proceed straight to build
    }
    '2' {
        Write-Host "Updating Rust dependencies (semver-compatible)..." -ForegroundColor Cyan
        cargo update
        if ($LASTEXITCODE -ne 0) {
            throw "cargo update failed with exit code $LASTEXITCODE"
        }

        Write-Host "Updating Flutter dependencies (compatible)..." -ForegroundColor Cyan
        Push-Location .\flutter
        try {
            flutter pub upgrade
            if ($LASTEXITCODE -ne 0) {
                throw "flutter pub upgrade failed with exit code $LASTEXITCODE"
            }
        } finally {
            Pop-Location
        }
    }
    '3' {
        Write-Host "=== Cargo (dry-run update) ===" -ForegroundColor Cyan
        cargo update --dry-run

        Write-Host "`n=== Flutter (outdated) ===" -ForegroundColor Cyan
        Push-Location .\flutter
        try {
            flutter pub outdated
            Write-Host "`n=== Flutter (major-versions dry-run) ===" -ForegroundColor Cyan
            flutter pub upgrade --major-versions --dry-run
        } finally {
            Pop-Location
        }
        exit 0
    }
    '4' {
        Write-Host "Cancelled." -ForegroundColor Gray
        exit 0
    }
    default {
        throw "Invalid choice: $choice"
    }
}

# 1. Build the Rust tray daemon in release mode
Write-Host "Building Rust daemon..." -ForegroundColor Cyan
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

# Stop running Rust/Flutter instances before rebuilding Flutter UI and overwriting ./bin/
Get-Process -Name clipboard -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1

# 2. Build the Flutter Windows UI in release mode
Write-Host "Building Flutter Windows UI..." -ForegroundColor Cyan
Push-Location .\flutter
try {
    flutter build windows
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter Windows build failed with exit code $LASTEXITCODE"
    }
} finally {
    Pop-Location
}

# Copy Rust output to ./bin/
if (-not (Test-Path .\bin)) {
    New-Item -ItemType Directory -Path .\bin | Out-Null
}
Copy-Item -Force (Join-Path $targetDir "release\Clipboard.exe") .\bin\

# 3. Compress the Rust binary with UPX if installed
if (Get-Command upx -ErrorAction SilentlyContinue) {
    Write-Host "Compressing Rust binary with UPX..." -ForegroundColor Yellow
    upx --best ".\bin\Clipboard.exe"
    if ($LASTEXITCODE -ne 0) {
        throw "UPX compression failed with exit code $LASTEXITCODE"
    }
} else {
    Write-Host "UPX not found on PATH. Skipping compression." -ForegroundColor Gray
}

# 4. Done
Write-Host "Build complete." -ForegroundColor Green
Write-Host "Rust daemon: .\bin\Clipboard.exe"
Write-Host "Flutter UI:  .\flutter\build\windows\x64\runner\Release\Clipboard.exe"