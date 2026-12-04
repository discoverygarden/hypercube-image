# hypercube-image

Hypercube on [scyllaridae](https://github.com/Islandora/scyllaridae), built on the
[isle-buildkit](https://github.com/Islandora-Devops/isle-buildkit/tree/main/images/hypercube) `islandora/hypercube` image.

Adds to upstream:
- JWT verification is off unless `SCYLLARIDAE_JWKS_URI` is set (the image's `/app/scyllaridae.yml` has `jwksUri: "${SCYLLARIDAE_JWKS_URI}"`; an empty value skips verification). Point it at a JWKS URL, e.g. a localhost sidecar serving one generated from the site's public key.
- The build log lists every installed package as `DGI-PKG <arch> apk <name> <version>`, and the same manifest is baked into the image at `/etc/dgi-pkg-manifest` (root-only, mode 600; the build fails if it is empty).
- `/app/scyllaridae.yml` is the upstream file with the `jwksUri` line injected at build time; the build fails if upstream starts defining `jwksUri` itself.

Port 8080, health at `/healthcheck`. `X-Islandora-Args` is validated against `^[a-zA-Z0-9._\-:/@ =]+$`; set `SCYLLARIDAE_ALLOW_INSECURE_ARGS=true` to disable.
Deployed via the `crayfish` helm chart (`hypercube.enabled`), see SEC-3109. Versions follow repo tags (auto-semver on merge); `rebuild-image` rebuilds weekly. `test/smoke.sh` (including the JWT cases) runs in CI before push; CI smoke covers linux/amd64 only.
