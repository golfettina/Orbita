<p align="center"><img src="docs/images/icon.png" width="88" alt="Orbita app icon"></p>
<h1 align="center">Orbita</h1>
<p align="center">See what takes up space. Review what to remove. Keep an eye on your Mac.</p>
<p align="center"><a href="#get-started">Get started</a> · <a href="#menu-bar">Menu bar</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="docs/UPDATES.md">Updates</a> · <a href="README.it.md">Italiano</a></p>

![Orbita’s Cleanup screen showing the categories checked by a scan](docs/images/cleanup.png)

Orbita is a free, independent macOS utility for cleanup, storage analysis and system monitoring. It provides its own interface and uses parts of the open-source [Mole CLI](https://github.com/tw93/Mole). It is not the official Mole for Mac app.

| Open | What you can do |
| --- | --- |
| **Cleanup** | Find caches, logs and installers. Review file paths and select what to move to Trash. |
| **Apps** | Inspect installed apps and related files; choose what to include when removing an app. |
| **Optimize** | Preview supported maintenance tasks, run them and review what changed. |
| **Analyze** | Browse a visual map of selected areas of your disk to see which folders take up space. |
| **Status** | Check CPU, GPU, memory, storage, network and the busiest processes. Battery and temperatures depend on your hardware. |

In Analyze, swipe horizontally with two fingers or use the arrows to go back or forward through folder history. The gesture does not switch sections. Hover over an item to see its size. Shift-click selects a range, Command-click toggles individual items, and the context menu can send the selection to Trash after review.

## Get started

**Tested on Apple silicon (M4).** Intel support and the minimum macOS version have not been verified. Orbita starts in Italian when Italian is your preferred system language, and in English otherwise. You can change it in Orbita settings.

There is no public installer yet. For a local developer build, use the [build guide](docs/BUILD.md). If you already have a trusted Orbita ZIP, extract it, drag **Orbita.app** into **Applications**, and open that copy. The app does not require a separate installation of Mole or Homebrew.

**Using an assistant?** Copy this message:

> Help me install Orbita using the official instructions in this repository’s llms.txt. Verify the source and build first. Ask me before granting macOS permissions, and stop after opening Orbita without running a cleanup.

The [assistant guide](llms.txt) also explains what to do if a public build is not available.

## Menu bar

Choose **Add to Menu Bar** at first launch, or enable it later in Orbita settings. After you consent, Orbita opens macOS System Settings so you can finish setup. If the icon still does not appear, quit Orbita and relaunch the copy in **Applications**. If you use a menu-bar manager, check its hidden items.

<img src="docs/images/menu-bar.png" width="300" alt="Orbita menu-bar panel with system metrics, top processes and quick actions">

*Screenshots from Orbita. System metrics and process names in the menu preview are sample data.*

## Safety and privacy

Start with a scan or preview. Orbita shows paths before standard cleanup and removal actions; its history records operations and can offer restoration for eligible items moved to Trash. Some advanced operations cannot be undone. Read the confirmation and back up anything important.

Monitoring and file analysis run on your Mac. Full Disk Access is optional and is intended for scans that need access to protected locations. The Orbita update check contacts GitHub but does not send scan results. Automatic installation is opt-in and accepts signed Orbita releases only. See [permissions and file handling](docs/SAFETY.md) and [security reporting](SECURITY.md).

## Updates

Use **Orbita → Check for Updates…** or **Settings → Updates** to check for signed Orbita releases. You can opt in to automatic updates. Mole is updated with Orbita, not separately. Local builds without a signed release feed cannot self-update. See [Updates](docs/UPDATES.md).

## Contribute and credits

See [Contributing](CONTRIBUTING.md) to report bugs or propose changes. Orbita is maintained by [@golfettina](https://github.com/golfettina) and licensed under [GPL-3.0](LICENSE). Thanks to [tw93 and the Mole contributors](https://github.com/tw93/Mole) for the open-source engine. See [Credits and upstream sources](docs/CREDITS.md).
