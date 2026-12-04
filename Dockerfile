# SEC-3109: hypercube on scyllaridae (isle-buildkit) with DGI additions.
# Tag is the isle-buildkit release; Renovate bumps it.
ARG ISLE_BUILDKIT_TAG=7.1.5
FROM islandora/hypercube:${ISLE_BUILDKIT_TAG}

# --------------------------------------
# Package manifest: prints every installed package to the build log as
#   DGI-PKG <arch> <type> <name> <version>
# and also writes it to /etc/dgi-pkg-manifest (root-only, mode 600) in the image, so security checks do
# not depend on build logs. DGI_PKG_CACHE_BUST (set by CI) keeps a cached layer from hiding the log lines.
# scyllaridae is vendored by isle-buildkit and its binary reports only "(devel)", so its `src` line carries the
# isle-buildkit release (the base tag) instead of a binary version.
# The step fails if the manifest is empty. Keep this as the last step of the final stage.
# --------------------------------------
ARG ISLE_BUILDKIT_TAG
ARG DGI_PKG_CACHE_BUST=""
RUN set -e; a=$(uname -m); : "${DGI_PKG_CACHE_BUST}"; \
    awk -v a="$a" '/^P:/{p=substr($0,3)} /^V:/{print "DGI-PKG", a, "apk", p, substr($0,3)}' /lib/apk/db/installed | tee /etc/dgi-pkg-manifest; \
    printf 'DGI-PKG %s src scyllaridae isle-buildkit-%s\n' "$a" "${ISLE_BUILDKIT_TAG}" | tee -a /etc/dgi-pkg-manifest; \
    test -s /etc/dgi-pkg-manifest; \
    chmod 600 /etc/dgi-pkg-manifest
