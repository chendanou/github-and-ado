# Secrets Scanner Hook (PowerShell)
# Scans modified files for potential leaked secrets.

$ErrorActionPreference = 'Stop'

function Write-ScanLog {
    param(
        [string]$LogFile,
        [hashtable]$Payload
    )

    $json = $Payload | ConvertTo-Json -Compress -Depth 6
    Add-Content -Path $LogFile -Value $json
}

function Test-TextFile {
    param([string]$Path)

    $ext = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
    $textExts = @(
        '.md','.txt','.json','.yaml','.yml','.xml','.toml','.ini','.cfg','.conf',
        '.sh','.bash','.zsh','.ps1','.bat','.cmd',
        '.py','.rb','.js','.ts','.jsx','.tsx','.go','.rs','.java','.kt','.cs','.cpp','.c','.h',
        '.php','.swift','.scala','.r','.lua','.pl','.ex','.exs','.hs','.ml',
        '.html','.css','.scss','.less','.svg','.sql','.graphql','.proto','.env','.properties'
    )

    if ($textExts -contains $ext) {
        return $true
    }

    $name = [System.IO.Path]::GetFileName($Path)
    return $name -like 'Dockerfile*' -or $name -like 'Makefile*' -or $name -eq 'Vagrantfile' -or $name -eq 'Gemfile' -or $name -eq 'Rakefile'
}

function Test-SkipPath {
    param([string]$Path)

    $normalized = $Path.Replace('\\', '/')
    if (
        $normalized -like '*/bin/*' -or
        $normalized -like '*/obj/*' -or
        $normalized -like '*/node_modules/*' -or
        $normalized -like '.git/*' -or
        $normalized -like 'logs/*' -or
        $normalized -like '.github/hooks/logs/*'
    ) {
        return $true
    }

    return $false
}

function Test-Allowlisted {
    param(
        [string]$Match,
        [string[]]$AllowList
    )

    foreach ($item in $AllowList) {
        $trimmed = $item.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }
        if ($Match.Contains($trimmed)) { return $true }
    }

    return $false
}

if ($env:SKIP_SECRETS_SCAN -eq 'true') {
    Write-Host 'Secrets scan skipped (SKIP_SECRETS_SCAN=true)'
    exit 0
}

try {
    & git rev-parse --is-inside-work-tree *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Not in a git repository, skipping secrets scan'
        exit 0
    }
} catch {
    Write-Host 'git is not available, skipping secrets scan'
    exit 0
}

$mode = if ([string]::IsNullOrWhiteSpace($env:SCAN_MODE)) { 'warn' } else { $env:SCAN_MODE }
$scope = if ([string]::IsNullOrWhiteSpace($env:SCAN_SCOPE)) { 'diff' } else { $env:SCAN_SCOPE }
$logDir = if ([string]::IsNullOrWhiteSpace($env:SECRETS_LOG_DIR)) { 'logs/copilot/secrets' } else { $env:SECRETS_LOG_DIR }
$timestamp = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')

New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir 'scan.log'

$allowList = @()
if (-not [string]::IsNullOrWhiteSpace($env:SECRETS_ALLOWLIST)) {
    $allowList = $env:SECRETS_ALLOWLIST -split ','
}

$patterns = @(
    @{ Name = 'AWS_ACCESS_KEY'; Severity = 'critical'; Regex = 'AKIA[0-9A-Z]{16}' },
    @{ Name = 'GITHUB_PAT'; Severity = 'critical'; Regex = 'ghp_[0-9A-Za-z]{36}' },
    @{ Name = 'PRIVATE_KEY'; Severity = 'critical'; Regex = '-----BEGIN (RSA |EC |OPENSSH |DSA |PGP )?PRIVATE KEY-----' },
    @{ Name = 'GENERIC_SECRET'; Severity = 'high'; Regex = '(secret|token|password|passwd|pwd|api[_-]?key|apikey|access[_-]?key|auth[_-]?token|client[_-]?secret)\s*[:=]\s*[''\"]?[A-Za-z0-9_/+=~.-]{8,}' },
    @{ Name = 'CONNECTION_STRING'; Severity = 'high'; Regex = '(mongodb(\+srv)?|postgres(ql)?|mysql|redis|amqp|mssql)://[^\s''\"]{10,}' },
    @{ Name = 'BEARER_TOKEN'; Severity = 'medium'; Regex = '[Bb]earer\s+[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}' },
    @{ Name = 'JWT_TOKEN'; Severity = 'medium'; Regex = 'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}' },
    @{ Name = 'INTERNAL_IP_PORT'; Severity = 'medium'; Regex = '(10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]{1,3}\.[0-9]{1,3}|192\.168\.[0-9]{1,3}\.[0-9]{1,3}):[0-9]{2,5}' }
)

$files = New-Object System.Collections.Generic.List[string]

if ($scope -eq 'staged') {
    $staged = & git diff --cached --name-only --diff-filter=ACMR 2>$null
    foreach ($f in $staged) {
        if (-not [string]::IsNullOrWhiteSpace($f)) { $files.Add($f) }
    }
} else {
    $diff = & git diff --name-only --diff-filter=ACMR HEAD 2>$null
    if ($LASTEXITCODE -ne 0) {
        $diff = & git diff --name-only --diff-filter=ACMR 2>$null
    }
    foreach ($f in $diff) {
        if (-not [string]::IsNullOrWhiteSpace($f)) { $files.Add($f) }
    }

    $untracked = & git ls-files --others --exclude-standard 2>$null
    foreach ($f in $untracked) {
        if (-not [string]::IsNullOrWhiteSpace($f)) { $files.Add($f) }
    }
}

$files = $files | Select-Object -Unique

if ($files.Count -eq 0) {
    Write-Host 'No modified files to scan'
    Write-ScanLog -LogFile $logFile -Payload @{
        timestamp = $timestamp
        event = 'scan_complete'
        mode = $mode
        scope = $scope
        status = 'clean'
        files_scanned = 0
    }
    exit 0
}

Write-Host "Scanning $($files.Count) modified file(s) for secrets..."

$findings = New-Object System.Collections.Generic.List[hashtable]
$placeholderRegex = '(example|placeholder|your[_-]|xxx|changeme|TODO|FIXME|replace[_-]?me|dummy|fake|test[_-]?key|sample)'

foreach ($file in $files) {
    if (Test-SkipPath -Path $file) { continue }
    if (-not (Test-Path -LiteralPath $file)) { continue }
    if (-not (Test-TextFile -Path $file)) { continue }

    $name = [System.IO.Path]::GetFileName($file)
    if ($name -match '(^|\.)lock$|^package-lock\.json$|^yarn\.lock$|^pnpm-lock\.yaml$|^Cargo\.lock$|^go\.sum$|\.sum$') {
        continue
    }

    $lineNumber = 0
    Get-Content -LiteralPath $file | ForEach-Object {
        $lineNumber += 1
        $line = $_

        foreach ($pattern in $patterns) {
            $regex = [regex]::new($pattern.Regex)
            $match = $regex.Match($line)
            if (-not $match.Success) { continue }

            $matchedText = $match.Value
            if ([string]::IsNullOrWhiteSpace($matchedText)) { continue }
            if ($matchedText -match $placeholderRegex) { continue }
            if ((Test-Allowlisted -Match $matchedText -AllowList $allowList)) { continue }

            $redacted = if ($matchedText.Length -le 12) {
                '[REDACTED]'
            } else {
                '{0}...{1}' -f $matchedText.Substring(0, 4), $matchedText.Substring($matchedText.Length - 4)
            }

            $findings.Add(@{
                file = $file
                line = $lineNumber
                pattern = $pattern.Name
                severity = $pattern.Severity
                match = $redacted
            })
        }
    }
}

if ($findings.Count -gt 0) {
    Write-Host ''
    Write-Host "Found $($findings.Count) potential secret(s):"
    foreach ($f in $findings) {
        Write-Host ("  {0}:{1} [{2}] {3}" -f $f.file, $f.line, $f.pattern, $f.severity)
    }

    Write-ScanLog -LogFile $logFile -Payload @{
        timestamp = $timestamp
        event = 'secrets_found'
        mode = $mode
        scope = $scope
        files_scanned = $files.Count
        finding_count = $findings.Count
        findings = $findings
    }

    if ($mode -eq 'block') {
        Write-Host 'Session blocked: resolve findings before proceeding.'
        exit 1
    }

    Write-Host 'Findings logged (warn mode).'
    exit 0
}

Write-Host "No secrets detected in $($files.Count) scanned file(s)"
Write-ScanLog -LogFile $logFile -Payload @{
    timestamp = $timestamp
    event = 'scan_complete'
    mode = $mode
    scope = $scope
    status = 'clean'
    files_scanned = $files.Count
}

exit 0
