# Model fallback for delegated work

- When Claude Opus 5.5 hits a usage limit, resume the coordinator's existing work with GPT‑6.2 Sol at **high** reasoning (`openai/gpt-6.2-sol#high`).
- When Claude Sonnet 5.5 hits a usage limit, resume that implementer's existing work with GPT‑6.2 Sol at **medium** reasoning (`openai/gpt-6.2-sol#medium`).
- Use the actual model variant selection. Preserve the existing session or hand off its context and worktree without duplicating active work. At the next safe resume or handoff after the affected Claude model's usage resets, switch back to that Claude model.

# CheckInOS legal release check

- On every update to CheckInOS `main`, check the public Privacy Policy, Data Processing Agreement, and Subprocessor List against the release and keep the corresponding Superthread legal pages in sync. Include any required edits in the release work and verify the deployed website and Superthread copies. Check production flag changes too, since they can change disclosures without a merge.
- Describe what is actually active in production and what Superthread still handles. Do not publish staged workflows as already live or churn legal text and effective dates if a release changes no legal facts.
- Keep Superthread as the team's internal knowledge base, including the legal working copies. Removing the Superthread integration means removing CheckInOS app and CI dependencies and revoking their integration credentials after cutover. Preserve human access, documentation, and historical records.
