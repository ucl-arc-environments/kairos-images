# kairos-images

This repository contains Dockerfiles for building
"[Kairosified](https://kairos.io/docs/reference/kairos-factory/)" images for:

- Almanlinux 10
- [Hadron Linux](https://kairos.io/hadron-docs/)

## Releasing

Images are released by creating a
[GitHub release](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository),
which runs [`publish-kairos.yaml`](.github/workflows/publish-kairos.yaml) to
publish every distro and k3s pair.

Release tags must be [semver](https://semver.org/) with no `v` prefix,
optionally with a prerelease suffix (e.g. `1.4.0-rc.1`). A tag with a prerelease
suffix must be marked as a GitHub pre-release, and a tag without one must not.
Releases with any other tag fail and publish nothing.

Every full release is a promoted pre-release:

1. Release `X.Y.Z-rc.N` as a pre-release. This builds and pushes the images with
   only the versioned tag (see below), ready to test.
2. Once tested, create a full release `X.Y.Z` on the same commit. The images of
   the highest published pre-release of that version on that commit are retagged
   rather than rebuilt, so the published images are exactly the ones that were
   tested.

A full release fails, and publishes nothing, if there is no pre-release of that
version on the same commit, or if the pre-release's own publish run did not
succeed (if it is still running, the full release waits for it). Marking an
existing pre-release as a full release also fails and publishes nothing.

Floating tags (see below) only move for the highest published full release, so a
backport release (e.g. `1.2.5` after `1.3.0`) only pushes its versioned tag.
This is checked at the end of each run, just before the floating tag is pushed,
so a release that is overtaken while it is publishing does not move it.

## Kairosified Images

Each release pushes the following tags to
`ghcr.io/ucl-arc-environments/kairos-<distro>`:

- `<distro-major-version>-k3s<k3s-version>-X.Y.Z` (always)
- `<distro-major-version>-standard-amd64-generic-<kairos-init-version>-k3s<k3s-version>`
  (the highest full release only; this tag moves to the latest release for that
  combination)

The `+` in k3s versions is replaced with `-` (e.g. `k3sv1.36.5-k3s1`).

The `VERSION` build argument is used by
[`kairos-init`](https://github.com/kairos-io/kairos-init) to populate the
`KAIROS_VERSION` field of the `/etc/kairos-release` file. This value is
important for triggering upgrades using the
[`kairos-operator`](https://github.com/kairos-io/kairos-operator) or
[`system-upgrade-controller`](https://github.com/rancher/system-upgrade-controller).
It is constructed from the pre-release version and the distro (e.g.
`1.4.0-rc.1-almalinux10`), so that each pre-release can be upgraded to on a test
cluster; the kairos-operator skips nodes whose version already matches. Full
releases are retagged pre-release images, so they report the version of the
pre-release they were promoted from.

To use when deploying a kairosified image:

```yaml
#cloud-config
install:
  device: auto
  auto: true
  reboot: true
  image: ghcr.io/ucl-arc-environments/kairos-almalinux:10-standard-amd64-generic-v0.7.1-k3sv1.35.1-k3s1

users:
  - name: kairos
    passwd: kairos
    ssh_authorized_keys:
      - ...

k3s:
  enabled: true
```
