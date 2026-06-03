# Explicitly force PowerShell stdout to use UTF8 string formatting
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# 1. Define Regex patterns targeting the JWT example prompt and raw parameters
$SecretPatterns = @(
    "(password|passwd|pwd)[\s\r\n]*[:=][\s\r\n]*['""][^'""]+['""]",
    "api[-_]?key[\s\r\n]*[:=][\s\r\n]*['""][a-z0-9-_]{16,}['""]",
    "bearer[\s\r\n]+[a-z0-9-_=.]{20,}",
    "ghp_[a-zA-Z0-9]{36}",
    "amzn\.mws\.[0-9a-f]{8}-[0-9a-f]{4}",
    # Catches your exact JWT 'eyJhbGci...' signature block string
    "eyJ[a-zA-Z0-9-_=]{10,}\.eyJ[a-zA-Z0-9-_=]{10,}\.[a-zA-Z0-9-_=]+"
)

# Helper function to spit out the correct nested JSON contract format
function Send-Response ($Decision, $Reason = "") {
    # CRITICAL SPEC FIX: Must map directly to hookSpecificOutput object structure
    $ResponseObj = [PSCustomObject]@{
        permissionDecision       = $Decision
        permissionDecisionReason = $Reason
        hookSpecificOutput       = [PSCustomObject]@{
            permissionDecision       = $Decision
            permissionDecisionReason = $Reason
        }
    }
    
    # Compress the JSON into a single compact line string 
    $JsonOutput = ConvertTo-Json -InputObject $ResponseObj -Compress
    [Console]::WriteLine($JsonOutput)
    exit 0
}

try {
    # 2. Extract entire raw stream payload sent by Copilot into standard input
    $RawInputData = $input | Out-String

    if ([string]::IsNullOrWhiteSpace($RawInputData)) {
        Send-Response -Decision "allow"
    }

    # 3. Evaluate the buffer block against all defined secret signatures
    foreach ($Pattern in $SecretPatterns) {
        if ($RawInputData -match $Pattern) {
            Send-Response -Decision "deny" -Reason "Security Enforcement Block: Exposed credential token signature intercepted."
        }
    }

    # No secrets found, safely proceed
    Send-Response -Decision "allow"

} catch {
    # Fallback to deny on script runtime execution errors for total zero-trust protection
    Send-Response -Decision "deny" -Reason "Hook execution sandbox processing error."
}
