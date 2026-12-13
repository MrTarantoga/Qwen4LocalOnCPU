# Template: `.opencode/code-docs-review.md`

Copy this to `.opencode/code-docs-review.md` in the repository and fill it in.
The code-docs-review skill reads it at the start of every review. Keep it
short: only what someone new to the project would not find in a minute.

```markdown
# code-docs-review: <project>

## Docs
- Main documentation: <path>, structure (e.g. numbered sections `## N.`,
  a layout table of all top-level files in section 1)
- Other places with docs: file headers, docstrings, config comments,
  script headers, ...

## Leave out
- <paths that are generated, vendored or data>

## Verify
- Build: `<command>`
- Tests: `<command>`
- Quick run of a changed program: `<command>`
- Syntax checks: `python3 -m py_compile <file>`, `bash -n <script>`

## Cross-checks
- <e.g. parameters declared in code vs. set in config vs. named in docs,
  with the commands that list each side>

## Wording rules
- <project conventions, e.g. "parameter name with its default in
  parentheses", terms to use or avoid>

## Known pitfalls
- <things a past review missed, so the next one checks them>
```