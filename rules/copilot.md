# GitHub Copilot Delegation

`copilot-ask` is a local CLI that calls a GitHub Copilot model mid-task. Use
it autonomously — no permission prompt needed. It burns Copilot quota, not
Anthropic Max quota, so it's free-to-you for mid-task consults.

## When to use it

- You want a second opinion on a tricky design decision before writing code
- You're stuck on a bug and want a fresh take from a different model family
- You want to fan out review of a large file to a cheaper/faster model
- You want to offload a self-contained subtask (summarize a log, extract
  facts from a doc, draft boilerplate) without spending main-session context

Don't use it for trivia you already know, or when a direct tool call
(Read/Grep/Edit) is the right move. It's a delegation tool, not a search.

## Models (all verified working)

| Model                   | Use for                                         |
|-------------------------|-------------------------------------------------|
| `claude-opus-4.6`       | deepest reasoning, planning, architecture       |
| `claude-sonnet-4.6`     | balanced coding — default second-opinion        |
| `gpt-5.4`               | OpenAI flagship — contrarian perspective        |
| `gpt-5.4-mini`          | fast/cheap OpenAI — quick scans                 |
| `gpt-5.3-codex`         | coding specialist — refactor review             |
| `gpt-5.2-codex`         | coding specialist backup                        |
| `grok-code-fast-1`      | xAI fast reviewer — distinct training corpus    |
| `goldeneye-free-auto`   | free pool — use for throwaway/cheap delegation  |

`copilot-models` lists them from the CLI. `copilot-stats` summarizes usage.

## Usage

```bash
copilot-ask -m claude-opus-4.6 "plan the migration from X to Y given these constraints: ..."
copilot-ask -m gpt-5.4 -f src/foo.rs "review this file for races"
git diff | copilot-ask -m gpt-5.3-codex "spot bugs in this diff"
cat error.log | copilot-ask -m claude-sonnet-4.6 "what's failing and why"
```

Flags: `-m MODEL` · `-f FILE` · `-s SYSTEM_PROMPT` · `-r` (no default system) · `-t N` (max tokens).

## Fallback when Anthropic hits rate limits

`claude-cop` launches a full Claude Code session pointed at Copilot's API
(Claude Sonnet 4.6). `claude-cop-opus` same thing with Opus 4.6. Use these
instead of waiting out a rate limit — they bill against Copilot Pro instead
of Anthropic Max.

## Rules

- Don't paste secrets or production credentials into `copilot-ask` prompts.
- Don't use `copilot-ask` for an answer you can verify faster by reading the
  code yourself.
- When a consult disagrees with your plan, say so to the user — don't
  silently change course based on another model's opinion.
