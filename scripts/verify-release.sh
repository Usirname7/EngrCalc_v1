#!/usr/bin/env bash
# Verify a single-signer Android release against independently trusted values.
set -euo pipefail
export LC_ALL=C
apk=${1:?Usage: verify-release.sh APK PACKAGE_ID EXPECTED_CERT_SHA256}
package=${2:?Expected Android application ID required}
pin=$(printf '%s' "${3:?Trusted certificate SHA-256 required}" | tr -d ':' | tr A-F a-f)
[[ -f "$apk" && "$pin" =~ ^[a-f0-9]{64}$ ]] || { echo "Invalid APK path or fingerprint" >&2; exit 1; }
info=$(apksigner verify --verbose --print-certs "$apk")
cert=$(awk '/^Signer #[0-9]+ certificate SHA-256 digest: / {print tolower($NF)}' <<<"$info")
[[ "$cert" == "$pin" ]] || { echo "Unexpected signing certificate or multiple signers" >&2; exit 1; }
grep -Eq '^Verified using v(2|3|3.1) scheme .*: true$' <<<"$info" || { echo "Modern APK signature required" >&2; exit 1; }
badging=$(aapt dump badging "$apk")
actual=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$badging")
[[ -n "$actual" && "$package" == "$actual" ]] || { echo "Unexpected package ID" >&2; exit 1; }
if grep -q '^application-debuggable' <<<"$badging"; then echo "Debuggable build" >&2; exit 1; fi
echo "Verified $actual with signer $pin" >&2
shasum -a 256 "$apk"
