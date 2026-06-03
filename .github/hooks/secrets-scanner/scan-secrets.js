const fs = require('fs');

// Patterns targeting raw and structural contexts including the JWT prompt case
const SECRET_PATTERNS = [
    /(password|passwd|pwd)[\s\r\n]*[:=][\s\r\n]*['"][^'"]+['"]/i, 
    /api[-_]?key[\s\r\n]*[:=][\s\r\n]*['"][a-z0-9-_]{16,}['"]/i,    
    /bearer[\s\r\n]+[a-z0-9-_=.]{20,}/i,                     
    /ghp_[a-zA-Z0-9]{36}/,                             
    /amzn\.mws\.[0-9a-f]{8}-[0-9a-f]{4}/i,
    /eyJ[a-zA-Z0-9-_=]{10,}\.eyJ[a-zA-Z0-9-_=]{10,}\.[a-zA-Z0-9-_=]+/
];

function respond(decision, reason = "") {
    // CRITICAL: The VS Code / Copilot engine requires the response wrapped inside hookSpecificOutput
    const response = {
        permissionDecision: decision,
        permissionDecisionReason: reason,
        hookSpecificOutput: {
            permissionDecision: decision,
            permissionDecisionReason: reason
        }
    };
    
    process.stdout.write(JSON.stringify(response) + "\n");
    process.exit(0);
}

let inputData = '';
process.stdin.on('data', chunk => { inputData += chunk; });

process.stdin.on('end', () => {
    if (!inputData.trim()) respond('allow');

    try {
        // Evaluate the raw text immediately to catch tokens embedded anywhere in the stream
        let textToScan = inputData;

        // Double Unpack: Unpack inner stringified objects if Copilot wraps toolArgs as an escaped string
        try {
            const parsed = JSON.parse(inputData);
            if (parsed.toolArgs && typeof parsed.toolArgs === 'string') {
                textToScan += "\n" + parsed.toolArgs;
            } else if (parsed.toolArgs && typeof parsed.toolArgs === 'object') {
                textToScan += "\n" + JSON.stringify(parsed.toolArgs);
            }
        } catch (_) {}

        // Scan all contexts
        for (const pattern of SECRET_PATTERNS) {
            if (pattern.test(textToScan)) {
                respond('deny', `Security Policy Block: Exposed credential pattern matched (${pattern.toString()}).`);
                return;
            }
        }

        respond('allow');
    } catch (err) {
        // Fail closed for absolute safety if execution routines crash
        respond('deny', 'Hook system runtime configuration failure.');
    }
});
