# How updates work

## Available now

In **Orbita Settings → Updates**, Orbita shows the bundled Mole version and compares it with the latest stable [Mole release](https://github.com/tw93/Mole/releases). Choose **Automatic** for periodic checks while Orbita is open, or **Manual** to check on demand with **Check now**. Either setting only checks the version. Orbita does not download and execute upstream scripts.

## Planned for public releases

1. **Orbita changes:** publish UI and app fixes from the Orbita repository, independently of upstream engine releases.
2. **Mole changes:** detect a stable upstream release, review the engine diff and Orbita’s adaptations, run regression tests and only then ship the updated engine inside an Orbita release.
3. **One app distribution:** Orbita should offer an automatic or manual update choice for its own signed releases once its signed update feed and installer have been built and verified. This is separate from today’s Mole version check.

See the [maintainer checklist](MAINTAINERS.md) before publishing a download.
