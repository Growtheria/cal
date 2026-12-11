# cal

Growtheria's scheduling page, built from [calrs](https://github.com/olivierlambert/calrs)
by Olivier Lambert, licensed under AGPL-3.0.

This repository is the complete set of changes on top of upstream:

- `CALRS_VERSION`: the upstream release that is built
- `patch.sh`: replaces the calrs branding with Growtheria's (page footers, titles,
  sidebar, email footer and signature, UI text) and applies the theme
- `theme/`: the growtheria.com look: `growtheria.css` (one stylesheet over calrs' own,
  same colours, type and buttons as the website), `email.html` (HTML email layout),
  Open Sans (SIL OFL 1.1, `OFL-open-sans.txt`) and the logo
- `.github/workflows/build.yml`: clones that upstream release, applies `patch.sh`,
  builds it with upstream's own Dockerfile and publishes `ghcr.io/growtheria/cal`

Deploying the new image is done separately, on the server.

## Updating

A weekly workflow opens a PR when calrs has a new release. Merge it (or change
`CALRS_VERSION` and push) and the image is rebuilt. If an upstream change breaks a replacement,
`patch.sh` stops with the pattern that no longer matches.

## License

AGPL-3.0, same as calrs. See `LICENSE`.
