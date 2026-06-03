---
name: pull-request-review
description: This prompt is used to review pull request on ADO, and post the review feedback on the files in the PR by using Azure DevOps MCP server
PR_ID = 1
Review_Focus = "" 
agent: agent
---

Use the Azure DevOps MCP server to pull the details for PR_ID within Project. Review the file changes and leave feedback on each file directly on the related code block that the comments related to. Focusing primarily on:
- Review_Focus and
- Security and 
- Best practice and industry standard and instructions provided in copilot-instructions.md and .github/instructions/*.instructions.md

Ignore the "*.log" file and .gitignore files.
Post only actionable fix comments (no “OK” comments) with the prefix "Copilot-Review".
