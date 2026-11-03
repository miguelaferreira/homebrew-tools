#!/usr/bin/env bash
#
# Update the devex formulas in this tap to a new devex-cli release.
#
#   scripts/update-formula.sh <version>        e.g. 1.2.13 or v1.2.13
#
# What it does:
#   - Formula/devex-cli.rb:     version in the 4 per-platform release URLs and the
#                               3 sha256s (taken from the release's .sha256sum assets)
#   - Formula/devex-cli-jdk.rb: version in the source archive URL and its sha256
#                               (computed from the downloaded archive)
#
# It fails loudly if a release asset is missing, an expected formula line is missing
# or malformed, or the update would not change anything. Formulas are only rewritten
# once every edit has succeeded. Formula/gitlab-clone.rb is not touched.
#
# Requires: bash, curl, awk, and sha256sum or shasum.

set -euo pipefail

repo="miguelaferreira/devex-cli"
release_url="https://github.com/${repo}/releases/download"
archive_url="https://github.com/${repo}/archive/refs/tags"

# Native binaries published by the devex-cli release workflow, as <OS>-<arch>.
assets=(Linux-amd64 Linux-arm64 macOS-arm64)

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
native_formula="${root}/Formula/devex-cli.rb"
jdk_formula="${root}/Formula/devex-cli-jdk.rb"

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 1 ]] || die "usage: ${0##*/} <version>   (e.g. 1.2.13 or v1.2.13)"
version="${1#v}"
[[ "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "invalid version '${1}', expected X.Y.Z"
tag="v${version}"

[[ -f "${native_formula}" ]] || die "missing ${native_formula}"
[[ -f "${jdk_formula}" ]] || die "missing ${jdk_formula}"

work="$(mktemp -d "${TMPDIR:-/tmp}/update-formula.XXXXXX")"
trap 'rm -rf "${work}"' EXIT
: > "${work}/awk.err"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 "$1" | cut -d ' ' -f 1
  fi
}

# Fail if an updated formula is identical to the current one.
require_change() {
  if cmp -s "$1" "$2"; then
    die "$(basename "$1") would not change (already at ${tag}?)"
  fi
}

# --- Native formula: version + one sha256 per release binary -----------------------

: > "${work}/shas.txt"
for asset in "${assets[@]}"; do
  name="devex-${asset}-${tag}"
  curl -fsSL -o "${work}/${name}.sha256sum" "${release_url}/${tag}/${name}.sha256sum" \
    || die "cannot download ${name}.sha256sum (is ${tag} released?)"
  read -r sha file < "${work}/${name}.sha256sum" || die "empty ${name}.sha256sum"
  [[ "${sha}" =~ ^[0-9a-f]{64}$ ]] || die "malformed checksum in ${name}.sha256sum"
  [[ "${file#\*}" == "${name}" ]] || die "${name}.sha256sum names '${file}', expected '${name}'"
  echo "${asset} ${sha}" >> "${work}/shas.txt"
done

awk -v ver="${version}" -v errfile="${work}/awk.err" '
  function fail(msg) { print "error: " msg > errfile; failed = 1; exit 1 }
  FNR == NR { sha[$1] = $2; next }
  pending != "" {
    if ($0 !~ /^[ \t]*sha256 "[0-9a-f]{64}"[ \t]*$/) fail("line " FNR ": expected a sha256 line after the url")
    sub(/"[0-9a-f]+"/, "\"" pending "\"")
    pending = ""
    nsha++
  }
  /^[ \t]*url "https:\/\/github\.com\/miguelaferreira\/devex-cli\/releases\/download\// {
    asset = $0
    sub(/^.*\/devex-/, "", asset)
    sub(/-v[0-9]+\.[0-9]+\.[0-9]+".*$/, "", asset)
    if (!(asset in sha)) fail("line " FNR ": unknown release asset \"" asset "\"")
    if ($0 !~ /\/download\/v[0-9]+\.[0-9]+\.[0-9]+\/devex-[A-Za-z0-9]+-[a-z0-9]+-v[0-9]+\.[0-9]+\.[0-9]+"[ \t]*$/)
      fail("line " FNR ": unexpected url format")
    sub(/\/download\/v[0-9]+\.[0-9]+\.[0-9]+\/devex-[A-Za-z0-9]+-[a-z0-9]+-v[0-9]+\.[0-9]+\.[0-9]+"/,
        "/download/v" ver "/devex-" asset "-v" ver "\"")
    pending = sha[asset]
    seen[asset] = 1
    nurl++
  }
  { print }
  END {
    if (failed) exit 1
    if (pending != "") fail("sha256 line missing after the last url")
    for (a in sha) if (!(a in seen)) fail("no url line for " a)
    if (nurl != nsha) fail("url/sha256 mismatch")
  }
' "${work}/shas.txt" "${native_formula}" > "${work}/devex-cli.rb" \
  || { cat "${work}/awk.err" >&2; die "could not update ${native_formula}"; }
require_change "${native_formula}" "${work}/devex-cli.rb"

# --- JDK formula: version + sha256 of the source archive ---------------------------

curl -fsSL -o "${work}/source.tar.gz" "${archive_url}/${tag}.tar.gz" \
  || die "cannot download source archive for ${tag}"
src_sha="$(sha256_of "${work}/source.tar.gz")"
[[ "${src_sha}" =~ ^[0-9a-f]{64}$ ]] || die "could not compute source archive checksum"

awk -v ver="${version}" -v sha="${src_sha}" -v errfile="${work}/awk.err" '
  function fail(msg) { print "error: " msg > errfile; failed = 1; exit 1 }
  pending {
    if ($0 !~ /^[ \t]*sha256 "[0-9a-f]{64}"[ \t]*$/) fail("line " FNR ": expected a sha256 line after the url")
    sub(/"[0-9a-f]+"/, "\"" sha "\"")
    pending = 0
    nsha++
  }
  /^[ \t]*url "https:\/\/github\.com\/miguelaferreira\/devex-cli\/archive\/refs\/tags\// {
    if (!sub(/\/tags\/v[0-9]+\.[0-9]+\.[0-9]+\.tar\.gz"/, "/tags/v" ver ".tar.gz\"")) fail("line " FNR ": unexpected url format")
    pending = 1
    nurl++
  }
  { print }
  END {
    if (failed) exit 1
    if (pending) fail("sha256 line missing after the url")
    if (nurl != 1 || nsha != 1) fail("expected exactly one source url + sha256, found " nurl " url(s)")
  }
' "${jdk_formula}" > "${work}/devex-cli-jdk.rb" \
  || { cat "${work}/awk.err" >&2; die "could not update ${jdk_formula}"; }
require_change "${jdk_formula}" "${work}/devex-cli-jdk.rb"

# --- Everything succeeded: write both formulas -------------------------------------

cat "${work}/devex-cli.rb" > "${native_formula}"
cat "${work}/devex-cli-jdk.rb" > "${jdk_formula}"

echo "Updated devex formulas to ${version}:"
while read -r asset sha; do echo "  devex-cli     ${asset}  ${sha}"; done < "${work}/shas.txt"
echo "  devex-cli-jdk source     ${src_sha}"
