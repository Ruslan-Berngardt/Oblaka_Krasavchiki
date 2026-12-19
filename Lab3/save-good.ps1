$ErrorActionPreference = "Stop"

$container = "kadr-rollback-backend-1"
$url = "http://127.0.0.1:8084/api/health"

$image = docker inspect $container --format "{{.Config.Image}}"
if ($LASTEXITCODE -ne 0) {
    throw "Backend container not found"
}

$health = docker inspect $container --format "{{.State.Health.Status}}"

if ($health -ne "healthy") {
    throw "Backend is not healthy"
}

if ($image -notmatch '^ghcr\.io/[^/]+/kadr-backend@sha256:[a-f0-9]{64}$') {
    throw "Expected an image pinned by digest"
}

$response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5
$data = $response.Content | ConvertFrom-Json

if ($response.StatusCode -ne 200 -or
    $data.status -ne "ok" -or
    $data.database -ne "connected" -or
    $response.Headers["X-Backend-Instance"] -ne $image) {
    throw "API verification failed"
}

$imageId = docker inspect $container --format "{{.Image}}"
if ($LASTEXITCODE -ne 0) {
    throw "Cannot get image ID"
}

docker image tag $imageId kadr-rollback:last-good
if ($LASTEXITCODE -ne 0) {
    throw "Cannot save local image tag"
}

$stateDir = Join-Path $env:LOCALAPPDATA "kadr-rollback"
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null

$image | Set-Content -Path "$stateDir\last-good.txt" -Encoding ASCII

Write-Host "Backend is healthy" -ForegroundColor Green
Write-Host "Database is connected" -ForegroundColor Green
Write-Host "Last working image saved:" -ForegroundColor Green
Write-Host $image
Write-Host "Local tag: kadr-rollback:last-good" -ForegroundColor Green
