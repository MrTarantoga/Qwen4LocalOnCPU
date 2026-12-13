---
name: code-docs-review
description: Reviews code, documentation and comments of a repository together and fixes what it finds - overcomplex code, dead code/parameters/variables/dependencies, missing or wrong documentation (docs, READMEs, docstrings, file headers, config comments), wrong section/line/file references, statements that contradict the code or each other, config keys that differ between code, config files and docs, over-explaining or leftover comments, and missing comments. Open questions are settled with the user in grilling-style rounds. Use it whenever the user asks to rework, clean up, tidy or review new or changed code, asks whether comments or docs still describe the code, or asks about dead code, wrong references or doc consistency - even if they don't name this skill. It is mandatory before every commit: a hook blocks `git commit` until this review has run on the current state of the files.
---

# Review code, docs and comments

The goal is a codebase where code, comments and documentation tell the same
story: every comment describes the case the code handles, every documented
parameter, number and reference matches the code, and nothing is left that
does nothing. Bugs are not the focus here (that is a code review for
correctness); a bug you notice on the way is still worth reporting.

## 0. Commit gate

The plugin's tool hook (`scripts/require_review.sh`) blocks
`git commit` unless the repository's git dir holds `code-docs-review.ok`
with the hash of its current working tree (`scripts/tree_hash.sh`: tracked
and untracked files, honoring `.gitignore`, independent of what is staged).
Step 5 writes that hash with `scripts/mark_reviewed.sh` as the very last
action, so any edit after the review, including your own fixes, needs a new
review. When a commit is blocked, run this skill, settle the open questions,
then commit. Never write the marker without a review, and never bypass the
hook.

## 1. Project file

Read `.opencode/code-docs-review.md` in the repository root first. It holds
what is specific to the project: where the docs live and how they are
structured, the commands that verify a change (build, tests, a quick run),
cross-checks between code, config and docs, paths to leave out, and the
project's wording rules. Follow it in addition to this skill; where it is
more specific, it wins.

If there is none, find the same facts yourself (README, `docs/`, build files,
CI config, test setup) and, at the end, offer to write them to a new
`.opencode/code-docs-review.md` from the template in
`references/project-file.md`, so the next review starts from them.

## 2. Scope

- Default: the work in progress, i.e. `git status --short` and `git diff`
  (staged and unstaged) plus untracked files that belong to the work. Leave
  out build output, vendored code, data and whatever the project file lists.
- If the user names files, a commit range or a topic, use that instead.
- Read every file in scope **completely**, not only the diff hunks: a stale
  comment is usually next to the changed lines, not in them.
- Follow each changed name outward: when a parameter, topic, message field,
  function, file or script changed, search the whole repository (code,
  config, scripts, build and CI files, docs) for it. Stale mentions
  elsewhere are in scope.
- Dead code found in files you read nearby is in scope too; ask before
  sweeping the whole codebase.

## 3. Checks

### Code
- **Overcomplex:** a simpler form with the same behavior (fewer branches,
  no indirection used once, no generic machinery for one case, no copy of
  something that already exists in the repository).
- **Dead code:** unused functions, members, struct fields, imports and
  includes, enum values, message fields, CLI or launch arguments, build
  dependencies, installed packages; code paths that can no longer be
  reached.
- **Dead parameters:** declared but never used, used but never set, set in a
  config file but not read by anything.
- **Dead variables:** assigned and never read, or kept from an earlier
  version of the logic.
- Prefer one clean path over legacy flags or hybrid variants.

### Documentation
- **Missing:** a new file, module, service, topic, parameter, script,
  message field or public function that no doc mentions; a function or
  class without a docstring saying what it does and what its parameters
  mean.
- **Wrong references:** section numbers must point to the heading with that
  number and topic; `file:line` references must still be that line; paths
  and file names must exist; function, class, topic and parameter names must
  exist under that spelling.
- **Contradictions:** a doc statement the code does not do (e.g. "sent once"
  vs. a timer), two docs that disagree, a default value or measured number
  that changed, a description of behavior that was removed.
- **Lists of files and scripts** (layout tables, READMEs): every listed file
  exists, every new top-level file or script is listed.

### Comments
- **Describe the case:** a comment says what situation the code handles and
  why, not what the next line literally does. Rewrite comments that narrate
  syntax or restate the name.
- **Over-explaining:** history ("first we tried X"), long justification that
  belongs in the docs, the same explanation repeated in several places (keep
  it in one, point to it).
- **Leftovers:** commented-out code, TODOs that were done, references to
  removed variables, options or features, comments about an earlier version.
- **Missing:** a non-obvious constant, threshold, sign convention, unit or
  frame without a comment; a block whose purpose is not clear from names.

## 4. Mechanical cross-checks (run them, don't eyeball)

Use the ones that fit the scope, plus those the project file defines. They
are bash; run them with `bash -c` if the shell is zsh.

```bash
# File names mentioned in the docs exist (as a path or a file name in the repo)
files=$(git ls-files -co --exclude-standard)
grep -rhoE '`[A-Za-z0-9_./-]+\.[a-z]{1,5}`' --include='*.md' . | tr -d '`' | sort -u |
  while read -r f; do grep -qE "(^|/)${f//./\\.}$" <<< "$files" || echo "missing: $f"; done

# Section references vs. numbered headings
grep -rnE '^#{2,4} [0-9]+(\.[0-9]+)*' --include='*.md' .
grep -rnoE '[Ss]ection [0-9]+(\.[0-9]+)*|\([0-9]+\.[0-9]+\)' <files in scope>

# A removed or renamed name must be gone everywhere
git grep -n '<old name>'
```

Config keys, CLI options and similar names: compare where they are defined
(code), where they are set (config files) and where they are documented,
in both directions. Compare each default value or number quoted in the
docs with the code and the config.

## 5. Fix, settle, verify, mark, report

1. **Fix** what is clearly wrong: comments, docs, references, dead code,
   dead parameters and dependencies, simplifications without behavior
   change.
2. **Settle the open questions with the user, grilling-style.** Don't
   change these on your own: fixes that change behavior or results, touch
   tuned or production values, lie outside the work in scope or cannot be
   tested here, and anything where code and docs disagree and either could
   be the intended one.
   - Sort them into a decision tree: a question whose answer depends on
     another waits until that one is settled.
   - Ask the whole frontier (everything answerable now) in one round,
     numbered, each with the facts it rests on (`file:line`, what the code
     does vs. what the doc says) and your recommended answer. Use the
     multiple-choice question tool where it fits.
   - Wait for the answers, apply them, then ask the next round, until no
     question is open. Push back once if an answer contradicts something you
     found, then accept the user's decision.
   - "Leave it" or "later" settles a question too; list it under Open.
3. **Verify** what the fixes touch, with the project file's commands: build,
   tests, a short run of a changed program, syntax checks of scripts. Re-run
   the cross-checks. A local build can pass where a clean build (CI,
   container) fails, e.g. after removing a build dependency whose headers
   are still included somewhere: before removing one, check every header the
   target includes, recursively.
4. **Mark the review** once every fix is applied and verified and every
   question is settled, as the very last change:
   `bash <this plugin's directory>/scripts/mark_reviewed.sh`.
   Do not commit unless the user asked for it; the marker only allows it.
5. **Report**, grouped, each item with `file:line` as a link and one line
   on what was wrong and what changed:

   - Comments that did not match the code
   - Dead code / parameters / dependencies
   - Documentation (missing, wrong references, contradictions)
   - Open: what stays as it is after the questions, and why
   - Verified: what was built, run or checked, and what was not

   If a group has no findings, say so in one line; don't pad.

## Wording

Write comments and docs in the language and style of the surrounding file.
Keep them short and concrete; name units, frames and defaults where they
matter.