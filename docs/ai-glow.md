# The AI glow

How the light that means "the AI" looks and moves, in every shell and app (`shared/AiGlow.qml`,
`shared/shaders/aiglow.frag`). After Google's rules for Gemini, in
[Illustrating the Gemini App](https://design.google/library/gemini-ai-visual-design), made ours.

| Google's rule | Here |
|---|---|
| Gradients have "sharp, almost opaque leading edges that diffuse at the tail" | both the light round the box and the ripples in it |
| A shape concentrates energy "into a sharp point before allowing it to blossom outwards" | each ripple starts at a point at the box's left end and widens to the right |
| "Each animation has a defined start and end point" | a ripple is born and is gone at the far end; the light does whole laps and goes out with the answer |
| "Anticipation, then release" | everything gathers slowly, goes, and settles; nothing runs at one speed |
| "Inner activity within the motion conveys thinking" | dots flow inside the box while it thinks, and only then |
| Rounded, soft, "in-between fuzzy" | round dots that swell and fade, no hard cuts, fronts that bend |
| Gradients guide the eye | it's on the thing the AI works in, nowhere else |

Ours: the ripples are made of **dots**, which flow and never sit in a grid, and the colours are the
**theme's Material roles** (primary, tertiary, secondary). Google's four are a choice in Settings →
All shells → AI glow, next to Off. The words come first: it's quieter at the left, where they are, and
fainter still in a card full of text (`strength`). Reduce motion: it lights and fades in place.

Where it is: Droplet's AI bar, Dial-E's curved Ask bar (`arc` bends the light round it), Puffy's search bar in `/ask`, the Ask rows of Guide and NixOS Manager, Wallpaper Maker's field and
picture, and the screen AI's steps and prompt (Free Hand has its own copy). An app's answer is an
`AiAnswer` card (`shared/settings/AiAnswer.qml`): it lights once as it comes, and keeps the AI's sign.
