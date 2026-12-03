#!/bin/bash
# Build official tdlib/td at $TDLIB_COMMIT and pack a prefix archive.
# Telega links the shared tdjson library; static archives are not installed.
set -euo pipefail

: "${TDLIB_COMMIT:?}"
: "${TDLIB_VERSION:?}"

jobs="${CMAKE_BUILD_PARALLEL_LEVEL:-2}"
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

case "$(uname -s)" in
Darwin) platform=macos ;;
Linux) platform=linux ;;
*)
	echo "unsupported OS $(uname -s)" >&2
	exit 1
	;;
esac
arch=$(uname -m)
if [ "$arch" = aarch64 ]; then
	arch=arm64
fi
short=$(printf '%s' "$TDLIB_COMMIT" | cut -c1-9)
name="telega-tdlib-${TDLIB_VERSION}-${short}-${platform}-${arch}.tar.gz"
out="${root}/dist"
prefix="${work}/prefix"
mkdir -p "$out"

git clone --filter=blob:none --no-checkout https://github.com/tdlib/td.git "${work}/td"
git -C "${work}/td" fetch --depth 1 origin "$TDLIB_COMMIT"
git -C "${work}/td" checkout --detach FETCH_HEAD

# SplitSource.php rewrites CMakeLists.txt in the working directory.
(cd "${work}/td" && php SplitSource.php)

cmake_args=(
	-DCMAKE_BUILD_TYPE=Release
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5
	-DCMAKE_INSTALL_PREFIX="$prefix"
	-DTD_INSTALL_SHARED_LIBRARIES=ON
	-DTD_INSTALL_STATIC_LIBRARIES=OFF
	-DTD_ENABLE_JNI=OFF
	-DTD_ENABLE_LTO=OFF
	-DOPENSSL_ROOT_DIR="$(brew --prefix openssl@4)"
)
if [ "$platform" = macos ]; then
	cmake_args+=(-DCMAKE_INSTALL_NAME_DIR=@rpath)
	cmake_args+=(-DCMAKE_OSX_DEPLOYMENT_TARGET=14.0)
else
	zlib_lib="$(brew --prefix zlib)/lib"
	ssl_lib="$(brew --prefix openssl@4)/lib"
	cmake_args+=(-DZLIB_ROOT="$(brew --prefix zlib)")
	cmake_args+=("-DCMAKE_INSTALL_RPATH=${ssl_lib};${zlib_lib}")
	cmake_args+=(-DCMAKE_BUILD_WITH_INSTALL_RPATH=ON)
fi

cmake -S "${work}/td" -B "${work}/td/build" "${cmake_args[@]}"
cmake --build "${work}/td/build" --target tdjson --parallel "$jobs"
cmake --install "${work}/td/build"

python3 - "$prefix" <<'PY'
import pathlib, sys
prefix = pathlib.Path(sys.argv[1])
files = list((prefix / "lib/pkgconfig").glob("*.pc"))
if not files:
    raise SystemExit("tdjson install produced no pkg-config files")
for path in files:
    text = path.read_text()
    lines = []
    replaced = False
    for line in text.splitlines(keepends=True):
        if line.startswith("prefix="):
            lines.append("prefix=@@PREFIX@@\n")
            replaced = True
        else:
            lines.append(line)
    if not replaced:
        raise SystemExit(f"{path} has no prefix=")
    path.write_text("".join(lines))
PY

if [ "$platform" = macos ]; then
	lib=$(find "$prefix/lib" -name 'libtdjson.*.dylib' ! -type l -print)
	otool -L "$lib" | grep -q 'openssl@4' || {
		echo "tdjson is not linked to Homebrew OpenSSL" >&2
		otool -L "$lib" >&2
		exit 1
	}
else
	lib=$(find "$prefix/lib" -name 'libtdjson.so.*' ! -type l -print)
	ldd "$lib" | grep -q 'libssl' || {
		echo "tdjson is not linked to OpenSSL" >&2
		ldd "$lib" >&2
		exit 1
	}
fi

tar -C "$prefix" -czf "${out}/${name}" .
echo "wrote ${out}/${name}"
