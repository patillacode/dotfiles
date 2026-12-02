---
name: review
description: "/review [branch | MR iid | MR URL] [--high|--max] [--spec <ticket>]: golden-path review of a branch or MR, plus CodeRabbit, shown as compact cards with copy/paste comments in my voice and an interactive HTML report with Post to MR buttons. The skill itself never posts."
---

# Review

A digest layer over `/golden-path:review`. golden-path (axis-review) finds and challenges the
problems. This skill adds CodeRabbit, challenges its findings the same way, then renders
everything as short cards with comments I can paste into the MR.

Never edit code, never create tickets, never post to the MR from the terminal. Only the buttons
in the HTML report post, on my click. If `--comment` was typed, drop it and say so in one line.

## 1. Target

- No argument: the current branch.
- MR iid or URL: pass it through.
- Branch name: find its open MR and pass the iid.

  ```bash
  glab api --method GET "projects/:id/merge_requests" -f source_branch="<branch>" -f state=opened
  ```

  Zero results: stop, "no open MR for `<branch>`". More than one: stop and list the iids.

Pass `--high`, `--max` and `--spec <ticket>` through unchanged.

The Obsidian vault may hold notes on past work for the ticket: `grep -rl "<TICKET>"
~/syncthing/obsidian/work/nordhealth`. Read them once if any, as background for me only: to
understand why the code looks as it does and to answer follow-ups. Skip silently when the
directory is missing. They are not the source of truth. Never pass them to axis-review (not via
`--decisions`), and never use one as the reason for a finding, a card or a comment.

## 2. Review

Invoke `golden-path:review` with the target, the flags and `--headless`, and follow it in full.
It routes the risk tier and hands off to `axis-review`, which makes the scope, the worktree
(`ROOT`) and the base.

Produce no output to me until step 5. When it ends with `stopped: <reason>`, print that line
and stop.

As soon as axis-review step 1 has set `ROOT`, and the diff holds `.py` files, start CodeRabbit
in the background before axis-review step 2:

```bash
cd "<ROOT>" && git fetch origin "<target-branch>" && \
  coderabbit review --agent --base "origin/<target-branch>" > "<scratchpad>/coderabbit.ndjson"
```

`<target-branch>` is the MR's target, or `main` in local scope. Run it with `run_in_background`
and no timeout. If it hangs without output (even `coderabbit --version`), it is unauthenticated:
skip it and report `CodeRabbit skipped: not authenticated` in the summary line. No `.py` files:
`CodeRabbit skipped: no Python changes`.

## 3. Fold in CodeRabbit

Wait for the `{"type":"complete",...}` event. Read the first issue event to learn its field
names, then turn each issue into an axis-review return block (`axes/return.md` in the
axis-review directory, `paths["axis-review"]` from golden-path's `route.py`): id `cr-<n>`, label
`🐰 CodeRabbit`, `kind: hard` for critical or major, `call` for the rest, `at`, `what`, `why`,
`fix`.

- **Dedup.** Same file, overlapping lines, same concern as an axis finding: drop the CodeRabbit
  block and mark the axis finding `source: both`. Every other axis finding is `axis-review`.
  The remaining CodeRabbit findings are `coderabbit`.
- **Challenge.** Challenge the remaining `cr-*` blocks exactly as axis-review step 5b does: one
  `model: sonnet` agent per file (five findings at most each), in parallel, each given
  `axes/challenge.md`, its blocks, and `<scratchpad>/runfacts.md`. Apply the verdicts: Dropped
  and Nitpick go to the Dropped list, Downgraded becomes `call`.

## 4. Comments

Read `~/assistant/context/style.md` once. For each kept finding, write one `comment` from its
`what`, `why`, `fix` and `challenged` lines only. Add no claim the finding does not make.

- 25 to 70 words, prose, contractions, code in backticks. No greeting, no heading, no em dash.
- Name the concrete thing in the code first, then what it costs, then one ask.
- MUST FIX: plain about what breaks. COULD FIX: a proposal, and say it is fine to decline.
- No opener twice in one report.
- Leave suggestion blocks out of `comment`. The HTML report adds one from `change` when it
  copies or posts.

## 5. Output

In this order:

1. `**What this change does:** <axis-review's Change section>`
2. One card per finding. MUST FIX first, then COULD FIX. Inside a kind, use axis order
   (Standards, Spec, Correctness, Tests, Blind, Structure, repo reviewers), then CodeRabbit.

   ````
   ### 🐞 Correctness · MUST FIX · corr-1 · flagged by both
   `path/file.py:42-48` · <Title.>

   **What:** <what>
   **Why:** <why>
   **Fix:** <fix>

   ```python
   <change, when there is one>
   ```

   > 💬 <comment>

   _Challenged: <verdict sentence>_
   ````

   Axis labels: 📏 Standards, 📋 Spec, 🐞 Correctness, 🧪 Tests, 🙈 Blind, 🧱 Structure, 🐰
   CodeRabbit. A repo reviewer uses its own name. Leave out `· flagged by both` when it does not
   apply. No findings: say so in one line.
3. `## Untested`, one line each, from the Tests axis. Leave out when empty.
4. `## Dropped`, one line each, `<id> <Dropped|Nitpick>. <sentence>`, then: `show <id>` prints
   the full block.
5. The summary line:
   `Review complete · <tier> · N findings (H must fix, C could fix) · !<iid> at <head sha> vs <base sha> · CodeRabbit <n | skipped: reason>`
   Step 7 adds the worktree outcome on its own line.

## 6. HTML report

**Anchor each finding (MR scope only).** The Post to MR buttons need each finding's diff
position. With the MR's `project_id` and `diff_refs` that axis-review step 1 read, run, for each
finding, from the axis-review directory:

```bash
python3 <axis-review dir>/scripts/anchor.py -C "<ROOT>" "<base_sha>" "<start_sha>" "<head_sha>" \
  "<path>" <start> <end> <scratchpad>/body.md
```

`body.md` holds any text. Use `--old` for an `at` ending in `(base)` and `--file` for an
`at: <path> (file)`, as axis-review `posting.md` step 2 says.

- Exit 0: `position` is the `position` object of the output. When stderr says `clamped A-B`,
  set `start` and `end` to A and B.
- Exit 3, a `commit` finding or a `description` finding: `position` is `null`. The page then
  posts a general note.
- `suggest` is true only when the finding has `change`, its `at` names head-side lines, and the
  span was not clamped.
- `link` is `<mr url>/diffs#<position.line_range.start.line_code>`. With no line range, use
  `<mr url>/diffs#<sha1 of the file path>` (`printf %s "<path>" | shasum | cut -d' ' -f1`).

Write the report as JSON to `<scratchpad>/report.json`:

```
{ "title": "Code review: <branch>", "branch": "<branch>", "tier": "<tier>",
  "date": "<YYYY-MM-DD>", "mr": { "iid": 0, "url": "<mr web url>" } | null,
  "gl": { "project": <project_id>, "head": "<full head sha>" } | null,
  "headSha": "<short>", "baseSha": "<short>", "change": "<Change section>",
  "findings": [{ "id", "axis", "kind": "MUST FIX"|"COULD FIX",
    "source": "axis-review"|"coderabbit"|"both", "title", "file", "start", "end",
    "what", "why", "fix", "change": { "code", "lang" } | null,
    "challenged", "comment", "link", "position": { ... } | null, "suggest": true|false }],
  "untested": [{ "at", "text" }], "dropped": [{ "id", "verdict", "text" }] }
```

`axis` is the label without its icon (`Correctness`). `comment` is the plain comment, no `>`
quote and no suggestion block. Without an MR, `mr` and `gl` are null, `position` and `link` are
null, and the report shows no posting buttons. The buttons post to `gitlab.com` only, with a
personal access token (scope `api`) that I paste into the report once.

Fill the template, with `SAFE_BRANCH` = the branch with `/` replaced by `-`:

```bash
mkdir -p ~/assistant/reviews
python3 - "<scratchpad>/report.json" ~/assistant/reviews/<SAFE_BRANCH>.html <<'PY'
import sys, pathlib
t = pathlib.Path.home().joinpath(".claude/skills/review/template.html").read_text()
j = pathlib.Path(sys.argv[1]).read_text().replace("</", "<\\/")
pathlib.Path(sys.argv[2]).write_text(t.replace("/*__REPORT__*/{}", j))
PY
open ~/assistant/reviews/<SAFE_BRANCH>.html
```

Print `HTML report: ~/assistant/reviews/<SAFE_BRANCH>.html`.

## 7. Clean up

Remove the worktree axis-review made, after everything above is done. It exists only when `ROOT`
is `<repo>/.worktrees/axis-review-<iid>`. When `ROOT` is my own checkout, leave it alone.

```bash
[ "$(git -C "<ROOT>" rev-parse HEAD)" = "<head_sha>" ] && git -C "<REPO>" worktree remove "<ROOT>"
```

Never use `--force`. If the check or the removal fails (extra commits, uncommitted work), keep
the worktree and print its path on one line. On success print `Removed worktree <ROOT>`, and
add that `fix <id>` needs a new run, since it applied its changes in that worktree.
