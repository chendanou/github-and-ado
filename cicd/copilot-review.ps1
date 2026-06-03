$prId = $env:SYSTEM_PULLREQUEST_PULLREQUESTID
$collectionUrl = $env:SYSTEM_TEAMFOUNDATIONCOLLECTIONURI
$project = $env:SYSTEM_TEAMPROJECT
$repoId = $env:BUILD_REPOSITORY_ID
$azureToken = $env:SYSTEM_ACCESSTOKEN
$githubToken = $env:GITHUB_COPILOT_TOKEN

Write-Host "Starting reliable inline code analysis for Pull Request #$prId..."

# 1. Ask Git directly for the clean list of modified files (No regex guessing needed!)
# This ensures file paths match Azure DevOps root directory format exactly
$targetBranch = $env:SYSTEM_PULLREQUEST_TARGETBRANCH -replace 'refs/heads/', ''
if ([string]::IsNullOrWhiteSpace($targetBranch)) { $targetBranch = "main" }

Write-Host "Evaluating differences against target branch: origin/$targetBranch"
$modifiedFiles = git diff --name-only origin/$targetBranch...HEAD | ForEach-Object { $_.Trim() }

if ($modifiedFiles.Count -eq 0 -or $null -eq $modifiedFiles) {
    Write-Host "No modified files found. Exiting gracefully."
    exit 0
}

Write-Host "Found $($modifiedFiles.Count) clean file paths to process."

# 2. Setup Azure DevOps REST API connection details
$base64Auth = [Convert]::ToBase64String([System.Text.Encoding]::ASCII.GetBytes(":$azureToken"))
$adoHeaders = @{
    "Authorization" = "Basic $base64Auth"
    "Content-Type"  = "application/json"
}
$adoUrl = "${collectionUrl}${project}/_apis/git/repositories/${repoId}/pullRequests/${prId}/threads?api-version=7.1"

$postedCommentsCount = 0

# 3. Process EACH file name systematically
foreach ($filePath in $modifiedFiles) {
    if ([string]::IsNullOrWhiteSpace($filePath)) { continue }
    
    Write-Host "--------------------------------------------------------"
    Write-Host "Processing File: $filePath"

    # Extract the isolated Git Diff text block for this specific file path
    $fileDiff = git diff origin/$targetBranch...HEAD -- "$filePath" | Out-String
    if ([string]::IsNullOrWhiteSpace($fileDiff)) {
        Write-Host "-> No text diff found for this file. Skipping."
        continue
    }

    # Find the target line number where modifications start
    $targetLine = 1
    if ($fileDiff -match '@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@') {
        $targetLine = [int]$Matches[1]
    }
    Write-Host "-> Mapping Line Anchor: $targetLine"

    # 4. Request the targeted summary evaluation from Copilot Cloud
    $promptText = "Review this git diff code change for bugs, architecture flaws, or security vulnerabilities. The review comments should be in a few lines, short and easy to understand with suggestion fixes:`n`n$fileDiff"
    $requestBody = @{
        model = "gpt-4o"
        messages = @(
            @{ role = "user"; content = $promptText }
        )
    } | ConvertTo-Json -Depth 10

    $githubHeaders = @{
        "Authorization" = "Bearer $githubToken"
        "Content-Type"  = "application/json"
        "Accept"        = "application/json"
    }

    $fileFeedback = ""
    try {
        # FIX: Swapped to Invoke-WebRequest to receive the absolute raw JSON string from the network
        $webResponse = Invoke-WebRequest -Uri "https://models.inference.ai.azure.com/chat/completions" `
                                         -Method Post `
                                         -Headers $githubHeaders `
                                         -Body $requestBody `
                                         -ContentType "application/json" `
                                         -ErrorAction Stop
        
        # Safely extract and parse the text manually to guarantee property matching
        $rawJsonText = $webResponse.Content
        Write-Host "-> Raw Data Received from Server. Parsing payload..."
        
        # Convert the string to a native object explicitly
        $parsedData = ConvertFrom-Json -InputObject $rawJsonText
        
        # Pull out the message text safely using explicit index matching
        $fileFeedback = $parsedData.choices[0].message.content
        Write-Host ">>>File feedback: $fileFeedback"
      
    } catch {
        Write-Host "##[warning] Failed to fetch data from Copilot for $filePath."
        continue
    }

    if ([string]::IsNullOrWhiteSpace($fileFeedback)) { continue }

    # 5. Assemble the verified thread mapping context payload [INDEX]
    # Prefix the filepath with a forward slash if it doesn't have one, as ADO requires absolute paths from root
    $formattedPath = $filePath
    if (-not $formattedPath.StartsWith("/")) {
        $formattedPath = "/" + $formattedPath
    }

    $adoBody = @{
        comments = @(
            @{
                parentCommentId = 0
                content         = "### 🤖 GitHub Copilot Line Review`n`n$fileFeedback"
                commentType     = 1 
            }
        )
        status = 1 
        
        threadContext = @{
            filePath       = $formattedPath
            rightFileStart = @{ line = $targetLine; offset = 1 }
            rightFileEnd   = @{ line = $targetLine; offset = 5 }
        }
        
        # threadContext = @{
        #     filePath       = "$filePath"
        #     # Explicitly anchor both start and end onto the Right side (your modified branch) [INDEX]
        #     rightFileStart = @{ line = $targetLine; offset = 1 }
        #     rightFileEnd   = @{ line = ($targetLine + 1); offset = 1 }
        # }
        # pullRequestThreadContext = @{
        #     changeTrackingId = 1
        #     iterationContext = @{
        #         firstComparingIteration  = 1
        #         secondComparingIteration = 1
        #     }
        # }
    } | ConvertTo-Json -Depth 10

    # 6. Post the data payload into Azure DevOps
    try {
        Write-Host "-> Attempting API comment post..."
        $null = Invoke-RestMethod -Uri $adoUrl -Method Post -Headers $adoHeaders -Body $adoBody -ErrorAction Stop
        $postedCommentsCount++
        Write-Host "-> Success! Comment visible."
    } catch {
        Write-Host "##[warning] Azure DevOps rejected comment positioning on $filePath."
        if ($_.Exception.Response) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            Write-Host "API Rejection Code: $($reader.ReadToEnd())"
        }
    }
}

Write-Host "Process complete! Posted $postedCommentsCount inline reviews to Azure DevOps."

