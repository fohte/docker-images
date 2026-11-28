# docker-images

[![Build image](https://github.com/fohte/docker-images/actions/workflows/build.yml/badge.svg)](https://github.com/fohte/docker-images/actions/workflows/build.yml)
[![Version](https://ghcr-badge.egpl.dev/fohte/octo-sts/latest_tag?label=version)](https://github.com/fohte/docker-images/pkgs/container/octo-sts)

This repository builds and publishes container images from `images/<name>/Dockerfile` to `ghcr.io/fohte/<name>`.

## Add an image

Add `images/<name>/Dockerfile` with an `IMAGE_VERSION` build argument. The build context is that image's directory. The workflow builds only image directories changed in a pull request and publishes them on pushes to `main`. Updating `.github/workflows/build.yml` builds every image.

Image versions come from the `IMAGE_VERSION` ARG in each Dockerfile. Add a `# renovate:` comment above it to let the `customManagers:dockerfileVersions` preset track the dependency.

## octo-sts

This image packages [octo-sts](https://github.com/octo-sts/app)'s `cmd/app`, the Security Token Service for GitHub Apps. The source has no official container image or Dockerfile, so this repository builds and publishes it as `ghcr.io/fohte/octo-sts`.

Renovate tracks the octo-sts dependency through the `go` datasource. The image is published only with its version tag; no `:latest` tag is added.

The version tag is **mutable**. Changes to the Dockerfile or base images trigger a rebuild and re-push under the same tag, so a tag may point to different digests over time. Immutability is guaranteed by the digest (`sha256:...`), not by the tag. Consumers should pin by digest (see [Consuming the image](#consuming-the-image)).

## Build and publish

[`.github/workflows/build.yml`](./.github/workflows/build.yml) builds each affected image.

- Pull request: verifies builds without publishing
- Push to main: publishes `ghcr.io/fohte/<name>:<IMAGE_VERSION>` for changed images

On push to main, the published image is hardened for supply-chain integrity:

- A SLSA build provenance attestation and an SBOM attestation are attached to the image.
- Each image digest is signed with [cosign](https://github.com/sigstore/cosign) keyless signing, bound to this repository's build workflow via GitHub OIDC (no key management).
- The `org.opencontainers.image.revision` label records the source commit SHA, so the originating commit is recoverable from a digest even when the tag is reused.

## Consuming the image

Pin by digest so the reference is immutable even if the tag is later re-pushed:

```
ghcr.io/fohte/octo-sts:<version>@sha256:<digest>
```

Renovate's `docker` datasource updates both the tag and the digest.

Verify the cosign signature against this repository's build workflow identity:

```sh
cosign verify \
  --certificate-identity=https://github.com/fohte/docker-images/.github/workflows/build.yml@refs/heads/main \
  --certificate-oidc-issuer=https://token.actions.githubusercontent.com \
  ghcr.io/fohte/octo-sts:<version>@sha256:<digest>
```
