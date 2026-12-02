"""ASK and ACT. Both are plain coroutines the daemon runs as one task, so STOP is a cancel."""
import asyncio

from . import config, safety


async def run_ask(d, question: str) -> str:
    d.set_state("thinking")
    shot = await d.capture(d.capture_mode)
    return await d.backend().ask(question, shot, await d.context())


async def run_act(d, goal: str) -> str:
    await d.prepare_act()
    try:
        return await _act(d, goal)
    finally:
        await d.finish_act()   # your pointer back where it was


async def _act(d, goal):
    session = d.backend().session(goal)
    log = safety.RunLog(config.state_dir() / "runs", goal, d.cfg["keepRuns"])
    note, first, done = "", True, []
    async with asyncio.timeout(d.cfg["timeoutS"]):
        for _ in range(d.cfg["maxSteps"]):
            problem = await d.guard_problem()
            if problem:
                d.stop(problem)
                await asyncio.sleep(0)  # the cancel lands here
            d.set_state("thinking")
            shot = await d.capture()
            context = await d.context()
            action = await session.step(shot, context, note)
            if action.kind == "done":
                return _summary(action.text or "Done.", done)
            ask = safety.question(action, context, d.cfg["confirm"], first)
            if ask and not await d.confirm(ask):
                log.step(action, shot, "the user said no")
                return "You said no, so I stopped there."
            first = False
            d.set_state("acting")
            d.broadcast({"type": "step", "text": safety.describe(action), "kind": action.kind, "reason": action.reason})
            note = await d.execute(action, shot)
            log.step(action, shot, note)
            failed = note.startswith("refused") or " -> error" in note or note.endswith("said no")
            done.append(safety.describe(action) + (" (didn't work)" if failed else ""))
    return _summary(f"Stopped after {d.cfg['maxSteps']} steps without finishing.", done)


def _summary(text, steps):
    """The model's own words, then what it did, each step with why (the user sees how, not only what)."""
    if not steps:
        return text
    shown = steps if len(steps) <= 8 else steps[:3] + [f"... {len(steps) - 6} more ..."] + steps[-3:]
    return text + "\n\nWhat I did:\n" + "\n".join(f"{n}. {s}" for n, s in enumerate(shown, 1))
