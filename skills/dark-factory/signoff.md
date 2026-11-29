# Sign-off screen

`{DF} steps <id>` prints the steps in the order they will run (from the step files, which
run side by side), the estimate and the `cap:` line, and logs both.

## The screen: fill in this template, at most 14 lines, plain words, no YAML

Fill each `<...>` in everyday words; drop a `[if ...]` line that does not apply. Never put on
it a command, a placeholder, a file name other than the details path, or the words PR,
agents, cap, branch, base, merge checks, e2e, scenario, step file.

```
**Here is my plan. Please approve it.**
What I understood: <the goal, one sentence>. This is <a new app | a new feature | a bug fix> (say `build`, `feature` or `bugfix` if not).
What I'll do: <what you will be able to do, in your words>, with tests for each part.
What I won't do: <what is left out; name the nearest cases the spec leaves out, in plain words>.
When it's done: <the ending sentence below>[ <a repo rule that set it, quoted in one line>].
How long: about <range from the estimate line> minutes. This is a rough range, not a promise. I stop and ask only if it goes past <cap minutes> minutes or <cap agents> helpers (a safety limit well above the estimate).
[if `{DF} mode` is not `auto`, `bypassPermissions` or `unknown`] You will be asked for permission while I work. To walk away, switch to auto mode first (Shift+Tab until it says auto).
If only minor problems are left at the end, I finish and list them; answer `strict` to stop instead.
[if `{PROFILE}` was written this run and holds commands] I wrote new commands to start and test your app; they are listed in the details file. Approving lets me run them.
[if any] I recommend stopping: <reason>. [if `could not fetch`] Your project's online version could not be read, so mine may be out of date.
All the details (commands, starting point, checks, other endings): <{RD}/signoff-details.md>
Reply `approve`, `amend <what to change>` or `abort`. After this I won't ask anything else unless a permission is blocked.
```

The ending sentence, chosen by whether `git remote get-url origin` and `gh auth status` exit
0 (never by the URL's look), with `<target>` the branch name. Quote a repo rule that set it.
`Recommend abort: <reason>` from a role is the "I recommend stopping" line:
- `merge` with both: "When everything passes I'll put the change on a review page on GitHub,
  add it to your project's main version (`<target>`) once its automatic checks pass, test it
  again there, update your folder if it has no unsaved changes, and tidy up."
- `local`, or `merge` without both: "When everything passes I'll add it to your project's main
  version (`<target>`) on this computer if your folder has no unsaved changes and is on it;
  otherwise I leave it in a separate copy for you."
- `pr` (without both: as `branch`): "I'll put the change on a review page on GitHub and leave
  adding it to `<target>` to you."
- `branch`: "I'll leave it in a separate copy; nothing is sent anywhere or added to `<target>`."

Worked example (a feature, merge with both, not in auto mode):

```
**Here is my plan. Please approve it.**
What I understood: you want a summary of how many tasks you finished over a date range. This is a new feature (say `build` or `bugfix` if not).
What I'll do: add the summary to the web page and the command line, with tests for each part.
What I won't do: change how tasks are created or stored, or add filters or exports.
When it's done: When everything passes I'll put the change on a review page on GitHub, add it to your project's main version (`main`) once its automatic checks pass, test it again there, update your folder if it has no unsaved changes, and tidy up.
How long: about 5-10 minutes. This is a rough range, not a promise. I stop and ask only if it goes past 40 minutes or 16 helpers (a safety limit well above the estimate).
You will be asked for permission while I work. To walk away, switch to auto mode first (Shift+Tab until it says auto).
If only minor problems are left at the end, I finish and list them; answer `strict` to stop instead.
I wrote new commands to start and test your app; they are listed in the details file. Approving lets me run them.
All the details (commands, starting point, checks, other endings): /path/to/run/signoff-details.md
Reply `approve`, `amend <what to change>` or `abort`. After this I won't ask anything else unless a permission is blocked.
```

## Details: write them to `{RD}/signoff-details.md` before showing the screen

- Other endings the user may answer: `merge`, `no merge` (stop at the review page), `local`,
  `branch`. The `cap:` line and the estimate line as printed.
- The step list exactly as `{DF} steps` printed it; hidden checks: number and titles only
  (never steps); manual checks. Small work (no scenarios yet): instead "The hidden checks are
  written after approval from the agreed spec; any manual checks are named in the final note."
  Assumptions with sources. How: `plan.md`'s Approach,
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
