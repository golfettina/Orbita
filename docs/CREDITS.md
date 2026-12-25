# Credits and source provenance

Orbita is independently maintained by [@golfettina](https://github.com/golfettina). It uses its own name, icon and interface, and is not endorsed by Mole. Mole for Mac is a separate proprietary app.

- **Mole scripts:** based on the open-source [Mole CLI V1.78.0, commit 4dd5c5a](https://github.com/tw93/Mole/tree/4dd5c5a7cd04e9e3d9f1d7a4c912fc546a0b938b) by tw93 and contributors. Orbita modifies bin/clean.sh, bin/optimize.sh, bin/slim.sh and lib/clean/project.sh for graphical previews, user permissions and selected paths. All other vendored files match that revision. Upstream notices, license and trademark policy remain in Vendor/.
- **Status monitor:** build.sh compiles the bundled Go monitor from the unmodified [Mole V1.78.0 status source](https://github.com/tw93/Mole/tree/4dd5c5a7cd04e9e3d9f1d7a4c912fc546a0b938b/cmd/status) and accompanying internal units and pinned dependencies.
- **Sensors:** some Apple M4 sensor identifiers were checked against [Stats](https://github.com/exelban/stats).
- **Screenshots:** captured from Orbita’s interface, using demo data in the menu. No reference project artwork is included.

Orbita is licensed under [GPL-3.0](../LICENSE). Keep copyright and modification notices with the source and provide the matching source for public releases.
