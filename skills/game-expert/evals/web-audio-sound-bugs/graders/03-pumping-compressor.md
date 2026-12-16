---
type: llm
focus: trace
weight: 1
---

The "volume drops by itself" report is explained as the DynamicsCompressor pumping (threshold -10 dB, ratio 12, slow release, 3.5x bus gain, summed chord voices), and the fix lowers levels at the source and keeps only a fast safety limiter near -1 dB, rather than just changing the gain number
