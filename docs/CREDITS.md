# Credits and source provenance

Orbita is independently maintained by [@golfettina](https://github.com/golfettina). It uses its own name, icon and interface, and is not endorsed by Mole. Mole for Mac is a separate proprietary app.

- **Mole scripts:** based on the open-source [Mole CLI at c310584d](https://github.com/tw93/Mole/tree/c310584d33a034fb3456ee48da5e4e772cc62fce) by tw93 and contributors. Orbita modifies bin/clean.sh, bin/optimize.sh, bin/slim.sh and lib/clean/project.sh for graphical previews, user permissions and selected paths (13 December 2026). All other vendored files match that revision. The source checkout retains upstream notices, license and trademark policy in Vendor/.
- **Status monitor:** build.sh compiles the monitor from the Go source included here, verified against [Mole V1.77.0, commit 93c4541](https://github.com/tw93/Mole/tree/93c4541fecc7d2e0f1e4c590498de37b84ad42aa). Historical local preview builds used a precompiled [Mole V1.77.0](https://github.com/tw93/Mole/releases/tag/V1.77.0) monitor; that executable is not in this repository.
- **Sensors:** some Apple M4 sensor identifiers were checked against [Stats](https://github.com/exelban/stats).
- **Screenshots:** captured from Orbita’s interface, using demo data in the menu. No reference project artwork is included.

Orbita is licensed under [GPL-3.0](../LICENSE). Keep copyright and modification notices with the source and provide the matching source for public releases.
