# SEC-3109: hypercube on scyllaridae (isle-buildkit) with DGI additions.
# Tag is the isle-buildkit release; Renovate bumps it.
ARG ISLE_BUILDKIT_TAG=7.1.5
FROM islandora/hypercube:${ISLE_BUILDKIT_TAG}

# --------------------------------------
# Package manifest: prints every installed package to the build log as
#   DGI-PKG <arch> <type> <name> <version>
# (apk lines add the origin, the source package CVE databases index by)
# and also writes it to /etc/dgi-pkg-manifest (root-only, mode 600) in the image, so security checks do
# not depend on build logs. DGI_PKG_CACHE_BUST (set by CI) keeps a cached layer from hiding the log lines.
# scyllaridae is built from source by isle-buildkit and its binary reports only "(devel)", so CI passes the version
# isle-buildkit pins for our base tag as SCYLLARIDAE_VERSION (see the build workflow) and it goes in a `src` line.
# The step fails if the manifest is empty. Keep this as the last step of the final stage.
# --------------------------------------
ARG SCYLLARIDAE_VERSION=""
ARG DGI_PKG_CACHE_BUST=""
RUN set -e; a=$(uname -m); : "${DGI_PKG_CACHE_BUST}"; \
    awk -v a="$a" '/^P:/{p=substr($0,3)} /^V:/{v=substr($0,3)} /^o:/{o=substr($0,3)} /^$/{if (p != "") print "DGI-PKG", a, "apk", p, v, o; p = v = o = ""} END{if (p != "") print "DGI-PKG", a, "apk", p, v, o}' /lib/apk/db/installed | tee /etc/dgi-pkg-manifest; \
    test -n "${SCYLLARIDAE_VERSION}" || { echo "SCYLLARIDAE_VERSION build arg is required" >&2; exit 1; }; \
    printf 'DGI-PKG %s src scyllaridae %s\n' "$a" "${SCYLLARIDAE_VERSION}" | tee -a /etc/dgi-pkg-manifest; \
    test -s /etc/dgi-pkg-manifest; \
    chmod 600 /etc/dgi-pkg-manifest
