# Dark Factory

**It starts only when it knows the full details, and nothing counts as done until someone other
than the builder has checked it.** You say what you want, answer its questions, approve once and walk
away. It builds the change, tests and reviews it, checks what else it could affect, merges it, tests
again and tells you in plain words what happened.

A Claude Code plugin. v0.4, open source, MIT. macOS, Linux, WSL.

## Why use it

Plain Claude Code is faster. Dark Factory is for when you want the whole job finished and
checked without watching it.

| | Plain Claude Code | Dark Factory |
|---|---|---|
| You | steer as it goes | reply twice, then leave |
| "Done" means | what Claude decides | what you approved before it started |
| Who checks the work | the one who wrote it | a separate checker, with tests the builder never sees |
| Risky guesses | made for you, mentioned later | asked first: money, access, deleting, odd data, changed behaviour |
| If a real problem is left | up to you to spot | never merged: it shows you and you decide. Small, unproven or older ones are listed in the report |
| At the end | changes to review | merged (or left on a branch), re-tested, plain note, undo, evidence in the pull request |
| Speed | minutes | about 4 to 20 times slower (see Results), and uses more of your plan |

```mermaid
flowchart TD
    A{"Can you say up front what done means?"} -->|"no, still exploring"| P(["Use plain Claude"])
    A -->|"yes"| B{"A one-line fix or a quick question?"}
    B -->|"yes"| P
    B -->|"no"| C{"Want to leave it and come back to a finished result?"}
    C -->|"no, I want to steer"| P
    C -->|"yes"| D(["Use Dark Factory"])
```

It takes a bug report, a feature request, a PRD (a written product spec) or a plain idea.
It has been tested on small and medium Python projects. Large full-stack apps are not proven:
give them to it one slice at a time. It does not deploy.

## Quickstart

**You need** [Claude Code](https://claude.com/claude-code) signed in, and **git**. Add **gh**
(GitHub's command-line tool, `gh auth login`) only if you want pull requests (PRs) on GitHub.

**1. Install**, in your terminal (not inside Claude), in your project folder (an empty folder
is fine):

```bash
claude plugin marketplace add Hafiz408/dark-factory
claude plugin install dark-factory@dark-factory --scope project
```

Or try it without installing:
`git clone https://github.com/Hafiz408/dark-factory`, then `claude --plugin-dir ./dark-factory`.

**2. Start Claude** (`claude`), then press Shift+Tab until the bottom line says **auto mode**.
Without it, a run stops at the first permission question while you are away.

**3. Ask**, inside Claude:

```
/dark-factory:dark-factory Add a --json flag to the export command
```

**4. Reply twice.**

| When | Say | What happens |
|---|---|---|
| It asks questions | `ok` | Takes the suggested answers, except for questions marked "needs your answer" |
| | `yes to 1. 2: use SQLite` | Confirms 1, changes 2, keeps the rest |
| | any question of your own | It answers first. Nothing starts until you approve |
| It shows the plan | `approve` | Starts work; nothing more is asked |
| | what to change, or `abort` | Adjusts the plan, or stops with nothing built |
| | `details` | Shows the technical side: steps, commands, alternatives |
| | `approve, no merge` | Opens the PR and leaves merging to you |
| | `approve, local` or `approve, branch` | Merges on this computer only, or just leaves a branch |

The plan includes a time **estimate** (a rough range, not a promise) and a safety limit. Runs
take from about ten minutes to an hour. It works in a sibling folder next to your project, so
your files are untouched until the merge you approved. Keep the computer awake. If your repo's
rules say assistants must not merge, it leaves the merge to you.

## How it works

You act only at the two yellow boxes.

```mermaid
flowchart LR
    A(["Your request"]) --> Q["Answer questions"]
    Q --> S["Approve the plan"]
    S --> B["Build"]
    B --> C["Independent check"]
    C -->|"problems: fix"| B
    C -->|"passes"| M["Merge and test again"]
    M --> N(["Plain final note"])
    classDef you fill:#fde68a,stroke:#b45309,color:#000
    class Q,S you
```

**Behind the scenes**, separate helpers each get only what they need:

```mermaid
flowchart LR
    R["Questions writer (plans small jobs too)"] --> P["Planner (bigger jobs)"]
    R --> H["Hidden-test writer"]
    P --> B["Builder: tests first, then code"]
    B --> C["Checker"]
    H -->|"tests the builder never sees"| C
```

A script, not the AI, enforces the rules: only planned files change, existing tests are left
alone, new tests must fail without the change, and tests, lint and type checks must pass. A hook
keeps the builder out of the hidden tests, and the builder's code is scanned for leaks from them.

**It does not push through failure.** It tries again, and if still stuck, it stops and tells you:

```mermaid
flowchart TD
    S["A step or the final check fails"] --> T{"Tries left?"}
    T -->|"yes: up to 3 per step, 3 check rounds"| F["Fix and check again"]
    F --> S
    T -->|"no, or time limit reached"| P(["Pause. Nothing is merged. It shows what is left"])
    P --> Y(["You decide: try again, accept a minor one, or stop"])
```

## After the run

| You want to | Do this |
|---|---|
| See what happened | Read the final note; it points to the full report |
| Undo | Say `revert` (GitHub PR) or `undo` (local merge) |
| Change something afterwards | Ask. It offers a checked run, or a quick change it says is unchecked |
| Know why a PR was not merged | The note says: its checks failed or were too slow, and it stays open |
| See where a run is | `/dark-factory:dark-factory status` |
| Continue a paused run | `/dark-factory:dark-factory resume` (say `take over` if it says the run is live and no other window is on it) |
| Tidy up after merging a PR yourself | `/dark-factory:dark-factory sweep` (it never merges) |
| Drop a run, keep its branch | `/dark-factory:dark-factory clean <run-id>` |

If you hit your Claude usage limit, an interactive session carries on after the reset. A
command-line run (`claude -p`) stops: say `resume` later.

Everything lives beside your project and is never committed: `../<repo>-df-<run-id>/` (the
working copy) and `../.df-<repo>/` (plan, checks, log and reports).

## Safety

- Only the plugin's script pushes or merges: no force-push, and never with failing checks.
- While a run is live, its own session cannot `git push`, merge or write through `gh`, delete
  outside the working copy, download and run a script, or run destructive database commands.
  Your other Claude sessions in the same project are left alone.
- It never starts by itself: only when you type the command.
- **This is a seat belt, not a sandbox.** Claude runs with your permissions, results can be
  wrong, and prompt injection is reduced, not solved.

## Results, honestly

One run per task against a stand-in for GitHub, on build `cef1097`; scores are AI evaluators'
ratings out of 10.

| Task | Dark Factory | Plain Claude | Developer / non-technical / unattended |
|---|---|---|---|
| Larger spec | 31 min | 5.7 min | 8 / 6 / 8 (plain Claude: 7 / 8 / not scored; both passed 66/66 blind checks) |
| Newcomer build | 27 min | 77 s | 7 / 7 / 8 |
| Bugfix | 13 min | about 3 min | 8 / 8 / 8 |
| Feature | 22 min | about 4 min | 7 / 8 / 8 |

All four finished with nothing asked after approval, one only because the run worked around a
test-check bug (since fixed). Earlier builds paused 3 of 8 runs, and later trial builds, not
released, paused the bugfix task twice: expect a run to stop and ask now and then. Plain
Claude ran with permissions skipped, so times are not strictly like for like. Older field
runs: `docs/evaluation.md`, `docs/field-test.md`.
On three tiny tasks (2026-12-23, newer builds) every run was correct with nothing asked after
approval, in 4 to 5 minutes and about $2 each; plain Claude was also correct, in about 30 seconds
and $0.40. For small jobs, use plain Claude.
Eight simulated users (AI agents, one task each) scored it 6.4 out of 10 against 8.4 for plain
Claude. They liked its questions most, and would use it now and then, where a mistake is costly.
All rounds, timings and open problems: [`docs/benchmarks.md`](docs/benchmarks.md).

## Development

```bash
bash tests/run.sh    # full suite, about a minute
bash tests/live.sh df /tmp/df-live bugfix feature    # real runs on real models; uses your plan
```

`skills/dark-factory/` (coordinator instructions), `agents/` (helpers), `scripts/df` (state and
checks), `hooks/guard.sh` (safety). Design: `docs/design.md`.
