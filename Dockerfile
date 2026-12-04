# SEC-3109: hypercube on scyllaridae (isle-buildkit) with DGI additions.
# Tag is the isle-buildkit release; Renovate bumps it.
FROM islandora/hypercube:7.1.5

# Optional JWT verification. scyllaridae expands env vars in its config, so inject a
# `jwksUri: "${SCYLLARIDAE_JWKS_URI}"` line into the UPSTREAM config (kept in step with the
# base image, unlike a copied file). An empty value skips verification (the upstream default).
# The build fails if upstream starts defining jwksUri itself, so the change gets reviewed.
ENV SCYLLARIDAE_JWKS_URI=""
RUN if grep -q '^jwksUri:' /app/scyllaridae.yml; then \
      echo "upstream scyllaridae.yml already defines jwksUri; review this step" >&2; exit 1; \
    fi; \
    sed -i '1i jwksUri: "${SCYLLARIDAE_JWKS_URI}"' /app/scyllaridae.yml; \
    head -1 /app/scyllaridae.yml | grep -q 'SCYLLARIDAE_JWKS_URI'

# --------------------------------------
# Package manifest: prints every installed package to the build log as
#   DGI-PKG <arch> <type> <name> <version>
# and also writes it to /etc/dgi-pkg-manifest (root-only, mode 600) in the image, so security checks do
# not depend on build logs. DGI_PKG_CACHE_BUST (set by CI) keeps a cached layer from hiding the log lines.
# The step fails if the manifest is empty. Keep this as the last step of the final stage.
# --------------------------------------
ARG DGI_PKG_CACHE_BUST=""
RUN set -e; a=$(uname -m); : "${DGI_PKG_CACHE_BUST}"; \
    awk -v a="$a" '/^P:/{p=substr($0,3)} /^V:/{print "DGI-PKG", a, "apk", p, substr($0,3)}' /lib/apk/db/installed | tee /etc/dgi-pkg-manifest; \
    test -s /etc/dgi-pkg-manifest; \
    chmod 600 /etc/dgi-pkg-manifest
