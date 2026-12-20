# Tir-Miedrollion : Rivalries

Code of the game (Godot 4.7, GDScript, French text). Private.

- **Players**: builds and the invite page are in the public repo [aalbertinib/Tir-Miedrollion-Rivalries-Releases](https://github.com/aalbertinib/Tir-Miedrollion-Rivalries-Releases) (its README is `docs/releases-repo/README.md` here).
- **Releasing**: publish a release here as usual. `release.yml` builds the 3 zips and copies the release there (variable `RELEASES_REPO`, secret `RELEASES_TOKEN`: fine-grained, Contents read/write on that repo). `pages.yml` pushes `docs/join` to its `gh-pages` branch and syncs its README and LICENSE.
- **Working on the code**: `CLAUDE.md`, `docs/architecture.md`.
- Licence: proprietary, see `LICENSE`.
