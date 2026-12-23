# Benchmarks and progress

The reference to compare future enhancements against. Last updated 2026-11-30.
Older studies: `evaluation.md` (ten real codebases), `field-test.md`, `battle-test.md`.

**Reference to beat:** build `cef1097` (v0.3): **91 points** across the 12 scores below
(average 7.6) and **93 minutes** for the four tasks.

## How these were measured

- Four tasks, **one run each** per round:
  - **Newcomer:** an empty folder; build a command-line Markdown link checker.
  - **Feature:** add a task completion summary (web and command line) to an existing Python project.
  - **Bugfix:** `tomlkit` issue #632.
  - **Larger spec:** a household bills tracker from a 12-requirement PRD, graded by 66 blind
    acceptance checks.
- Claude Code on Opus, auto mode, advisor off, a stand-in for GitHub over a local bare
  remote. A script answered `ok` to the questions and `approve` at sign-off.
- Each run was scored by a fresh AI evaluator, out of 10, for developer usefulness,
  non-technical usefulness and unattended completion. Not human ratings. Evaluator prompts
  differed between runs up to round 2 and were one fixed text in round 3.
- **Noise:** with one run per task, differences of about 1 point or 10 minutes mean little.

## Scores (developer / non-technical / unattended)

| Task | v0.3 `cef1097` | Round 1 | Round 2 | Round 3 | Plain Claude |
|---|---|---|---|---|---|
| Newcomer | 7 / 7 / 8 | 8 / 7 / 9 | 7 / 7 / 9 | 7 / 7 / 9 | not scored |
| Feature | 7 / 8 / 8 | 8 / 6 / 9 | 9 / 7 / 9 | 8 / 7 / 9 | not scored |
| Bugfix | 8 / 8 / 8 | 8 / 8 / 8 | 6 / 4 / 3 (paused) | paused, not scored | not scored |
| Larger spec | 8 / 6 / 8 | 8 / 6 / 7 | not run | not run | developer 7, non-technical 8 |

Onboarding (newcomer only): 7, 8, 8, 7.
Before v0.3, v0.2 scored 3 to 4 out of 10.

## Time: total minutes (minutes before approval)

| Task | v0.3 | Round 1 | Round 2 | Round 3 | Plain Claude |
|---|---|---|---|---|---|
| Newcomer | 27 (6.2) | 28 (6.6) | 37 (4.5) | 31 (4.8) | 1.3 |
| Feature | 22 (7.2) | 19 (10.6) | 12 (4.5) | 24 (15.6, slow dependency install) | about 4 |
| Bugfix | 13 (7.2) | 23 (7.7) | 31 (4.8), paused | 35 (12.8), paused | about 3 |
| Larger spec | 31 (7.7) | 60 (7.4) | not run | not run | 5.7 |

## Check rounds (the largest driver of run time; maximum 3)

| Task | v0.3 | Round 1 | Round 2 | Round 3 |
|---|---|---|---|---|
| Newcomer | 3 | 3 | 3 | 3 |
| Feature | 1 | 2 | 1 | 1 |
| Bugfix | 1 | 3 | 3 | 3 |
| Larger spec | 2 | 2 | not run | not run |

## Correctness

- Larger spec: 66 / 66 blind checks on v0.3, round 1 and plain Claude.
- Bugfix: the held-out upstream-style test passed on v0.3, round 1 and round 3.

## Builds

| Round | Builds measured | In `v2`? |
|---|---|---|
| v0.3 | `cef1097` | yes (safety fixes added afterwards, not re-measured) |
| 1 | newcomer `974a49d`, bugfix `2f7007e`, feature and spec `221b9bc` | only `221b9bc`'s test-check fix |
| 2 | newcomer `79ae17c`, feature and bugfix `a0b98c9` | only the folder update |
| 3 | `04db220` | no |

Round builds live on branch `feat/v0.3.1-round1`.

## What each round changed, and what happened

| Round | Changes | Result |
|---|---|---|
| 1 | Shorter sign-off and final note; fewer questions; planner skipped on small work; realistic tests; beginner README for built tools | +1 point, 40% slower: the testing rule made built test suites slow. Feature first paused on a test-check bug (fixed) |
| 2 | Plain-language templates; folder updated after merge; slow-test rule fixed; hidden checks written after approval on small work | Feature much better and faster, wait before approval down. Bugfix paused (unbounded scope). A fix step could loosen a test |
| 3 | Fix steps cannot remove or disable tests; bounded bugfix scope; "try it" command run first | Newcomer and feature non-technical still 7; bugfix paused again |

**Result: no round beat v0.3.** Two fixes were merged: the test check with editable installs,
and updating the user's folder after a GitHub merge. All four finished unaided only on v0.3
(one by working around the test-check bug) and on round 1 after that fix.

## 2026-12-23: trust fixes, small live runs

Three tiny fixtures (`tests/live.sh`), local merge, no GitHub. Not comparable with the four tasks
above, and too small to show whether the process pays for itself. Pass means `expect.sh`.

| Build | Bugfix, suite already red | Feature | New app |
|---|---|---|---|
| `8fe442a` | pass, 256 s | pass, 267 s | not run |
| `6078c98` | pass, 291 s, $2.19 | pass, 258 s, $1.91 | pass, 275 s, $2.09 |
| `ca1c1c4` | pass, 306 s, $2.26 | pass, 276 s, $1.94 | pass, 275 s, $1.94 |
| Plain Claude | pass, 30 s, $0.43 | pass, 33 s, $0.41 | works, 17 s, $0.36 (its test is a script `unittest` does not find) |

- Every finished run needed only `ok` and `approve`. Costs are what the CLI reported on the last turn.
- In most runs the planner tried to list the run folder, hidden checks included. The guard now stops
  it; before, only the prompt did.
- `6078c98` wrongly blocked two builders (a glob in the working copy, a report written with a
  here-document). Fixed in `ca1c1c4`. `ccf4996` tightened the guard again: checked by replaying 724
  recorded tool calls (only the planner's listings were blocked), not by new live runs.
- The hidden-check barrier stops an agent that looks, not one that hides what it does. Storing the
  hidden checks outside the run folder until the check stage would be the real fix.

## Open problems (start here next time)

- Non-technical score target of 8 not reached: "try it" commands that need uninstalled tools,
  jargon on the sign-off screen, known problems shipped in README examples.
- Bugfix can fail to converge in 3 check rounds.
- Time: check and fix rounds dominate. Untried: shorter re-checks, fewer steps for new apps.
- A computer that sleeps during a helper run counts that time against the time cap.
- Not tested: real GitHub with CI and branch protection, `take over` on resume, continuing
  after a usage limit in an interactive session, large full-stack apps.
- Lesson: large batches of prompt changes each introduced a new failure. Change one thing,
  then measure.

## Adding a new result

Run the same four tasks on one pinned build, score with one fixed evaluator prompt, and add a
column to each table above with the build's commit. Count it as better only if the total score
rises by at least 4 points or total time falls by at least 20%, with all four finishing unaided.
