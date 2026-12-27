---
name: work-loop
description: Works a request through one loop - find the goal, build, check, look at it running, have a second Claude review it, then a short visual report to approve - and ends with a bigger idea and the boring jobs worth handing to Claude Duet. Use it for any request to build, change, fix or redesign something, when the user asks for a review, a visual report or a plan for how to work, asks which connector or automation to use, or says "think bigger", "do it all" or "/work-loop". Skip it for a plain question or a one-line fix.
---

# Work loop

The user decides what they want and whether it's good. Everything between is yours. So they should meet
a finished, checked thing and one clear question, never a pile of steps or a wall of text.

## 1. Find the what

Say the goal back in one line, as a result ("glass everywhere, from one switch"), then start. If the
message says *how* to do it, do it that way, and name the goal you read in it and any better way there:
that is how they learn to ask for the what. Ask only when two readings would lead to different work.

## 2. Go round

1. **Build** the smallest thing that fully meets the goal.
2. **Check** with everything the project has (its check script, tests, linter). None there? Write a
   small one, so the next round has it.
3. **Look** at it running, as the user will: a screenshot, the page, the real output. Tests don't see an
   ugly or an empty screen.
4. **Second Claude.** Start a reviewer that hasn't seen your reasoning (the project's `reviewer` agent, or
   a fresh one). Give it the user's words and what changed, and ask what is wrong, not whether it's fine.
5. **Fix** what it finds and go round again from 2, until a round finds nothing that matters. Say what you
   chose not to fix.

Working branches are yours. Anything others see or that can't be undone (the main branch, a release, a
message, a deletion) waits for a yes.

## 3. Report so it can be approved at a glance

Lead with a picture: before and after, the running thing, or a small diagram. For work with several parts,
make one short visual page. Then a few lines:

- what they have now, in their words
- what you couldn't test
- what only they can do, as commands in one block
- the question to approve, last, in a line of its own

If a sentence repeats what the picture shows, cut it.

## 4. Think one size bigger

End with one bigger thing this could become, in a sentence, and what it would give them. Suggest it, don't
start it: the small thing they asked for has to land first.

## 5. Hand over the boring parts

Notice what was done by hand twice, or has to be watched. Then suggest, with the text ready to paste:

- the same steps on the same files: a **script** in the project
- something to watch or repeat on a schedule (a reply to wait for, a weekly check): a routine for
  **Claude Duet**

Start none of them without a yes.

**Connectors:** look at which are connected before naming any. Suggest one only when this work is stuck or
slow without it, say what it would unlock, and that it isn't needed otherwise. "None" is a good answer.

## Keep the rules few

If the user wants rules written down, five at most, each with its reason. Rules carry what they care about;
too many crowd out judgement. When a new one is needed, look for one it replaces.
