#!/bin/bash
# Point cat-emacs/tap at the archives published for $TDLIB_COMMIT.
set -euo pipefail

: "${TDLIB_VERSION:?}"
: "${TDLIB_COMMIT:?}"
: "${MACOS_SHA:?}"
: "${LINUX_SHA:?}"

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
: "${TAP_DIR:?}"
short=$(printf '%s' "$TDLIB_COMMIT" | cut -c1-9)
tag="v${TDLIB_VERSION}-${short}"
tap_dir=$TAP_DIR
formula="${tap_dir}/Formula/telega-tdlib.rb"
current=""
if [ -f "$formula" ]; then
	current=$(cat "$formula")
fi

revision=0
if [ -n "$current" ] && printf '%s\n' "$current" | grep -q "$TDLIB_COMMIT"; then
	echo "tap formula already pins ${TDLIB_COMMIT}"
else
	old_version=$(printf '%s\n' "$current" | sed -n 's/^  version "\([^"]*\)"/\1/p')
	old_revision=$(printf '%s\n' "$current" | sed -n 's/^  revision \([0-9][0-9]*\)/\1/p')
	old_version=${old_version%%$'\n'*}
	old_revision=${old_revision%%$'\n'*}
	if [ -n "$old_version" ] && [ "$old_version" = "$TDLIB_VERSION" ]; then
		revision=$(( ${old_revision:-0} + 1 ))
	fi
	python3 "${root}/script/render-formula.py" \
		"$TDLIB_VERSION" "$revision" "$TDLIB_COMMIT" \
		"$MACOS_SHA" "$LINUX_SHA" "$formula"
fi

python3 - "$tap_dir" <<'PY'
import pathlib, sys
root = pathlib.Path(sys.argv[1])
workflow = root / ".github/workflows/test.yml"
text = workflow.read_text()
if "cat-emacs/tap/telega-tdlib" not in text:
    install = "brew install cat-emacs/tap/android-project cat-emacs/tap/compose-preview"
    test = "brew test cat-emacs/tap/compose-preview"
    if install not in text or test not in text:
        raise SystemExit("test.yml no longer matches script/update-tap.sh")
    text = text.replace(install, install + " cat-emacs/tap/telega-tdlib", 1)
    text = text.replace(test, test + "\n          brew test cat-emacs/tap/telega-tdlib", 1)
    workflow.write_text(text)
readme = root / "README.md"
if "cat-emacs/telega-tdlib" not in readme.read_text():
    readme.write_text(readme.read_text().rstrip() + """

## telega-tdlib

Prebuilt TDLib shared library. The commit and the archives come from
https://github.com/cat-emacs/telega-tdlib. This tap only installs them.
""")
PY

echo "updated ${tap_dir} for ${tag}"
