# Updating Orbita

GitHub is the source of truth for Orbita. Land and test changes in the
repository first, then build signed releases from reviewed commits. Installed
copies update in place via Sparkle when an eligible release is available.

Use **Orbita → Check for Updates…** or **Settings → Updates**. On a
distribution build, Orbita checks the stable releases of this repository.
You can choose to have it check in the background and opt in separately to
automatically download and install new Orbita releases. Sparkle normally
installs an unattended update when the app quits, not while you use it.
A source commit alone is not an update. A local build without a signed feed can still check GitHub for stable release metadata on demand, or once a day while it is open if you enable background checks. It does not download the app archive or install anything.

Mole comes bundled with Orbita. Only maintainers update the bundled engine,
after reviewing upstream changes and running tests. Orbita does not download
Mole releases or execute scripts from GitHub.

## Preparing a signed distribution

Local builds without a signed release configuration deliberately disable
self-updates. To prepare an updater-enabled distribution:

1. Download the [official Sparkle 2.11.0 archive](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0).
   The build validates the pinned archive SHA-256 before embedding it.
2. On the authorized release Mac, use Sparkle's [key tooling](https://sparkle-project.org/documentation/)
   to provision the release signing key in the macOS Keychain. Pass only
   its Base64 public key as `ORBITA_UPDATE_PUBLIC_KEY`. Never commit or
   distribute the private key. Use a valid Apple **Developer ID Application**
   signing identity via `ORBITA_CODESIGN_IDENTITY`.
3. With the verified archive in `ORBITA_SPARKLE_ARCHIVE`, build into a
   fresh `BUNDLE`. Keep `CFBundleIdentifier` unchanged, increase
   `CFBundleVersion` for every release, and set the matching display version.
   Sign, notarize and staple the distribution through Apple before packaging.
4. Use Sparkle's `generate_appcast` with that same release key and the final
   notarized application archive. Keep the final archive bytes unchanged.
   Use the intended version-specific GitHub Release asset URLs in that
   generated feed. Confirm the channel contains the Sparkle bundle identifier
   `local.orbita.mac`. Keep an offline backup of the release key. Do not edit
   the signed appcast after generation.
5. The stable GitHub Release must include the signed update archive and the
   signed `appcast.xml` asset together. The app reads
   `https://github.com/golfettina/Orbita/releases/latest/download/appcast.xml`.
   Confirm stable discovery, an unsigned/tampered archive rejection, and an
   upgrade from the previous signed build on an isolated Mac before rollout.

The appcast is signed, and the download must pass Sparkle verification before
extraction. The app does not download or run code from the GitHub branch.
See the [maintainer checklist](MAINTAINERS.md) before publishing.

## Personal build on the enrolled Mac

The private, non-distribution profile uses `ORBITA_PERSONAL_UPDATE=1` with
the local Apple Development signing identity and a separate Sparkle signing
account in the macOS Keychain. It uses the official
HTTPS appcast and keeps verification before extraction, signed feed and
bundle identifier checks enabled. Automatic downloading/install is enabled
initially for this profile. Never distribute this
development-signed app as a public release. Public builds retain Developer ID
and notarization requirements, and auto-install remains opt-in.

## Local-use, no-cost Ed25519 channel (separate from public distribution)

For the owner's manually enrolled Macs without a Developer ID,
`ORBITA_PERSONAL_UPDATE=2` enables the **personal** channel. It requires
Sparkle 2.11.0 (the pinned archive), the dedicated public Ed25519 key,
and ad-hoc local code signing (`ORBITA_CODESIGN_IDENTITY=-`). The application
is not Apple-notarized and is not a public installer. Enrollment is a local
installation of a verified build on an authorized Mac, not an update to a
Developer ID or Apple Development-signed installation. No Gatekeeper
settings are changed.

The separate HTTPS `personal-updates` GitHub prerelease holds only
versioned, signed local-use archives and `appcast-personal.xml`. The repository
is public, so these assets must contain exclusively distributable source-built
code and no local data, credentials, or development certificates. The private
Ed25519 release key remains only in the release Mac's Keychain (dedicated
account `orbita-personal-fixed`). This profile requires signed feeds, a
matching bundle identifier, Ed25519 verification before extraction, and
no package updates. Stable public releases and their Developer ID
requirements are unchanged.

Build from a clean, reviewed and committed checkout (with Go on PATH):

```sh
ORBITA_SPARKLE_ARCHIVE=/path/to/Sparkle-2.11.0.tar.xz \
ORBITA_PERSONAL_OUTPUT=/path/to/new/output \
bash scripts/prepare-personal-release.sh
```

The script does not publish or install anything. It verifies the official
Sparkle archive before using its tools, obtains the existing public key
from Keychain, builds and validates the app, creates a versioned ZIP,
generates the signed personal feed and verifies both signatures. Review
all generated artifacts and test an upgrade before uploading the ZIP
**first**, then the feed, to the dedicated prerelease. Keep older archive
assets when needed; never overwrite a versioned archive after signing.
The local app updates only from this signed feed. A new source-only stable
release does not invalidate it. If the private key is lost, the owner's
Macs require re-enrollment with a new verified local build. Never place
private signing material in the repository or release files.
