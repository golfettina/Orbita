# Build Orbita locally

Use an Apple silicon Mac with Apple’s command-line development tools (Swift, clang and codesign) Python 3 and [Go 1.26](https://go.dev/dl/). The first build fetches the pinned Go dependencies and compiles the bundled status monitor from the Sources directory. Orbita’s local build has been tested on an M4 Mac; the minimum supported operating system has not yet been established.

From the root of the **source checkout** (not a documentation-only archive):

    bash build.sh
    open Orbita.app

The build produces an ad-hoc signed app for local development. It is not a Developer ID–signed or notarized distribution. For everyday use, quit the development copy, move the built app to Applications and launch it there. Preserve any existing installation you still need.

Run the included activity tests from the checkout:

    bash Tests/run.sh

For changes to permissions, deletion, disk analysis or updates, use disposable fixtures and verify the corresponding interface flow before release. See [release preparation](MAINTAINERS.md) and [credits](CREDITS.md).
