#!/bin/bash
# PreToolUse hook for the code-docs-review plugin: blocks `git commit`
# unless the code-docs-review skill reviewed exactly the current working
# tree of the repository the commit goes to (marker in its git dir ==
# tree_hash.sh). Reads the hook input (JSON) on stdin. Other commands, and
# commits outside a git repository, pass. Exit 2 blocks; stderr goes to
# the agent.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# Prints the directory the commit runs in, or exits 1 if the command is not
# a `git commit`. The directory follows the hook's cwd, a `cd <dir>` before
# the commit and `git -C <dir>`.
dir=$(python3 -c '
import json, os, re, sys
data = json.load(sys.stdin)
cmd = data.get("tool_input", {}).get("command", "")
m = re.search(r"(^|[\s;&|(])git((?:\s+-[cC]\s+\S+|\s+--?[\w-]+(?:=\S+)?)*)\s+commit(\s|$)", cmd)
if not m:
    sys.exit(1)
d = data.get("cwd") or os.environ.get("OPENCODE_PROJECT_DIR") or "."
for c in re.findall(r"(?:^|[;&|(]\s*)cd\s+(\"[^\"]+\"|\x27[^\x27]+\x27|\S+)", cmd[:m.start() + 1]):
    d = os.path.join(d, os.path.expanduser(c.strip("\"\x27")))
opt = re.search(r"-C\s+(\S+)", m.group(2))
if opt:
    d = os.path.join(d, os.path.expanduser(opt.group(1).strip("\"\x27")))
print(d)
') || exit 0

cd "$dir" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
marker=$(git rev-parse --git-path code-docs-review.ok)
current=$(bash "$here/tree_hash.sh")
if [ -f "$marker" ] && [ "$(cat "$marker")" = "$current" ]; then
  exit 0
fi
echo "Commit blocked: run the code-docs-review skill on the current changes of $(git rev-parse --show-toplevel) first (no review yet, or files changed since the last one). It records the review when it is done." >&2
exit 2