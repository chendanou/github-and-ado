# Directly force-write a text file to your project root to see if the engine runs
"Hook triggered at $(Get-Date)" | Out-File -FilePath ".\HOOK_TEST_WAS_HERE.txt" -Append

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
$level = if ([string]::IsNullOrWhiteSpace($env:LOG_LEVEL)) { 'INFO' } else { $env:LOG_LEVEL }

$entry = [ordered]@{
  timestamp = $timestamp
  event = 'userPromptSubmitted'
  level = $level
} | ConvertTo-Json -Compress

Add-Content -Path (Join-Path $logDir 'prompts.log') -Value $entry
exit 0
