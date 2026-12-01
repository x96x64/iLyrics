#!/bin/sh
# Stage a built ilyrics and produce the macOS arm64 platform wheel (docs/releasing.md).
# Usage: packaging/package.sh VERSION BINARY OUTDIR
set -eu
version=$1 binary=$2 out=$3
root=$(cd "$(dirname "$0")/.." && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/bin" "$stage/share/ilyrics" "$out"
out=$(cd "$out" && pwd)
install -m 755 "$binary" "$stage/bin/ilyrics"
# Remove local symbols (about 1 MB) and re-sign ad hoc, since Apple silicon refuses to run an unsigned binary.
strip -x "$stage/bin/ilyrics"
codesign --force --sign - "$stage/bin/ilyrics"
cp -R "$root/share/ilyrics/templates" "$stage/share/ilyrics/"
python3 "$root/packaging/build_wheel.py" "$stage" "$version" "$out" >/dev/null
ls "$out"
