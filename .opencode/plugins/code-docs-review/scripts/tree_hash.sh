#!/bin/bash
# Prints a hash of the whole working tree of the git repository containing
# the current directory: tracked and untracked files, honoring .gitignore,
# independent of what is staged. mark_reviewed.sh stores it after a review;
# require_review.sh compares it before a commit.
set -e
cd "$(git rev-parse --show-toplevel)"
# Scratch index in the git dir, overwritten on every call; it starts as a
# copy of the real index so unchanged files are not hashed again.
index=$(git rev-parse --git-path code-docs-review.index)
real=$(git rev-parse --git-path index)
if [ -f "$real" ]; then cp -f "$real" "$index"; fi
GIT_INDEX_FILE=$index git add -A
GIT_INDEX_FILE=$index git write-tree