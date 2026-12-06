# ubton-packages

Debian packaging shared by Ubton OS: the identity, the low-memory profile,
the metapackages, and the script that builds every component package into
one repository.

| Package | Purpose |
| --- | --- |
| `ubton-base-files` | `os-release`, `lsb-release`, `issue`; diverts the base-files originals |
| `ubton-tweaks` | zram, earlyoom, sysctls, journald limits, BFQ, unattended upgrades, boot self-test, installed-system postinstall |
| `ubton-meta` | Installed-system metapackage |
| `ubton-live-meta` | Live-session metapackage (casper, Calamares, Plymouth) |
| `ubton-desktop` | Built from `ubton-desktop` |
| `ubton-firefox` | Built from `ubton-firefox` |
| `ubton-installer` | Built from `ubton-installer` |

`ubton-live-meta` is installed on the ISO. Calamares removes it, the
installer and casper from the target, leaving `ubton-meta` behind.

## Build everything

```sh
sudo apt install debhelper dpkg-dev fakeroot
scripts/build-debs.sh --output /tmp/ubton-repo/pool --version 1.0.0
```

The script:

1. copies each source tree to a temporary directory;
2. rewrites the changelog version when `--version` is given;
3. runs `dpkg-buildpackage -b -us -uc -d`;
4. copies the `.deb` files into `--output`.

It never dirties a git checkout. Component repositories are read from the
parent directory by default (`../ubton-desktop`, `../ubton-firefox`,
`../ubton-installer`); use `--components-dir` to point somewhere else.

Build only this repository's packages:

```sh
scripts/build-debs.sh --output dist --no-components
```

Build one package:

```sh
scripts/build-debs.sh --output dist --only ubton-tweaks --no-components
```

## Versioning

Every changelog starts at `1.0.0-1`. The release pipeline passes the product
version from `ubton-build/config/build.conf`; the script appends `-1` unless
the value already has a Debian revision. Source packages keep their
changelogs at the release version so a checkout builds without arguments.

## Verify

```sh
dpkg-deb -I dist/ubton-base-files_*.deb
dpkg-deb -c dist/ubton-tweaks_*.deb
```

Install into a throwaway chroot or let `ubton-build` do it: the ISO build
creates a local apt repository from `--output` and installs `ubton-live-meta`.

## Identity diversion

`base-files` owns `/usr/lib/os-release`, `/etc/lsb-release`, `/etc/issue` and
`/etc/issue.net`. `ubton-base-files` diverts each one with
`dpkg-divert --rename`, then points `/etc/*` at the Ubton files. A later
`base-files` upgrade therefore cannot overwrite the distribution identity.
Removing the package restores the Ubuntu files.

## Licence

MIT. See `LICENSE`.
