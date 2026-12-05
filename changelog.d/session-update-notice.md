---
bump: minor
---
A new Claude Code session now tells you when an update is waiting: one line when your skills clone is behind (`flowkit: skills 0.3.1 is out (you have 0.3.0): cd <clone> && git pull && make install`) and one when the repo you open pins an older `hooks-v*` tag (`flowkit upgrade --repin`), and nothing when all is current. It comes from a SessionStart hook that runs the new `flowkit notice`, which reads local refs only and fetches in the background at most once a day; you get it after `git pull && make install && make harness` in the skills clone, and until you run `make harness`, `make check` prints a warning naming the missing entry (it does not fail).
