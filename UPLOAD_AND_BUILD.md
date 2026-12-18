# Build and release EngrCalc

The source lives in `extracted/EngrCalc_v1`. The original ZIP is a historical snapshot. Edit the extracted project directly. Source and workflow artifacts in this public repository are visible to others.

Pushes affecting the app on main and pull requests run analysis and tests. The `EngrCalc-test-only` artifact uses Flutter's temporary signing identity. Never distribute it as an official update.

## One-time production setup

1. Confirm the installed application ID and signing certificate for any existing users. An APK signed with a different key cannot update those installations. Recover the original key if possible. Back up user data before any reinstall.
2. In GitHub create a protected `production` environment restricted to main. Require review where available. Store the base64-encoded keystore as `ENGRCALC_KEYSTORE_BASE64` and the passwords as `ENGRCALC_STORE_PASSWORD` and `ENGRCALC_KEY_PASSWORD` in environment secrets. Base64 alone offers no secrecy.
3. Set environment variables `ENGRCALC_KEY_ALIAS` and `ENGRCALC_CERT_SHA256` from your trusted key. See [release security](RELEASE_SECURITY.md). Never put private signing material in source or chat.
4. Review the main branch revision and run the Android release workflow manually as the repository owner with **publish** selected. The production job verifies the certificate and package before publishing the APK and checksum. Publish the trusted certificate fingerprint separately.

Existing debug-signed releases may have used ephemeral keys. Check upgrade compatibility before announcing a release. Keep the workflow run number above every previously distributed Android version code.
