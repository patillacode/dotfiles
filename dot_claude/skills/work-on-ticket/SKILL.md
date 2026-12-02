---
name: work-on-ticket
description: "Use when the user provides a Linear ticket ID (e.g. VFC-537, ENT-123) and wants to research, discuss, and plan the implementation. Also use when the user says 'work on', 'pick up', 'implement', or 'start' a ticket."
---

# Work on Ticket

A thin layer over `/golden-path:refine` and `/golden-path:build`. golden-path decides the route,
grills, slices and builds. This skill adds a briefing (chat + HTML), the extra-context question,
and a short grill for small tickets. Follow golden-path unchanged; do not add phases of your own.

`refine` and `build` cannot be invoked as skills, so read their `SKILL.md` and follow it. Find
them once:

```bash
python3 -c "import json,pathlib; p=json.loads(pathlib.Path.home().joinpath('.claude/plugins/installed_plugins.json').read_text()); print(p['plugins']['golden-path@ai-resources'][0]['installPath'])"
```

`<GP>` below is that path; the skills are `<GP>/skills/refine/SKILL.md` and
`<GP>/skills/build/SKILL.md`. If the key is missing, say golden-path isn't installed
(`/plugin install golden-path@ai-resources`) and stop.

## 1. Collect and route

Read `<GP>/skills/refine/SKILL.md` and follow its sections 1 (Collect the facts) and 2 (Route) with
the ticket ID. Print a short summary of the ticket: title, description, acceptance criteria, key
decisions from comments. Keep the route (`build` or `inline`) for step 4.

**Vault notes.** The Obsidian vault may hold notes on past work for this ticket or related ones.
Look once, read-only: `find ~/syncthing/obsidian/work/nordhealth -name "<TICKET>*"` (ticket notes
are named `<TICKET> - <Title>.md`) and `grep -rl "<TICKET>" ~/syncthing/obsidian/work/nordhealth`
(also try the parent ticket's ID).
Skip silently when the directory is missing or nothing matches. A note is past context, not the
source of truth: the ticket and the code win. Use it for the briefing and to sharpen the grill's
recommended answers, say so when you do ("vault note, not verified"), and never write its content
into Linear or build's decision notes as fact.

## 2. Briefing

The user context-switches often and may not remember the ticket. Reuse the ticket data from step 1.
If the Mermaid diagram or affected-files list needs more than refine's scouting found, run one
**Explore subagent** to trace the relevant code path. Do not re-fetch from Linear.

### Part A — Chat briefing

Print a short briefing to chat:

1. Explain the problem in simple, jargon-light terms — as if explaining to a colleague who hasn't seen the ticket
2. Include a **concrete example** showing the current (broken/missing) behavior vs the desired behavior
3. Keep it short — 3-5 sentences + the example

Example format:

> **What's going on:** Right now when a client pays with two methods (e.g. $50 cash + $50 card), the daily report queries each payment row individually in a loop — one DB query per payment. For a clinic with 200 payments/day, that's 200 queries just for one report.
>
> **What we want:** A single grouped SQL query that sums payments by type, so the report loads in 1 query instead of 200.

### Part B — HTML briefing

Generate a polished HTML page using the structure below.

**Steps:**

1. Target path: `~/assistant/briefings/<TICKET-ID>.html` (ensure the directory exists)
2. If the file already exists, use `AskUserQuestion` to ask: Overwrite / Keep existing / Save with timestamp suffix `<TICKET>-<YYYY-MM-DD-HHMM>.html`
3. Write the HTML file with the `Write` tool
4. Run `open <path>` via Bash to launch the default browser
5. Print a single confirmation line in chat: `Briefing → file:///Users/gonz/assistant/briefings/<TICKET-ID>.html`

**Sections (in order, skip any with no content; Header + TL;DR are mandatory):**

1. **Header** — ticket ID, title, status badge, anchor link to `https://linear.app/<workspace>/issue/<TICKET>`
2. **TL;DR callout** — the same plain-language briefing from Part A, prominent
3. **Before/After panels** — two side-by-side cards, "Before" tinted danger, "After" tinted success
4. **Mermaid diagram** — call/data flow found in the code (real components, not generic boxes)
5. **Affected files** — list of paths, each with a 1-line role
6. **Key decisions from comments** — quote-styled callouts pulled from Linear comments
7. **Code snippets** — current vs desired code, syntax-highlighted via Prism
8. **Open decisions** — the decisions the grill is about to ask about (step 4)
9. **Past work (vault)** — the vault notes found in step 1, each with its file name and a 1-line gist, labelled "past context, not verified" (skip when none)

**Assets (CDN, loaded in `<head>`):**

- Mermaid: `https://cdn.jsdelivr.net/npm/mermaid@10/dist/mermaid.min.js`
- Prism core + autoloader: `https://cdn.jsdelivr.net/npm/prismjs@1/prism.min.js` and `https://cdn.jsdelivr.net/npm/prismjs@1/plugins/autoloader/prism-autoloader.min.js`
- Prism theme (Tomorrow): `https://cdn.jsdelivr.net/npm/prismjs@1/themes/prism-tomorrow.min.css`

Initialize Mermaid at the end of `<body>` with `mermaid.initialize({ startOnLoad: true, theme: 'neutral' })`.

**Style (inline `<style>` block) — easy on the eyes, no pure white or pure black:**

```css
:root {
  --bg: #f6f3ec;          /* warm off-white paper */
  --surface: #ede8dc;     /* slightly darker card surface */
  --border: #d9d2c2;
  --text: #2d2a26;        /* soft near-black, never #000 */
  --muted: #6b6558;
  --accent: #5e6ad2;
  --danger-bg: #f7e3df;   --danger-fg: #8a2a1d;
  --success-bg: #dfeede;  --success-fg: #2f6b34;
}
@media (prefers-color-scheme: dark) {
  :root {
    --bg: #1f2024;        /* soft charcoal, never #000 */
    --surface: #2a2c32;
    --border: #3a3d44;
    --text: #e6e3dc;      /* warm off-white, never #fff */
    --muted: #a3a097;
    --accent: #8b95e8;
    --danger-bg: #3a2622; --danger-fg: #f0a89c;
    --success-bg: #233a26; --success-fg: #9fd1a3;
  }
}
body {
  font-family: -apple-system, BlinkMacSystemFont, "Inter", "Segoe UI", sans-serif;
  background: var(--bg);
  color: var(--text);
  line-height: 1.65;
  max-width: 760px;
  margin: 2.5rem auto;
  padding: 0 1.5rem;
}
.tldr, .card { background: var(--surface); border: 1px solid var(--border); border-radius: 8px; padding: 1.25rem 1.5rem; }
.before { background: var(--danger-bg); color: var(--danger-fg); }
.after  { background: var(--success-bg); color: var(--success-fg); }
.compare { display: grid; grid-template-columns: 1fr 1fr; gap: 1rem; }
a { color: var(--accent); }
pre { background: var(--surface); padding: 1rem; border-radius: 6px; overflow-x: auto; }
blockquote { border-left: 3px solid var(--accent); margin: 0; padding: 0.25rem 1rem; color: var(--muted); }
```

Aesthetic: Linear/Stripe-style docs page. Generous whitespace, subtle borders, sans-serif body. Backgrounds are warm off-white in light mode and soft charcoal in dark mode — never pure `#ffffff` or `#000000`. The page should respect the OS color scheme via `prefers-color-scheme`.

## 3. Extra context

Ask the user:

> "Do you have additional context from conversations, Slack, meetings, or design docs that would help?"

Wait for their response. If they say no, move on. Anything they give goes into the grill below, so
nothing is asked twice.

## 4. Hand over to golden-path

- **`inline` (big ticket).** Follow `<GP>/skills/refine/SKILL.md` section 3 in full: its scout,
  grill, slices, scenarios, gate and Linear sub-tickets. The briefing and the extra-context
  question are already done; do not repeat them. Its decisions land in the sub-ticket
  descriptions. End as refine does.
- **`build` (small ticket).** Refine is skipped and build has no grill, so grill only if the code
  leaves a decision open. Skip this when nothing is open. Otherwise ask one question at a time,
  each with your recommended answer, until none is left; use the `grilling` skill when it is
  installed (as refine does), else `/grill-me`. Write down as an assumption only what the user
  tells you to assume. Then do what refine says for this route: ask if they want to start
  `/golden-path:build <TICKET_ID>` now. On yes, read `<GP>/skills/build/SKILL.md` and follow it,
  and once its run has started, record each grill answer with
  `run.py note <TICKET> --kind decision`.

Linear holds the result. Do not write spec files into the repo, and do not post comments to the
ticket for the grill. golden-path's own rules for branches, commits and pushes apply from the
moment build starts, and never before.
