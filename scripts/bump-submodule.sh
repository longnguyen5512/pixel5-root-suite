#!/usr/bin/env bash
# bump-submodule.sh — move one or more submodules to the tip of whatever
# branch they already track, commit the pointer bump in the containing
# repo, and push it.
#
# Usage (run from this repo's root):
#   scripts/bump-submodule.sh <path> [<path> ...]
#   scripts/bump-submodule.sh all
#
# <path> is one of the paths in .gitmodules (306kernels-redbull, BRENE, ...).
# If a path has its own .gitmodules (currently just Pixelify-Next, for its
# nested mosey-p8a), that nested submodule is bumped and committed first,
# one level down, so the commit made here for the outer path already
# contains it. Don't pass a compound path like "Pixelify-Next/mosey-p8a"
# directly: this repo's tree has no entry for it (only for "Pixelify-Next"
# as a whole), so there would be nothing to diff against and the needed
# commit would be silently skipped.
#
# Every submodule's checked-out branch already has an upstream configured
# (set once when it was added: `git -C <path> branch --set-upstream-to=...`).
# This never changes that or picks a remote by guessing - it reads @{u} and
# fast-forwards to exactly that, so a submodule whose checkout has diverged
# from it (unpushed local commits, a force-push upstream) stops the script
# with an error instead of silently merging or rewriting anything.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

repo_root=$(git rev-parse --show-toplevel) || die "not inside a git repo"
cd "$repo_root"

list_submodules() {
	git config -f .gitmodules --get-regexp '\.path$' 2>/dev/null | awk '{print $2}'
}

bump_one() {
	local path="$1"
	[ -e "$path/.git" ] || { echo "-- $path: not checked out, skipping"; return 0; }

	# $path may have its own nested submodules (its own .gitmodules): bump
	# those first, inside $path's own repo, so the commit below for $path
	# already contains them.
	if [ -f "$path/.gitmodules" ]; then
		local nested
		nested=$(cd "$path" && git config -f .gitmodules --get-regexp '\.path$' 2>/dev/null | awk '{print $2}') || true
		if [ -n "$nested" ]; then
			( cd "$path" && while IFS= read -r n; do "$repo_root/scripts/bump-submodule.sh" "$n"; done <<<"$nested" )
		fi
	fi

	local upstream remote remote_branch
	upstream=$(git -C "$path" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) \
		|| die "$path: its checked-out branch has no upstream (@{u}) configured - set one with 'git -C $path branch --set-upstream-to=<remote>/<branch>'"
	remote=${upstream%%/*}
	remote_branch=${upstream#*/}

	git -C "$path" fetch "$remote" "$remote_branch"
	git -C "$path" merge --ff-only "$upstream"

	if git diff --quiet -- "$path"; then
		echo "-- $path: already at the commit recorded here ($(git -C "$path" rev-parse --short HEAD))"
		return 0
	fi

	local new_sha
	new_sha=$(git -C "$path" rev-parse --short HEAD)
	git add "$path"
	git commit -q \
		-m "chore(submodules): bump $path to $new_sha" \
		-m "Co-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>"

	local self_branch self_upstream
	self_branch=$(git rev-parse --abbrev-ref HEAD)
	self_upstream=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) \
		|| die "this repo's checked-out branch has no upstream (@{u}) configured"
	git push "${self_upstream%%/*}" "$self_branch"
	echo "-- $path: bumped to $new_sha (pushed)"
}

[ $# -ge 1 ] || die "usage: $0 <path>|all [<path> ...]"

targets=("$@")
if [ "${targets[0]}" = all ]; then
	# Not mapfile/readarray: macOS ships bash 3.2, which lacks both.
	targets=()
	while IFS= read -r line; do targets+=("$line"); done < <(list_submodules)
fi

for t in "${targets[@]}"; do
	bump_one "$t"
done
