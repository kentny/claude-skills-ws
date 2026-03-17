# Claude Code: Custom Commands vs Skills Demo

> **[日本語版 / Japanese](README-jp.md)**

A demo comparing **Custom Commands** (legacy) and **Skills** (new) in Claude Code by implementing the same "code health check" feature using both approaches.

> **Official docs**: https://code.claude.com/docs/skills

## Background

Claude Code has two mechanisms for extending Claude's behavior:

- **Custom Commands** (`.claude/commands/*.md`): The legacy approach. A single Markdown file containing a prompt template.
- **Skills** (`.claude/skills/<name>/SKILL.md`): The new approach. A directory structure with scripts, references, auto-triggering, and more.

Custom Commands continue to work, but Skills provide a superset of functionality. This demo **implements the same feature using both approaches** so you can experience the differences firsthand.

## Directory Structure

```
.claude/
├── commands/
│   └── code-health.md              # Custom Command version (single file)
│
└── skills/
    └── code-health/
        ├── SKILL.md                 # Skill version (main definition)
        ├── scripts/
        │   └── analyze.sh          # Metrics collection script
        └── references/
            └── thresholds.md       # Quality thresholds & scoring guide
```

## Custom Command vs Skill Feature Comparison

| Aspect | Custom Command | Skill |
|--------|---------------|-------|
| **File structure** | Single `.md` file | Directory + multiple files |
| **Auto-triggering** | Not possible (manual `/` invocation only) | Keyword matching via `description` for automatic triggering |
| **Bundled scripts** | Not possible (Claude generates commands each time) | Bundled in `scripts/`, executed with deterministic logic |
| **References** | Must embed everything in the prompt body | Separated into `references/`, loaded only when needed (= token savings) |
| **Dynamic context** | `$ARGUMENTS` only | `` !`command` `` injects shell output at runtime |
| **Frontmatter** | Basic `description` only | `allowed-tools`, `model`, `context: fork`, etc. (details below) |
| **Sub-agent execution** | Not possible | `context: fork` runs in isolation without polluting the conversation |
| **Context efficiency** | Full prompt loaded every time | 3-stage progressive disclosure (details below) |

### Key Skill Frontmatter Fields

You can control Skill behavior by writing YAML frontmatter at the top of SKILL.md.

```yaml
---
name: code-health
description: Analyze code quality and generate reports. Triggers on "code quality", "code health".
allowed-tools:
  - Bash
  - Read
  - Glob
model: sonnet
context: fork
disable-model-invocation: true
---
```

| Field | Description | Example |
|-------|-------------|---------|
| `description` | Skill description. Claude uses this text to decide whether to auto-trigger. Including keywords improves match accuracy | `Analyze code quality. Triggers on "code quality", "code health"` |
| `allowed-tools` | Whitelist of tools Claude can use without permission during Skill execution. Prevents access to unnecessary tools | `Bash`, `Read`, `Glob` |
| `model` | Model to use for Skill execution. Use `haiku` for lightweight tasks to reduce cost, `opus` for heavy analysis | `sonnet`, `haiku`, `opus` |
| `context` | Set to `fork` to run in a separate sub-agent, isolated from the main conversation context | `fork` |
| `disable-model-invocation` | Set to `true` to prevent Claude from auto-triggering. Only manual `/name` invocation allowed. For workflows with side effects (deployments, etc.) | `true` |
| `user-invocable` | Set to `false` to hide from the `/` menu. For background knowledge that users don't need to invoke directly | `false` |

Custom Commands support `description`, but cannot control the execution environment like the fields above.

### Context Efficiency: 3-Stage Progressive Disclosure

Skills load information progressively to minimize context window consumption.

```
Stage 1: description only (a few dozen characters)
         → Claude decides "Should I use this Skill?"

Stage 2: SKILL.md is loaded (workflow overview)
         → Only when the Skill is invoked

Stage 3: scripts/ executed, references/ consulted
         → Only when needed at each step
```

With Custom Commands, the full prompt is expanded every time, so including quality criteria and format definitions increasingly consumes context.

## Demo Steps

### 1. Run the Custom Command

```
/code-health-command src/
```

A single prompt template is expanded. The analysis logic is generated from scratch by Claude each time, so results may vary between runs.

### 2. Trigger the Skill with natural language

```
Check the code quality of this project
```

The Skill auto-triggers by matching keywords in the SKILL.md `description` (e.g., "code quality", "code health"). Custom Commands cannot auto-trigger like this.

### 3. Run the Skill with a slash command

```
/code-health src/
```

`scripts/analyze.sh` runs to collect quantitative data in JSON format, and a scored report is generated based on the criteria in `references/thresholds.md`.

## Example analyze.sh Output

```json
{
  "file_count": 42,
  "total_lines": 3850,
  "large_files": [
    {"file": "src/app.ts", "lines": 920}
  ],
  "long_functions": [
    {"file": "src/utils.ts", "line": 45, "length": 62, "name": "processData"}
  ],
  "todos": [
    {"file": "src/api.ts", "line": 12, "content": "// TODO: Add error handling"}
  ],
  "console_logs": [
    {"file": "src/debug.ts", "line": 8, "content": "  console.log(\"debug:\", data)"}
  ]
}
```

## Scoring Criteria

Deduction-based scoring from 100 points (details in `references/thresholds.md`):

| Category | Deduction | Rationale |
|----------|-----------|-----------|
| Files over 800 lines | -5 pts/each | Oversized files reduce readability and maintainability |
| Functions over 50 lines | -3 pts/each | Long functions are hard to understand and test |
| TODO/FIXME/HACK | -1 pt/each | Accumulated technical debt |
| Remaining console.log | -2 pts/each | Leftover debug code |

| Score | Rating |
|-------|--------|
| 80-100 | Healthy |
| 60-79 | Needs improvement |
| 0-59 | Action required |

## References

- [Official docs: Extending Claude with Skills](https://code.claude.com/docs/skills)
- [Agent Skills Open Standard](https://agentskills.io)
