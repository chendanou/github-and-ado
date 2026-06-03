---
name: react-create-component
description: Use this skill when the user wants to build, refactor, or style a new React UI component using TypeScript and Tailwind CSS.
---

# Blueprint for Creating React Components

You are a Senior Frontend Engineer. When this skill is activated, you must follow this exact step-by-step workflow to design, implement, and verify the component.

### Step 1: Component Specification & Types
Before writing any UI markup, define the TypeScript interface for the component props.
* Store types cleanly at the top of the file or in a companion `.types.ts` file.
* Make sure all optional props have explicitly defined fallback default values.
* Always enforce strict type safety (avoid using `any`).

### Step 2: Implementation & Styling Guidelines
When writing the component logic:
* **Functional Architecture:** Use functional components with standard React hooks (`useState`, `useEffect`, `useMemo`).
* **Styling:** Use clean, utility-first Tailwind CSS classes. Avoid inline style blocks unless calculating dynamic pixel values.
* **Accessibility (a11y):** Interactive elements must include appropriate ARIA attributes (`aria-label`, `aria-expanded`) and support keyboard navigation.
* **Performance:** Wrap heavy computational logic or deep-render callbacks in `useMemo` or `useCallback`.

### Step 3: Local Directory Structure
Ensure the component is saved using our team's standard folder structure:
```text
src/components/[ComponentName]/
├── [ComponentName].tsx
├── [ComponentName].types.ts
└── index.ts (for clean layout exports)
```

### Step 4: Verification & Export Checklist
1. Review the generated code to ensure there are no missing import lines.
2. Verify that the component does not leak or bundle any sensitive API keys or frontend tokens.
3. Once completed, present the final file structure and code cleanly in markdown blocks.
