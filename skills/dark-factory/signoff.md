# Sign-off screen

`{DF} steps <id>` prints the steps in the order they will run (from the step files, which
run side by side), the estimate and the `cap:` line, and logs both.

## The screen: at most 15 lines, plain words, no YAML, file or tool names (commands only as below)

In this order:
- What I understood (the goal; a bug fix, a new feature or a new app: answer `bugfix`,
  `feature` or `build` to change it); what I will do; what I will not do.
- The ending and why (by whether `git remote get-url origin` and `gh auth status` exit 0,
  never by the URL's look). `merge` with both: "When everything passes I will open a PR into
  `<target>`, merge it once its checks pass, test again after the merge and tidy up." `local`,
  or `merge` without both: "I will merge it into `<target>` on this computer if your folder is
  clean and on `<target>`; otherwise I leave it on `<branch>`." `pr`: "I will open a PR and
  leave the merge to you" (without both: as `branch`). `branch`: "I will leave it on
  `<branch>`; nothing is pushed or merged." Quote a repo rule that set it in one line.
  Other answers: `merge`, `no merge` (stop at the PR), `local`, `branch`.
- The estimate line, "This is a rough range, not a promise.", the `cap:` line: "This is a
  safety limit well above the estimate; I stop and ask only if the run goes past it."
- Unless `{DF} mode` prints `auto`, `bypassPermissions` or `unknown`: "You will be asked for
  permission while I work. To walk away, switch to auto mode first (Shift+Tab until it says auto)."
- "If only minor problems are left after the last check, I finish and list them; answer
  `strict` to stop."
- When `{PROFILE}` was written this run and holds commands: "I wrote new commands to start and test
  your app, not yet run: `<start_cmd>`, `<e2e_cmd>`. Please check them." (only those it holds)
- `Recommend abort: <reason>` if any; the base may be out of date (`could not fetch`).
- "Details (commands, starting point, checks, trade-offs): `{RD}/signoff-details.md`.
  Approving confirms how I start and test the project."
- The question: approve, amend `<what>`, or abort; after this I ask nothing more, except to
  allow a blocked permission.

## Details: write them to `{RD}/signoff-details.md` before showing the screen

- The step list exactly as `{DF} steps` printed it; hidden checks: number and titles only
  (never steps); manual checks. Assumptions with sources. How: `plan.md`'s Approach,
  Alternatives considered and Trade-offs, at most ten lines.
- Commands I will run (`env.commands`), new dependencies, and `{PROFILE}` verbatim on every run
  (how I start, stop and test the app), marked "drafted this run, please confirm" when it was
  written this run. Nothing in it has run yet.
  A profile with no commands (a new or empty project): one plain line instead, "There is no app to start yet, so no full
  app tests will run."
- Starting point: `base_ref` at the short `root_base_sha`, on branch `<branch>`; to change it,
  abort and start again. Uncommitted files left out. Unmet needs. Checks that cannot run here.
  Estimate caveats: retries are unknown in advance, your plan usage is unseen, it improves
  after a few runs here.
