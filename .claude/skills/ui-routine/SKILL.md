---
name: ui-routine
description: The bug testing and optimizing routine for every UI element and feature of these dotfiles - one agent per area finds and fixes, a second one checks each fix. Use it for "/ui-routine", "test everything for bugs", "optimize all of it", "run the routine", or for either of them on one area or feature ("/ui-routine bugs spotlight", "/ui-routine optimize the media player").
---

# The routine

Asking for it is asking for a workflow with many agents (about 30 for everything).

1. **A copy.** The live shell reloads what it has loaded whenever a file changes, so nobody edits the live files:
   `git worktree add --detach <scratchpad>/r HEAD`. (Uncommitted work isn't in it: say so.)
2. **Measure** each shell at rest on a hidden desktop: CPU over 8 s, memory (`Pss` in `/proc/<pid>/smaps_rollup`), errors in its log.
3. **Run** `.claude/workflows/ui-routine.js` with the Workflow tool (`scriptPath`), and `args`:
   `dir` (the copy), `mode` (`bugs`, `optimize`, or `both`), and to do less: `only` (area names, listed in the file) or
   `feature` (in words). With a time limit: `deadline` and `checkBy`, in seconds since 1970.
4. **Check**, all in the copy: read the whole `git diff`; `scripts/check`; start all four shells on the hidden desktop and look
   at what changed; measure again as in 2. A change that breaks something goes back out.
5. **Land** it: only while the lock is off, each file written beside the old one and renamed over it, `shell.qml` last. Then
   commit, and push if the user asked for that. `dev` and `main` only move after their yes.
6. **Report**: what was fixed, bugs first; the numbers before and after, also when nothing got faster; what is still
   unsure; which areas weren't finished or only partly read.

A new folder of UI? Add it to `AREAS` in the workflow, so that every file stays in exactly one area.
