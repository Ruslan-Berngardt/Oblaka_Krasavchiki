param(
    [switch]$Apply
)

$timer = [System.Diagnostics.Stopwatch]::StartNew()
$ErrorActionPreference = "Stop"

Set-Location "$PSScriptRoot\.."

$stateFile = "$env:LOCALAPPDATA\kadr-rollback\last-good.txt"
$url = "http://127.0.0.1:8084/api/health"
$container = "kadr-rollback-backend-1"

if (!(Test-Path $stateFile)) {
    throw "Last working image was not saved"
}

$image = (Get-Content $stateFile -Raw).Trim()

if ($image -notmatch '^ghcr\.io/[^/]+/kadr-backend@sha256:[a-f0-9]{64}$') {
    throw "Invalid saved image reference"
}

$env:KADR_IMAGE = $image

$rollbackArgs = @(
    "-p", "kadr-rollback",
    "--env-file", "Lab2/.env.docker",
    "-f", "Lab2/compose.yaml",
    "-f", "Lab2/compose.override.yaml",
    "-f", "Lab3/compose.deploy.yaml",
    "-f", "Lab3/compose.rollback.yaml"
)

Write-Host "Previous working image:" -ForegroundColor Cyan
Write-Host $image

$imageId = docker image inspect $image --format "{{.Id}}"

if ($LASTEXITCODE -ne 0) {
    throw "Saved image is not available locally"
}

$backupId = docker image inspect kadr-rollback:last-good --format "{{.Id}}"

if ($LASTEXITCODE -ne 0 -or $backupId -ne $imageId) {
    throw "Local backup image mismatch"
}

Write-Host "Backup image verified" -ForegroundColor Green

docker compose @rollbackArgs config --quiet

if ($LASTEXITCODE -ne 0) {
    throw "Invalid Docker Compose configuration"
}

Write-Host "Configuration verified" -ForegroundColor Green

if ($Apply) {
    Write-Host "Starting rollback..." -ForegroundColor Yellow

    docker compose @rollbackArgs up -d --no-deps --force-recreate --no-build --pull never --wait --wait-timeout 90 backend

    if ($LASTEXITCODE -ne 0) {
        throw "Backend rollback failed"
    }

    docker compose @rollbackArgs exec -T frontend nginx -s reload

    if ($LASTEXITCODE -ne 0) {
        throw "Nginx reload failed"
    }
}

$actual = docker inspect $container --format "{{.Config.Image}}"

if ($LASTEXITCODE -ne 0 -or $actual -ne $image) {
    throw "Running image does not match saved image"
}

$health = docker inspect $container --format "{{.State.Health.Status}}"

if ($LASTEXITCODE -ne 0 -or $health -ne "healthy") {
    throw "Backend is not healthy"
}

Write-Host "Running image verified" -ForegroundColor Green

$success = $false

for ($i = 1; $i -le 30; $i++) {
    $reply = @(curl.exe -s -i --max-time 3 $url)

    if ($LASTEXITCODE -eq 0 -and
        $reply[0] -match '^HTTP/\S+ 200\b' -and
        $reply -contains "X-Backend-Instance: $image") {

        try {
            $data = $reply[-1] | ConvertFrom-Json
            if ($data.status -eq "ok" -and
                $data.database -eq "connected") {
                $success = $true
                break
            }
        }
        catch {
            $success = $false
        }
    }

    Start-Sleep -Seconds 1
}

if (!$success) {
    throw "API verification failed"
}

$timer.Stop()

$reply | Select-String '^(HTTP/|X-Backend-Instance:|\{)'

if ($Apply) {
    Write-Host "ROLLBACK SUCCESSFUL" -ForegroundColor Green
    Write-Host ("Recovery time: {0:N2} seconds" -f $timer.Elapsed.TotalSeconds) -ForegroundColor Cyan
}
else {
    Write-Host "CHECK PASSED" -ForegroundColor Green
    Write-Host "No containers were changed" -ForegroundColor Green
}
