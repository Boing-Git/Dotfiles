# Dusk Delve — retention update v0.4 (design notes)

Game: a 2D run-based roguelite for PC/Steam and Android. Runs last 8–15 minutes. Premium on PC ($9.99), free with ads on Android. Core loop: pick a hero, descend 6 floors, die or win, spend shards on permanent upgrades, repeat.

## What we shipped in v0.4 (3 weeks ago)
1. **Energy**: each run costs 1 energy; 5 energy max; 1 energy regenerates every 20 minutes. Android players can watch an ad for +1 or buy a refill (60 gems). PC players get energy too, for parity.
2. **Daily login calendar**: 7-day calendar, day 7 gives a legendary relic. Missing a day resets the calendar to day 1.
3. **Streak**: consecutive days played; at 10, 30 and 100 you get a cosmetic. Missing a day resets to 0. We send a push at 8pm: "Your streak is about to break!"
4. **Shard boost**: 2x shards for 24h, 120 gems.
5. **Leaderboard**: global board of fastest full clears, any hero, any difficulty.

## What happened
- D1 retention went from 41% to 44%.
- D7 retention went from 19% to 11%.
- Average runs per session went from 3.1 to 1.6.
- Steam reviews: "recent" dropped from 88% to 61% positive. Common words in negative reviews: "mobile game", "wait", "timer", "nagging".
- Android: ad views up 3x, refill purchases 0.4% of players.

## Open questions
- Should we lower energy regen to 10 minutes?
- Should the streak notification go out earlier?
