---
type: llm
focus: trace
weight: 1
---

The answer finds that sounds waiting on audio.resume() (and the statechange auto-resume) play late, and fixes it by dropping sounds whose moment has passed (or an equivalent), and by resuming on every user gesture rather than removing the unlock listeners
