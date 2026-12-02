#!/usr/bin/env bash
# Regression test for the "Update formula" step in
# .github/workflows/update-formula.yml: the transform that rewrites the
# version line and each platform's url/sha256 pair in Formula/rook.rb from the
# release's asset digests.
#
# It extracts the real step's shell body from the workflow file (dedented as
# GitHub Actions does, minus only the `FORMULA=` assignment so a copy can be
# patched) and runs it against a copy of the shipping formula. VERSION and
# RELEASE_JSON reach the body through the environment, as the step's `env:`
# entries do in the workflow.
#
# Usage: scripts/test-formula-patch.sh (needs node_modules: npm ci --ignore-scripts)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKFLOW="$REPO_ROOT/.github/workflows/update-formula.yml"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

FAIL=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; FAIL=1; }

TRANSFORM="$(awk '
  /- name: Update formula/ { instep=1; next }
  instep && /run: \|/ { inrun=1; next }
  inrun {
    if ($0 ~ /^[[:space:]]*$/) { print ""; next }
    match($0, /^ */); ind = RLENGTH
    if (base == 0) base = ind
    if (ind < base) exit
    print substr($0, base + 1)
  }
' "$WORKFLOW" | grep -vE '^FORMULA="')"
if ! printf '%s' "$TRANSFORM" | grep -q 'sha256:'; then
  echo "FATAL: could not extract the 'Update formula' step from $WORKFLOW" >&2
  exit 2
fi

TAGS="darwin-arm64 darwin-x64 linux-arm64 linux-x64"
VERSION="9.9.9"

# release_json FILE [SKIP_TAG]: a release with a digest for every tag but SKIP_TAG.
release_json() {
  python3 - "$1" "$VERSION" "${2:-}" <<'PY'
import json, sys
path, version, skip = sys.argv[1:4]
tags = ["darwin-arm64", "darwin-x64", "linux-arm64", "linux-x64"]
assets = [{"name": f"rook-{version}-{t}.tar.gz", "digest": "sha256:" + str(i) * 64}
          for i, t in enumerate(tags, 1) if t != skip]
json.dump({"assets": assets}, open(path, "w"))
PY
}

# run_transform FORMULA RELEASE_JSON: runs the step body from the repo root,
# where it finds scripts/check-formula-version.mjs.
run_transform() {
  (cd "$REPO_ROOT" && FORMULA="$1" VERSION="$VERSION" RELEASE_JSON="$2" bash -e -c "$TRANSFORM") 2>&1
}

# (a) The shipping formula: the version line and all four pairs change, nothing else.
cp "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/a.rb"
release_json "$WORKDIR/a.json"
if OUT="$(run_transform "$WORKDIR/a.rb" "$WORKDIR/a.json")"; then
  ok=1
  grep -qxF "  version \"$VERSION\"" "$WORKDIR/a.rb" || ok=0
  i=1
  for tag in $TAGS; do
    grep -qF "url \"https://github.com/LambdaTest/rook/releases/download/v$VERSION/rook-$VERSION-$tag.tar.gz\"" "$WORKDIR/a.rb" || ok=0
    grep -qF "sha256 \"$(printf "$i%.0s" $(seq 64))\"" "$WORKDIR/a.rb" || ok=0
    i=$((i + 1))
  done
  changed="$(diff "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/a.rb" | grep -c '^>' || true)"
  [ "$changed" -eq 9 ] || ok=0
  ruby -c "$WORKDIR/a.rb" >/dev/null || ok=0
  if [ "$ok" -eq 1 ]; then
    pass "(a) version and all four url/sha256 pairs patched, nothing else changed, valid Ruby"
  else
    fail "(a) shipping formula patched wrongly ($changed changed lines, expected 9):
$(diff "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/a.rb" || true)"
  fi
else
  fail "(a) the transform failed on the shipping formula: $OUT"
fi

# (b) A release missing one platform's digest is refused and nothing changes.
cp "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/b.rb"
release_json "$WORKDIR/b.json" linux-arm64
if OUT="$(run_transform "$WORKDIR/b.rb" "$WORKDIR/b.json")"; then
  fail "(b) a release with no linux-arm64 digest was accepted"
elif ! cmp -s "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/b.rb"; then
  fail "(b) a refused update still changed the formula"
elif ! printf '%s' "$OUT" | grep -q "no sha256 for rook-$VERSION-linux-arm64.tar.gz"; then
  fail "(b) the refusal does not name the missing asset: $OUT"
else
  pass "(b) a missing digest is refused and the formula is unchanged"
fi

# (c) A formula whose layout drifted (one platform block gone) is refused.
python3 - "$REPO_ROOT/Formula/rook.rb" "$WORKDIR/c.rb" <<'PY'
import re, sys
src = open(sys.argv[1]).read()
out = re.sub(r'\n +on_intel do\n +url "[^"]*darwin-x64[^"]*"\n +sha256 "[^"]*"\n +end', "", src)
assert out != src
open(sys.argv[2], "w").write(out)
PY
cp "$WORKDIR/c.rb" "$WORKDIR/c.orig.rb"
release_json "$WORKDIR/c.json"
if OUT="$(run_transform "$WORKDIR/c.rb" "$WORKDIR/c.json")"; then
  fail "(c) a formula with no darwin-x64 pair was patched anyway"
elif ! cmp -s "$WORKDIR/c.orig.rb" "$WORKDIR/c.rb"; then
  fail "(c) a refused update still changed the formula"
elif ! printf '%s' "$OUT" | grep -q "0 url/sha256 pairs for darwin-x64"; then
  fail "(c) the refusal does not name the platform: $OUT"
else
  pass "(c) a drifted formula is refused and left unchanged"
fi

echo
if [ "$FAIL" -ne 0 ]; then
  echo "=== formula-patch transform test: FAILED ==="
  exit 1
fi
echo "=== formula-patch transform test: PASSED ==="
