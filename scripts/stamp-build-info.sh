#!/bin/sh
# Xcode build phase: records which commit a build came from in Contents/Resources/BuildInfo.plist,
# so About and the launch log can tell builds apart. Dev builds all have CFBundleVersion 1
# (only releases get a UTC build number, which Sparkle compares), so the commit is what tells
# one dev build from another.
#   CuratorGitCommit  short hash, "-dirty" with uncommitted changes, or "unknown" without git
# The file is this phase's declared output, so Xcode signs the app after it. It's rewritten
# only when the commit changes, so unchanged builds stay up to date.
set -eu
out="$SCRIPT_OUTPUT_FILE_0"
commit=unknown
if git -C "$SRCROOT" rev-parse --git-dir >/dev/null 2>&1; then
    commit="$(git -C "$SRCROOT" rev-parse --short HEAD)"
    git -C "$SRCROOT" diff --quiet HEAD -- 2>/dev/null || commit="$commit-dirty"
fi
current="$(/usr/libexec/PlistBuddy -c 'Print :CuratorGitCommit' "$out" 2>/dev/null || true)"
if [ "$current" != "$commit" ]; then
    rm -f "$out"
    /usr/libexec/PlistBuddy -c "Add :CuratorGitCommit string $commit" "$out" >/dev/null
fi
echo "Build info: $commit"
