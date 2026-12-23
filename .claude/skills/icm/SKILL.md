---
name: icm
description: The one ICM front door. Routes any request about this project's ICM setup to the command or skill that fits - status and the next step, setup, sync, connecting another tool, variables, diagnosis, what loaded, subagents and agent teams, retro, adapting the setup - and runs what an agent may run. Use when the user types /icm or asks about ICM itself.
argument-hint: "[anything: \"what next\", \"connect cursor\", \"set BUILD_CMD\", \"council <question>\", \"retro\" ...]"
allowed-tools: Read Bash(bash .ai_workspace/bin/icm.sh status) Bash(bash .ai_workspace/bin/icm.sh status *) Bash(bash .ai_workspace/bin/icm.sh doctor) Bash(bash .ai_workspace/bin/icm.sh doctor *) Bash(bash .ai_workspace/bin/icm.sh audit) Bash(bash .ai_workspace/bin/icm.sh audit *) Bash(bash .ai_workspace/bin/icm.sh check) Bash(bash .ai_workspace/bin/icm.sh check *) Bash(bash .ai_workspace/bin/icm.sh diff) Bash(bash .ai_workspace/bin/icm.sh diff *) Bash(bash .ai_workspace/bin/icm.sh report) Bash(bash .ai_workspace/bin/icm.sh report *) Bash(bash .ai_workspace/bin/icm.sh profiles) Bash(bash .ai_workspace/bin/icm.sh profiles *) Bash(bash .ai_workspace/bin/icm.sh discover) Bash(bash .ai_workspace/bin/icm.sh discover *) Bash(bash .ai_workspace/bin/icm.sh spec) Bash(bash .ai_workspace/bin/icm.sh spec *) Bash(bash .ai_workspace/bin/icm.sh skills list) Bash(bash .ai_workspace/bin/icm.sh skills list *) Bash(bash .ai_workspace/bin/icm.sh skills show) Bash(bash .ai_workspace/bin/icm.sh skills show *) Bash(bash .ai_workspace/bin/icm.sh skills for) Bash(bash .ai_workspace/bin/icm.sh skills for *) Bash(bash .ai_workspace/bin/icm.sh skills check) Bash(bash .ai_workspace/bin/icm.sh skills check *) Bash(bash .ai_workspace/bin/icm.sh skills suggest) Bash(bash .ai_workspace/bin/icm.sh skills suggest *) Bash(bash .ai_workspace/bin/icm.sh agents list) Bash(bash .ai_workspace/bin/icm.sh agents list *) Bash(bash .ai_workspace/bin/icm.sh agents check) Bash(bash .ai_workspace/bin/icm.sh agents check *) Bash(bash .ai_workspace/bin/icm.sh workspace list) Bash(bash .ai_workspace/bin/icm.sh workspace list *) Bash(bash .ai_workspace/bin/icm.sh workspace check) Bash(bash .ai_workspace/bin/icm.sh workspace check *) Bash(bash .ai_workspace/bin/icm.sh vars) Bash(bash .ai_workspace/bin/icm.sh skills) Bash(bash .ai_workspace/bin/icm.sh agents) Bash(bash .ai_workspace/bin/icm.sh workspace) Bash(bash .ai_workspace/bin/icm.sh stage) Bash(bash *core/scripts/icm.sh status) Bash(bash *core/scripts/icm.sh status *) Bash(bash *core/scripts/icm.sh doctor) Bash(bash *core/scripts/icm.sh doctor *) Bash(bash *core/scripts/icm.sh audit) Bash(bash *core/scripts/icm.sh audit *) Bash(bash *core/scripts/icm.sh check) Bash(bash *core/scripts/icm.sh check *) Bash(bash *core/scripts/icm.sh diff) Bash(bash *core/scripts/icm.sh diff *) Bash(bash *core/scripts/icm.sh report) Bash(bash *core/scripts/icm.sh report *) Bash(bash *core/scripts/icm.sh profiles) Bash(bash *core/scripts/icm.sh profiles *) Bash(bash *core/scripts/icm.sh discover) Bash(bash *core/scripts/icm.sh discover *) Bash(bash *core/scripts/icm.sh spec) Bash(bash *core/scripts/icm.sh spec *) Bash(bash *core/scripts/icm.sh skills list) Bash(bash *core/scripts/icm.sh skills list *) Bash(bash *core/scripts/icm.sh skills show) Bash(bash *core/scripts/icm.sh skills show *) Bash(bash *core/scripts/icm.sh skills for) Bash(bash *core/scripts/icm.sh skills for *) Bash(bash *core/scripts/icm.sh skills check) Bash(bash *core/scripts/icm.sh skills check *) Bash(bash *core/scripts/icm.sh skills suggest) Bash(bash *core/scripts/icm.sh skills suggest *) Bash(bash *core/scripts/icm.sh agents list) Bash(bash *core/scripts/icm.sh agents list *) Bash(bash *core/scripts/icm.sh agents check) Bash(bash *core/scripts/icm.sh agents check *) Bash(bash *core/scripts/icm.sh workspace list) Bash(bash *core/scripts/icm.sh workspace list *) Bash(bash *core/scripts/icm.sh workspace check) Bash(bash *core/scripts/icm.sh workspace check *) Bash(bash *core/scripts/icm.sh vars) Bash(bash *core/scripts/icm.sh skills) Bash(bash *core/scripts/icm.sh agents) Bash(bash *core/scripts/icm.sh workspace) Bash(bash *core/scripts/icm.sh stage) Bash(icm status) Bash(icm status *) Bash(icm doctor) Bash(icm doctor *) Bash(icm audit) Bash(icm audit *) Bash(icm check) Bash(icm check *) Bash(icm diff) Bash(icm diff *) Bash(icm report) Bash(icm report *) Bash(icm profiles) Bash(icm profiles *) Bash(icm discover) Bash(icm discover *) Bash(icm spec) Bash(icm spec *) Bash(icm skills list) Bash(icm skills list *) Bash(icm skills show) Bash(icm skills show *) Bash(icm skills for) Bash(icm skills for *) Bash(icm skills check) Bash(icm skills check *) Bash(icm skills suggest) Bash(icm skills suggest *) Bash(icm agents list) Bash(icm agents list *) Bash(icm agents check) Bash(icm agents check *) Bash(icm workspace list) Bash(icm workspace list *) Bash(icm workspace check) Bash(icm workspace check *) Bash(icm vars) Bash(icm skills) Bash(icm agents) Bash(icm workspace) Bash(icm stage)
---

<!-- GENERATED by `icm compose` from core:core. Managed file: your edits are lost on the next compose. Change the profile, or move this file's content into a seed/ file the composer does not manage. -->

# icm - one entry for everything ICM

Request: $ARGUMENTS

## How to run icm

Use the first one that works, from the project root:

1. `bash .ai_workspace/bin/icm.sh <command>` - in every adopted project; finds the framework itself.
2. `icm <command>` - when it is on PATH.
3. `bash "${CLAUDE_PLUGIN_ROOT}/core/scripts/icm.sh" <command>` - from the Claude plugin, before adoption.
4. `bash "$(head -n 1 ~/.icm/plugin-root)/core/scripts/icm.sh" <command>` - from the ICM plugin in any other
   tool, before adoption (the plugin records its folder there at session start).

Never run bare `icm`, `icm start` without `--yes`, or anything that waits for keyboard input: you cannot
type into it. You are the interactive part - ask the user, then run the non-interactive form.

## 1. Route - you decide, with the table

1. **A command named outright wins**: `/icm doctor --deep` is `icm doctor --deep`, `/icm council <q>` is
   `/icm-council <q>`. No request at all: `status`, then offer its `next:` command.
2. Otherwise read the request against the table below and pick the **one row** it means - by what the user
   wants done, not by a shared word ("update the README" is not `sync`; "show the diff of my commit" is
   not `diff`). Two rows still fit: ask (one question, the rows as options). No row fits: it is not an
   ICM request - say so in one line and just do the work.
3. Act on the row:
   - **A skill** (`/icm-...`, `/rule-capture`): invoke it with the rest of the request. If it cannot be
     invoked here (a user-invoked skill, or another tool), read `.claude/skills/<name>/SKILL.md` and follow it.
   - **A command**: build the line from the request (`connect cursor`, `vars TEST_CMD=...`), then obey
     **Who runs it**. `agent`: run it and show the output the way a terminal would (long output trimmed to
     the findings). `agent, when asked`: run it when the request asked for exactly that change; otherwise
     show what will change and get a yes first. `user`: **do not run it** - hand the user the exact line (in
     Claude Code typed after `!`; a stage change also from the ICM pane, `/icm-pane`). Flags change who:
     `--apply`, `KEY=VALUE` are changes (`agent, when asked`); `--allow-commands`, `remove --apply`,
     `upgrade`, `run`/`next`/`done`/`stage NAME` are always the user's. Then follow the row's **How**.

<!-- routes: generated from core/commands.json by `icm __gen-skills`; do not edit by hand -->
| The user asks (for example) | Route | Who runs it | How |
|---|---|---|---|
| "where am I", "what next", "où en est le projet" | `icm status` | agent | show the screen, then offer its `next:` command |
| "start work on offline sync", "I want to write the onboarding guide", "what's the best way to tackle this task", "lance cette tâche" | `icm go` | agent | run `icm go "<task>" --json` (with --path per file); pick between each guess and its alt from the request, say which you picked and why; launching (`--yes`, `--drive`) is the user's: give them the line |
| "what should I work on next in this game", "plan this project in layers", "make a roadmap for my game", "quelle est la prochaine étape du projet" | `icm roadmap` | agent | `icm roadmap next --json` (or `show`, `suggest <step>`); no roadmap yet: offer `icm roadmap new <id> --from-prompt "<what the project is>"` (or `--from game|web|library|research|mod|blank`); several roadmaps: `icm roadmap next` lists each one's ready steps; marking a step done or skipped is the user's: give them the line |
| "what happened recently", "what did the agents do today", "show activity across my projects", "qu'est-ce qui s'est passé" | `icm activity` | agent | `icm activity --json` (`--all-projects` across projects, `--kind` to filter); summarise the newest first |
| "make codex respect the stage", "guard gemini cli writes", "connect cursor hooks", "use icm with copilot automatically" | `icm hook` | agent | `icm connect <client>` to plan, `--apply` to wire (the hook files are the user's to approve in that client, e.g. Codex `/hooks`); `icm vars ROUTE=auto` adds the go card to each prompt; never run `icm hook` by hand |
| "brief me", "what applies to src/api/x.py", "which rules and skills for this file", "brief a reviewer agent" | `icm brief` | agent | pass each file as --path, --agent for a subagent's role, --task with the request; follow what it returns |
| "what role am I", "show the role chain" | `icm role` | agent | show the chain; the person changes ROLE in `icm vars` |
| "does ICM work in Codex", "which agents are wired", "harness status" | `icm harness` | agent | show the table and the fix for each row that is not loaded |
| "set up ICM", "adopt the framework" | `icm start --detect` | agent | the guided setup below: `start --detect`, ask, then `start --yes` with the answers |
| "sync", "update ICM" | `icm sync` | agent, when asked | report the one-line summary and any error; sync also runs on its own at session start |
| "upgrade the framework" | `icm upgrade --check` | agent | run `upgrade --check`; the upgrade itself is the user's `icm upgrade` |
| "what would sync change" | `icm diff --stat` | agent | the file list first; the full diff only for files the user asks about |
| "connect cursor", "use this with Gemini" | `icm connect` | agent | the plan (writes nothing); `--apply` only after the user says yes; `--remove` undoes it |
| "add graphify", "use repowise instead of graphify", "refresh the code graph" | `icm tools` | agent | no action lists them; add/remove/replace/update without `--apply` is the plan: show it. `remove` and `update` `--apply` after a yes; `add`, `replace`, `--git-hook` and `--all-projects` with `--apply` are the user's to run |
| "turn my review skill on for OpenCode", "which skills are on where", "which skills fit this stage", "do I already have a skill for this new feature", "are my skill descriptions any good", "copy this skill to every tool", "install the skills from this GitHub repo", "update my skills", "clean up old ICM skills", "give all my speckit skills to Copilot and Codex" | `icm skills` | agent | `list` shows them (and every skill outside the library, with the tools that have it); `for [--stage S] [--path P]` names the skills that fit a stage or a file; `suggest "<scope>" [--stage S]` shortlists skills the user has elsewhere (library, plugins, account, other projects) for a new request or workspace, word matches to show and confirm (code mode: `icm api call skills_suggest`); `check` lints descriptions (missing, too thin, no when-clause, overlapping, listed for a stage but absent); `on|off|sync NAME|'PREFIX-*'` at project scope after a yes (`--tool agents`: the shared .agents folder); the library (new, import from a folder or git, update, edit, export, delete, retire an old copy), `--scope user` and `--force` are the user's to run |
| "what calls this function", "how is auth wired" | `/code-graph` | agent (skill) | follow the /code-graph skill; no graph yet: the user's `icm tools update graphify --apply` |
| "who owns this module", "how risky is this change" | `/code-index` | agent (skill) | follow the /code-index skill; no index yet: the user's `icm tools update repowise --apply` |
| "vars", "set BUILD_CMD to ..." | `icm vars` | agent | no value lists them; a `*_CMD` value is the user's to set: hand them the `! icm vars KEY="..." --allow-commands` line |
| "which model does ICM use", "use the current model for everything", "suggest when to switch model" | `icm vars MODEL_POLICY=opus` | agent, when asked | show the four policies - `opus` (default: Opus 5.5, medium effort), `auto` (adapted by the orchestrate skill's situation table), `suggest` (keeps the model in use, proposes a switch), `inherit` (keeps the model in use, silent) - get a choice, then `vars MODEL_POLICY=<choice>` |
| "find my ICM projects", "is Ollama set up for this", "which skills do I have" | `icm discover` | agent | `--scan DIR` to look under a folder; report what matters to the request, and offer `icm projects add` for an unregistered project |
| "is my local model on the GPU", "why is Ollama slow", "watch ollama" | `icm monitor` | agent | `--once` for one snapshot (an agent); the live view is for the user's terminal or `icm ui` |
| "something is broken", "diagnose ICM" | `icm doctor` | agent | report only the problems, each with the fix it names |
| "broken citations", "stale context files" | `icm check` | agent | report only the broken citations and the stale files; to fix them, /icm-verify |
| "the context looks stale after the refactor", "re-verify the rules" | `/icm-verify` | agent (skill) | follow the /icm-verify skill |
| "which rules loaded", "tokens per session" | `icm report` | agent | lead with the rules that never loaded and what they cost, then the per-session numbers |
| "how good are the reviews", "label that finding as wrong", "past council decisions" | `icm review` | agent | `review` lists; `review label ID LABEL` (fixed, valid-wontfix, wrong or noise) when the user judges one; `review record` is run by the /icm-review and /icm-council steps |
| "which checks run before done", "run the checks", "why did the stop gate block" | `icm checks` | agent | `checks` shows them and the pin; `checks run` runs them now; approving changed checks is the user's `icm checks pin` |
| "is the code getting worse" | `icm health` | agent | show the table; a metric marked rising is the finding (a code-health pass is the user's `icm run code-health`) |
| "HTML overview" | `icm overview` | agent, when asked | give the file path; it is a local file, never upload or publish it |
| "show me a demo" | `icm demo` | **user** | give the user `icm demo` to run in a terminal |
| "uninstall ICM" | `icm remove` | agent | show the plan; `remove --apply` is the user's to run |
| "keep a note for next session", "what notes do we have" | `icm memory list` | agent | list or search; to add, show the note and the scope (local by default) and get a yes first |
| "save that as a rule", "make it a rule" | `/rule-capture` | agent (skill) | follow the /rule-capture skill: a proposed diff, never applied without a yes |
| "should we use X or Y", "debate this", "council" | `/icm-council` | agent (skill) | follow the /icm-council skill |
| "so this does not happen again", "learn from this session" | `/icm-improve` | agent (skill) | follow the /icm-improve skill |
| "what should I improve", "propose new skills", "suggest a workspace", "which workflows keep failing" | `icm propose` | agent | show the proposals; for diffs to approve, the person runs /icm-retro |
| "what keeps going wrong", "retro" | `/icm-retro` | agent (skill) | follow the /icm-retro skill (in .claude/skills/icm-retro/SKILL.md) |
| "fit it to this project", "the router is too long" | `/icm-adapt` | agent (skill) | follow the /icm-adapt skill (in .claude/skills/icm-adapt/SKILL.md) |
| "make a reviewer subagent", "a team of agents" | `/icm-agents` (data: `icm agents list`) | agent (skill) | follow the /icm-agents skill (in .claude/skills/icm-agents/SKILL.md) |
| "make a workspace for writing release notes", "turn our release checklist into stages", "improve the review workspace", "reuse the review workspace from another project" | `/icm-workspace-design` (data: `icm workspace list`) | agent (skill) | to design, translate or refine one, follow the /icm-workspace-design skill (in .claude/skills/icm-workspace-design/SKILL.md); to list, add or remove one, `workspace list`, then `workspace add <id>` or `workspace remove <id>` after a yes; extra stage writes (--writes), the library in ~/.icm (--global, promote) and imports are the user's: give them the command |
| "walk me through a first feature" | `/icm-tutorial` | agent (skill) | follow the /icm-tutorial skill (in .claude/skills/icm-tutorial/SKILL.md) |
| "spec out a feature", "continue the spec" | `/icm-spec` (data: `icm spec`) | agent (skill) | spec-kit projects: follow the /icm-spec skill; otherwise staged work is the user's `icm run feature` |
| "extract specs from the code", "are the specs still true" | `/icm-extract` (data: `icm extract`) | agent (skill) | spec-kit projects: follow the /icm-extract skill |
| "start the feature workflow", "next stage", "done" | `icm run feature` | **user** | never run it: give the user the exact line (in Claude Code after `!`, or the ICM pane's Start / Next stage / Done) |
| "run this stage overnight", "drive 02_implement with codex", "show the drive runs", "apply the last run" | `icm drive list` | agent | list or show runs; starting a run and `drive apply` are the user's: give them the command |
| "can I write to src/app.ts" | `icm check-write` | agent | run it; a DENY is final |
| "add the status line" | `icm statusline` | agent | `statusline install` changes .claude/settings.local.json: say so and get a yes first |
| "audit" | `icm audit` | agent | report the findings, not the whole output |
| a command by name: `init`, `compose`, `vendor`, `version`, `api`, `mcp`, `ui`, `export`, `prompt`, `skill`, `path`, `completion`, `projects`, `ci`, `user`, `next`, `done` | `icm <command> ...` | `next`, `done`: **user**; the rest per `icm api call commands` | run it as typed |
<!-- /routes -->

## How to ask

Where the `AskUserQuestion` tool exists (Claude Code, the Claude desktop app), every question the terminal
would have asked goes through it: one decision per question, 2-4 options with the detected or recommended
value first and marked "(Recommended)", the evidence in the option's description. Group up to four
independent questions in one call. Elsewhere, ask in chat with the same options numbered.

## Guided setup

1. `start --detect` - JSON: what was found, the profiles with their evidence level, the variables
   each profile needs with any detected value and its source, the agents present. Writes nothing.
2. Ask (one `AskUserQuestion` call where it exists), in as few questions as possible: domain(s) and stack(s) (pre-select `suggested`, say each
   evidence level - `authored` means untested; a stack in `opt_in_detected` is offered
   but never pre-selected - only the user's explicit choice adds it), the feature workflow (code only:
   **spec-kit by default**; OpenSpec only if the user names it; `none` on request), model overlay, the
   model policy when Claude is used (Opus 5.5 at medium effort, the default · adapted by situation:
   Opus / Sonnet / Haiku · suggested: the model in use stays, switches proposed · the model in use,
   silently), and which agents to connect. Then show the variables in one table with the detected values and ask
   the user to confirm or correct them. Never invent a value: an unknown one stays `TODO`.
3. Show the plan - layers, variables, connections - and ask "Go?" (options: Go, Change something).
4. `start --yes --domain D --stack S [--workflow speckit|openspec|none] --model M --var KEY=VALUE ... [--var MODEL_POLICY=auto|suggest|inherit] [--connect a,b]` -
   it only creates files; nothing the project already had is changed.
5. `status`, and report its `next:` line.

## Rules

- Sync is automatic (session start, the launcher, the MCP server): run `sync` only when asked.
- `connect --apply` and `vars KEY=VALUE` change project files: show what will change and get a yes first.
- Never pass `--allow-commands` yourself, and never run `run`, `next`, `done` or `stage NAME`: the write
  guard refuses every spelling anyway.
- Never edit `.ai_workspace/.active-stage` or anything under `.ai_workspace/.generated/` yourself.
- If a command fails, show its message and the one fix it names; do not work around it by hand.
