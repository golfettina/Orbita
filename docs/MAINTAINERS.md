# GitHub setup and first release

## Repository profile

- **Name:** Orbita
- **About:** A macOS utility for disk cleanup, app management and system monitoring. Review files before removing them.
- **Topics:** macos, swift, appkit, disk-cleanup, system-monitor, apple-silicon, open-source
- Enable Issues. GitHub reads the included templates, contribution guide, license and security policy. Use Orbita artwork for the social preview. Set a website only once it exists.

## Before publishing the source

1. Stage only active source, localization, build scripts, tests and required assets. Keep old builds, ZIP/IPA archives, private logs, recordings, local preferences and the old planet artwork out.
2. Pin the exact Mole script revision and document each downstream patch. Verify the source and build recipe for every bundled executable, including the status monitor. Retain all upstream notices. No need to duplicate Mole’s Git history.
3. Build from a clean checkout. Test onboarding, permissions, menu-bar visibility from Applications, switching languages and manual/automatic checks. Use disposable files to test preview, Trash and restore.
4. Verify README rendering and issue templates on GitHub. Enable private vulnerability reporting.

## Before publishing a binary

1. Tag matching source, document how to rebuild, sign with Developer ID, notarize with Apple and verify the download on a separate Mac.
2. Publish the release notes, verified ZIP, checksum and corresponding source. Add the Releases link after confirming the actual download. Do not add a badge that points to a nonexistent workflow.
3. Configure and verify the signed update feed before advertising automatic installation. Never have Orbita run upstream scripts solely because a new Mole tag appeared.

See [Updates](UPDATES.md) for what works now.

The optional owner's local-use Ed25519 channel is separately documented in
[Updates](UPDATES.md). It is not a Developer ID/notarized public installer;
do not attach personal binaries to the stable public release. Review its
versioned artifacts and signature checks before updating its separate
prerelease.
