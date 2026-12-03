#!/usr/bin/env python3
"""Write Formula/telega-tdlib.rb. Checksums come from the release archives."""

import pathlib
import sys

FORMULA = """class TelegaTdlib < Formula
  desc "TDLib JSON library pinned to the commit Telega builds"
  homepage "https://github.com/cat-emacs/telega-tdlib"
  version "@@VERSION@@"
  license "BSL-1.0"
@@REVISION@@
  depends_on "openssl@4"

  # url, version, and checksums are written from cat-emacs/telega-tdlib releases.
  # The archive is official tdlib/td at the commit from telega's etc/Dockerfile.
  # commit @@COMMIT@@
  on_macos do
    on_arm do
      url "@@BASE@@/telega-tdlib-@@VERSION@@-@@SHORT@@-macos-arm64.tar.gz"
      sha256 "@@MACOS_SHA@@"
    end
  end

  on_linux do
    on_intel do
      url "@@BASE@@/telega-tdlib-@@VERSION@@-@@SHORT@@-linux-x86_64.tar.gz"
      sha256 "@@LINUX_SHA@@"
    end

    depends_on "zlib"
  end

  def install
    prefix.install Dir["*"]
    # The prebuilt library loads these at runtime.
    formula_opt_lib("openssl@4")
    formula_opt_lib("zlib") if OS.linux?

    Dir[lib/"pkgconfig/*.pc"].each do |pc|
      inreplace pc, "@@PREFIX@@", prefix
    end
    inreplace lib/"pkgconfig/tdjson.pc",
              /^Libs: .*$/,
              "Libs: -L${prefix}/lib -Wl,-rpath,${prefix}/lib -ltdjson"

    dylibs = lib.glob("libtdjson.*.dylib").reject(&:symlink?)
    return if dylibs.empty?

    odie "expected one tdjson dylib" if dylibs.length != 1
    change_dylib_id dylibs.fetch(0), dylibs.fetch(0).to_s
  end

  test do
    (testpath/"check.cpp").write <<~CPP
      #include "td/telegram/td_json_client.h"
      #include <iostream>

      int main() {
        void* client = td_json_client_create();
        if (!client) return 1;
        std::cout << "Client created";
        return 0;
      }
    CPP
    system ENV.cxx, "check.cpp", "-std=c++17", "-I#{include}", "-L#{lib}",
           "-Wl,-rpath,#{lib}", "-ltdjson", "-o", "check"
    assert_match "Client created", shell_output("./check")
  end
end
"""


def main() -> None:
    version, revision, commit, macos_sha, linux_sha, dest = sys.argv[1:]
    short = commit[:9]
    tag = f"v{version}-{short}"
    base = f"https://github.com/cat-emacs/telega-tdlib/releases/download/{tag}"
    revision_line = f"  revision {revision}\n" if int(revision) > 0 else ""
    text = (
        FORMULA.replace("@@VERSION@@", version)
        .replace("@@REVISION@@\n", revision_line)
        .replace("@@BASE@@", base)
        .replace("@@SHORT@@", short)
        .replace("@@MACOS_SHA@@", macos_sha)
        .replace("@@LINUX_SHA@@", linux_sha)
        .replace("@@COMMIT@@", commit)
    )
    path = pathlib.Path(dest)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


if __name__ == "__main__":
    main()
