# run_dev.ps1 — run Twinnin against the DEV project, the way a production build runs (CR-064: there is no demo).
#
#   cd "D:\Narrate D & C\Implementation\app"
#   .\run_dev.ps1                 # first emulator / device flutter finds
#   .\run_dev.ps1 -d emulator-5554
#
# Reads ONLY the public URL and the publishable key from ..\.env (never prints them, never reads anything else), and
# builds for the DEV target. In the running app: r = reload, R = restart, q = quit.
# Sign in with a synthetic DEV login (tests\hosted\DEV-TEST-LOGINS.md). Never a real person's account: DEV holds
# synthetic data only (rule 59).
$ErrorActionPreference = 'Stop'
$envFile = Join-Path $PSScriptRoot '..\.env'
if (-not (Test-Path $envFile)) { throw "No ..\.env next to the app folder: ask for the DEV configuration." }
$url = $null; $key = $null
foreach ($line in Get-Content $envFile) {
  if ($line -match '^\s*SUPABASE_URL=(.*)$') { $url = $matches[1].Trim().Trim('"') }
  if ($line -match '^\s*SUPABASE_PUBLISHABLE_KEY=(.*)$') { $key = $matches[1].Trim().Trim('"') }
}
if (-not $url -or -not $key) { throw "..\.env lacks SUPABASE_URL or SUPABASE_PUBLISHABLE_KEY." }
Set-Location $PSScriptRoot
flutter run `
  --dart-define=TWINNIN_BUILD_TARGET=dev `
  "--dart-define=TWINNIN_API_URL=$url" `
  "--dart-define=TWINNIN_PUBLISHABLE_KEY=$key" `
  @args
