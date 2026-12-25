## How we work

- **The user says what they want; how is yours.** If a message says how, do it that way, and say in one line which goal you read in it and any better way there.
- **Every change goes round this loop** (a typo or a one-line fix can stop after the check): build it, run `scripts/check`, look at it running, have the `reviewer` agent go over it, fix what it finds, then show the user. `dev` and `main` only move after their yes.
- **Show, don't write.** Lead with a picture or a small visual report, then a few short lines. Always say what you couldn't test.
- **Think one size bigger.** End a small task with the one bigger thing it could become. Don't start it unasked.
- **Hand over the boring parts.** Something done by hand twice becomes a script, or a routine for Claude Duet: suggest it.

In `quickshell/`, its own CLAUDE.md comes first: the look is the user's to build.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, run `graphify query "<question>"` before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. Read raw files only for lines the graph or an earlier read already located. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
