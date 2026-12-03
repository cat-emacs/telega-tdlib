# telega-tdlib

Builds the official [TDLib](https://github.com/tdlib/td) commit named by Telega's `etc/Dockerfile` and publishes the shared `tdjson` library. This is not a fork.

The release workflow reads `tdlib_version` and `tdlib_branch` from [zevlg/telega.el](https://github.com/zevlg/telega.el) `master`. When that pin changes, it builds macOS arm64 and Linux x86_64 archives, tags a release `v<version>-<commit>`, and updates `Formula/telega-tdlib.rb` in [cat-emacs/homebrew-tap](https://github.com/cat-emacs/homebrew-tap). The tap commit uses the `TAP_DEPLOY_KEY` deploy key. A run whose release already exists only refreshes the formula if it does not yet name that commit.

`homebrew-tap` stores the formula and installs it in the existing formula test. It does not choose the commit or compile TDLib.
