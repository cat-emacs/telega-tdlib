# telega-tdlib

Builds the official [TDLib](https://github.com/tdlib/td) commit named by Telega's `etc/Dockerfile` and publishes the shared `tdjson` library. This is not a fork.

The release workflow reads `tdlib_version` and `tdlib_branch` from [zevlg/telega.el](https://github.com/zevlg/telega.el) `master`. When that pin changes, it builds macOS arm64 and Linux x86_64 archives and tags a release `v<version>-<commit>`. A release that already has both archives is left as it is.

[cat-emacs/homebrew-tap](https://github.com/cat-emacs/homebrew-tap) does not choose the commit or compile TDLib. Its sync workflow reads the latest release here, writes `Formula/telega-tdlib.rb`, and installs that formula. Deploy keys are disabled on the tap, so the formula commit happens there with the tap's own token.
