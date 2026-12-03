#!/bin/bash
# Print the TDLib commit Telega's server image builds, as shell assignments:
# version, commit, tag, release_exists (true/false).
set -euo pipefail

dockerfile=$(curl -fsSL https://raw.githubusercontent.com/zevlg/telega.el/master/etc/Dockerfile)
version=$(printf '%s\n' "$dockerfile" | sed -n 's/^ARG tdlib_version=v\{0,1\}\([^[:space:]]*\).*/\1/p')
branch=$(printf '%s\n' "$dockerfile" | sed -n 's/^ARG tdlib_branch=\([^[:space:]]*\).*/\1/p')
version=${version%%$'\n'*}
branch=${branch%%$'\n'*}
if [ -z "$version" ] || [ -z "$branch" ]; then
	echo "etc/Dockerfile has no tdlib_version or tdlib_branch" >&2
	exit 1
fi

commit=$(gh api "repos/tdlib/td/commits/${branch}" --jq .sha)
if [ -z "$commit" ] || [ "$commit" = "null" ]; then
	echo "tdlib/td has no commit for ${branch}" >&2
	exit 1
fi
short=$(printf '%s' "$commit" | cut -c1-9)
tag="v${version}-${short}"

release_exists=false
if gh release view "$tag" --repo "${GITHUB_REPOSITORY:-cat-emacs/telega-tdlib}" --json tagName >/dev/null 2>&1; then
	names=$(gh release view "$tag" --repo "${GITHUB_REPOSITORY:-cat-emacs/telega-tdlib}" --json assets --jq '.assets[].name')
	macos="telega-tdlib-${version}-${short}-macos-arm64.tar.gz"
	linux="telega-tdlib-${version}-${short}-linux-x86_64.tar.gz"
	if printf '%s\n' "$names" | grep -qx "$macos" && printf '%s\n' "$names" | grep -qx "$linux"; then
		release_exists=true
	else
		echo "release ${tag} exists but is missing ${macos} or ${linux}" >&2
		exit 1
	fi
fi

printf 'version=%s\n' "$version"
printf 'commit=%s\n' "$commit"
printf 'short=%s\n' "$short"
printf 'tag=%s\n' "$tag"
printf 'release_exists=%s\n' "$release_exists"
