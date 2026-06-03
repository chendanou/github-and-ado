const fs = require('fs');

// 1. Define Regex patterns for common secrets (passwords, API keys, tokens)
const SECRET_PATTERNS = [
    /(password|passwd|pwd)\s*[:=]\s*['"][^'"]+['"]/i, // password="xyz"
    /api[-_]?key\s*[:=]\s*['"][a-z0-9-_]{16,}['"]/i,    // apiKey="xyz..."
    /bearer\s+[a-z0-9-_=.]{20,}/i,                     // Bearer tokens
    /ghp_[a-zA-Z0-9]{36}/,                             // GitHub Personal Access Tokens
    /amzn\.mws\.[0-9a-f]{8}-[0-9a-f]{4}/i              // Amazon AWS keys
];

try {
    // 2. Fetch the incoming payload argument sent by Copilot
    // Copilot hooks automatically pass the context as a JSON string argument
    const payloadArg = process.argv[2];
    if (!payloadArg) {
        process.exit(0); // No content to scan, allow tool execution
    }

    const payload = JSON.parse(payloadArg);
    
    // Extract the text content being processed by the tool
    // 'toolCall' contains the arguments and code blocks Copilot is trying to use
    const contentToScan = JSON.stringify(payload.toolCall || "");

    // 3. Scan the content against our Regex list
    for (const pattern of SECRET_PATTERNS) {
        if (pattern.test(contentToScan)) {
            console.error(`\n[SECURITY BLOCK] Critical secret or password pattern detected: ${pattern}`);
            console.error("Action blocked to prevent credential exposure.\n");
            
            // Exiting with a non-zero code tells Copilot to abort the tool execution immediately
            process.exit(1); 
        }
    }

    // No secrets found, exit cleanly to let Copilot proceed
    process.exit(0);

} catch (err) {
    // If parsing fails, default to safe-blocking or letting it pass based on your risk preference
    console.error("Error running secret scanner:", err.message);
    process.exit(0); 
}
