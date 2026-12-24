# Sign-off: one short screen, the only gate

Read at stage `signoff`. The reader may not be technical and decides here whether work starts, so
the screen holds what they must know and decide, and nothing else. Everything technical goes in a
file they can open.

## 1. The details file

`{DF} steps <id>` prints the steps in the order they will run, which run side by side, the estimate and the `cap:` line, and logs both. Write `{RD}/details.md`:
- the step list exactly as `{DF} steps` printed it; hidden checks: number and titles only (never
  steps); assumptions with sources;
- `plan.md`'s Approach, Alternatives considered and Trade-offs, at most ten lines;
- commands I will run (`env.commands`, `test_file_cmd`), new dependencies, `{PROFILE}` verbatim when it
  has a command;
- `base_ref` at the short `root_base_sha`, the branch, the ending words below, uncommitted files left
  out, unmet needs.

## 2. The screen

First answer anything the user asked in their last message, in one plain sentence each (for "what's a
branch?": "a separate copy of your files, so nothing changes until you say so"). Then, in at most 15
lines, no YAML, file names, branch names, commands or tool names:
- **What I understood**: the goal in one or two sentences. **What I will do**, **What I will not do**.
- **Decided with you**: each `must` answer, and any choice the user or their users will notice that
  nobody asked about ("two people pressing the button at once: the second waits").
- **What could be affected**: existing behaviour, people or data this touches; what cannot be undone.
- **How it will be checked**: "Someone other than the builder checks it with <n> tests the builder
  is not shown", and in a few words what they cover. Manual checks the user must do. A check that
  cannot run here.
- **The ending** and why (by whether `git remote get-url origin` and `gh auth status` exit 0, never by
  the URL's look). `merge` with both: "When everything passes I will open a pull request, merge it
  once its checks pass, test again and update your folder." `local`, or `merge` without both: "When
  everything passes I will put it into your folder and test again; you can say `undo`." `pr`: "I will
  open a pull request and leave the merge to you" (without both: as `branch`). `branch`: "I will leave
  it beside your work; nothing is merged." Quote a repo rule that set it in one line. Then always: "If
  a real problem is left, I do not merge; I show it to you and you decide. Small notes, doubts nobody could
  prove and problems that were there before are listed in the report."
- **Time**: the estimate, "a rough range, not a promise", and "I stop and ask if it goes past <cap>".
- Only when it applies, one line each: `Recommend abort: <reason>`; "To test it I will start your app
  with `<start_cmd>`"; a new dependency by name; unmet needs; and, unless `{DF} mode` prints `auto`,
  `bypassPermissions` or `unknown`: "You will be asked for permission while I work. To walk away,
  switch to auto mode first (Shift+Tab until it says auto)."
- "Reply `approve`, tell me what to change, or `abort`. Say `details` for the technical side."
Leave out every line that does not apply; never say that something is not needed or not configured.

## 3. The answer

- A question: answer it, then ask again. It is not an approval.
- `amend <what>` or any change in their own words: re-run only the affected stages; at most 3 amends.
- `abort`: stop, nothing built. `details`: show the details file and its path.
- `approve`, with an ending word when given: `merge`, `no merge` (stop at the pull request), `local`,
  `branch`. `{DF} signoff <id> <word> [<target>]` with that word or the default records `ship_mode` (`no
  merge` as `pr`), the target if asked and the approval, pins the profile, moves the steps in, validates
  and sets stage `build`. It refuses while a `must` question has no answer of the user's own: ask it.
This is the last question before the report: nothing is asked after it except a permission stop or a
problem that is left, and the screen says so. If the profile has an `e2e_cmd`, run it once now at
`root_base_sha` (`e2e.md`) into `{RD}/e2e-baseline.md`.
