# CI script to run flutter analyze and flutter test
Write-Host "Running flutter analyze..." -ForegroundColor Cyan
flutter analyze
if ($LASTEXITCODE -ne 0) {
    Write-Host "Analyze failed!" -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "Running flutter test..." -ForegroundColor Cyan
flutter test
if ($LASTEXITCODE -ne 0) {
    Write-Host "Tests failed!" -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "CI verification passed!" -ForegroundColor Green
