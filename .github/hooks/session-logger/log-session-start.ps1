Set-StrictMode -Version Latest


$ErrorActionPreference = 'Stop'

if ($env:SKIP_LOGGING -eq 'true') {
  exit 0
}

# Read hook input from stdin.
$null = [Console]::In.ReadToEnd()

$logDir = 'logs/copilot'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

$timestamp = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
$cwd = (Get-Location).Path -replace '\\','/'

$entry = [ordered]@{
  timestamp = $timestamp
  event = 'sessionStart'
  cwd = $cwd
} | ConvertTo-Json -Compress

Add-Content -Path (Join-Path $logDir 'session.log') -Value $entry
Write-Output 'Session logged'
exit 0
