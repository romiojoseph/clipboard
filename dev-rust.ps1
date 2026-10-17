#!/usr/bin/env pwsh

Write-Host "Clipboard Rust Development" -ForegroundColor Cyan

# Kill existing processes on port 1947
Write-Host "Cleaning up existing processes on port 1947..." -ForegroundColor Yellow
$procs = (Get-NetTCPConnection -LocalPort 1947 -State Listen -ErrorAction SilentlyContinue).OwningProcess | Sort-Object -Unique
if ($procs) {
    Stop-Process -Id $procs -Force -ErrorAction SilentlyContinue
    Write-Host "Stopped existing backend process" -ForegroundColor Green
}

# Run Rust backend (watching src/ only so DB writes in bin/ don't trigger restarts)
Write-Host "Starting Rust backend..." -ForegroundColor Green
if (Get-Command cargo-watch -ErrorAction SilentlyContinue) {
    cargo watch -w src -x run
} else {
    cargo run
}
