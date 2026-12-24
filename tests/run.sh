#!/usr/bin/env bash
# Runs every tests/*.spec.luau with the Luau CLI (`luau`, installed by `rokit install`).
# Each spec names the module it tests on a line like:  -- source: src/client/TouchGesture.luau
# and may name more modules it needs on lines like:      -- with: src/shared/Config.luau
# The runner glues  SRC = <that file>, WITH = { [path] = <file> }, tests/lib.luau and the spec  into one script.
set -u
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0
for spec in tests/*.spec.luau; do
	src=$(sed -n 's/^-- source: //p' "$spec" | head -1)
	echo "== $spec ($src)"
	if [ ! -f "$src" ]; then
		echo "  FAIL: source file '$src' not found"
		failed=1
		continue
	fi
	out="$tmp/$(basename "$spec")"
	{
		echo 'local SRC = [=====['; cat "$src"; echo ']=====]'
		echo 'local WITH = {}'
		for w in $(sed -n 's/^-- with: //p' "$spec"); do
			[ -f "$w" ] || { echo "error('with: file $w not found')"; continue; }
			echo "WITH[\"$w\"] = [=====["; cat "$w"; echo ']=====]'
		done
		cat tests/lib.luau; cat "$spec"
	} > "$out"
	# results go to stdout; a failing spec's error goes to stderr, shown after its results
	if ! luau "$out" 2>"$tmp/stderr"; then
		failed=1
		sed 's/^/  /' "$tmp/stderr"
	fi
done
if [ "$failed" -eq 0 ]; then echo "ALL TESTS PASSED"; else echo "SOME TESTS FAILED"; exit 1; fi
