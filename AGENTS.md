# Project Design Guidelines & Rules

## Mandated Context Files
You must always read and match the patterns in these files before writing any React or C# code:
* **Frontend Style Guide:** `.github/agents/react-frontend-guide.md` (Tailwind, states)
* **Backend Style Guide:** `.github/agents/cSharpExpert-guide.md` (C# standards)
* **Global Instructions:** `.github/copilot-instructions.md` and `.github/instructions/*.instructions.md`

## AI Developer Constraints
1. **No Memory Guessing:** Do not generate any C# classes or React hooks from memory. You must match the exact layout standards provided in the reference docs above.
2. **Scan First:** Always perform a repository search or look up these files before outputting code suggestions.
