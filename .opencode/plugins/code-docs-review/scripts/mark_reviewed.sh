#!/bin/bash
# Records that the current working tree of this repository was reviewed:
# writes its hash (tree_hash.sh) to <git dir>/code-docs-review.ok, which
# require_review.sh accepts for `git commit`. Run it as the last step of a
# code-docs-review, never without one.
set -e
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$(git rev-parse --show-toplevel)"
bash "$here/tree_hash.sh" > "$(git rev-parse --git-path code-docs-review.ok)"
echo "Review recorded for $(pwd)"