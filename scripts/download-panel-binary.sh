#!/usr/bin/env bash
set -Eeuo pipefail

PANEL_RELEASE_TAG="fragment-ads-panel-v3.4.2-f5d0d96ed762e64dd9a52ffa9bf634f2ad2aa10b"
PANEL_RELEASE_BASE="https://github.com/alirezazmikaeli/OrhanAds/releases/download/${PANEL_RELEASE_TAG}"
PANEL_AMD64_SHA256="bad062ae25f5aee28ae922bcbe8a9104789880a913de5c500bcf43a42472b328"
PANEL_ARM64_SHA256="b53ba117a4ee9a671cf0a2ef7b37cc1ccb1c7b614d6b0ee41d885fbc065241a0"
DOWNLOAD_PATH=""
SUMS_PATH=""

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

cleanup_download() {
    [[ -z "${DOWNLOAD_PATH}" || ! -e "${DOWNLOAD_PATH}" ]] \
        || rm -f -- "${DOWNLOAD_PATH}"
    [[ -z "${SUMS_PATH}" || ! -e "${SUMS_PATH}" ]] \
        || rm -f -- "${SUMS_PATH}"
}

download_panel_binary() {
    [[ "$#" -eq 1 ]] || die "Usage: download-panel-binary.sh OUTPUT_PATH"
    local output architecture artifact expected_sha256 version
    output="$1"
    [[ ! -e "${output}" && ! -L "${output}" ]] \
        || die "Refusing to overwrite an existing panel binary path."
    case "$(uname -m)" in
        x86_64)
            architecture="amd64"
            expected_sha256="${PANEL_AMD64_SHA256}"
            ;;
        aarch64|arm64)
            architecture="arm64"
            expected_sha256="${PANEL_ARM64_SHA256}"
            ;;
        *)
            die "Prebuilt Sanaei binaries are available only for x86_64 and ARM64."
            ;;
    esac
    artifact="patched-x-ui-linux-${architecture}"
    DOWNLOAD_PATH="${output}.download.$$"
    SUMS_PATH="${output}.SHA256SUMS.download.$$"
    trap cleanup_download EXIT
    curl --proto '=https' --proto-redir '=https' --tlsv1.2 \
        --fail --silent --show-error --location --retry 3 \
        --connect-timeout 15 --max-time 60 \
        --output "${SUMS_PATH}" "${PANEL_RELEASE_BASE}/SHA256SUMS" \
        || die "Could not download the custom Sanaei release checksums."
    awk -v expected="${expected_sha256}" -v artifact="${artifact}" \
        '$1 == expected && $2 == artifact { found++ } END { exit found == 1 ? 0 : 1 }' \
        "${SUMS_PATH}" \
        || die "The release SHA256SUMS file does not match the pinned ${architecture} binary."
    curl --proto '=https' --proto-redir '=https' --tlsv1.2 \
        --fail --silent --show-error --location --retry 3 \
        --connect-timeout 15 --max-time 300 \
        --output "${DOWNLOAD_PATH}" "${PANEL_RELEASE_BASE}/${artifact}" \
        || die "Could not download the custom Sanaei binary for ${architecture}."
    printf '%s  %s\n' "${expected_sha256}" "${DOWNLOAD_PATH}" \
        | sha256sum --check --status - \
        || die "The downloaded custom Sanaei binary failed SHA-256 verification."
    chmod 0755 "${DOWNLOAD_PATH}" \
        || die "Could not mark the verified custom Sanaei binary executable."
    version="$("${DOWNLOAD_PATH}" -v 2>/dev/null)" \
        || die "The verified custom Sanaei binary could not be run on this host."
    [[ "${version}" == "3.4.2" ]] \
        || die "The verified custom Sanaei binary has unexpected version ${version}."
    mv -- "${DOWNLOAD_PATH}" "${output}" \
        || die "Could not install the verified custom Sanaei binary into the staging directory."
    DOWNLOAD_PATH=""
    rm -f -- "${SUMS_PATH}"
    SUMS_PATH=""
    printf 'Verified custom Sanaei v%s binary for %s.\n' "${version}" "${architecture}"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    download_panel_binary "$@"
fi
