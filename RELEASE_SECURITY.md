# Verify an Android release

Keep the existing signing key and an encrypted recovery copy outside Git. Never share passwords or private keys. Obtain the SHA-256 certificate fingerprint from your trusted key using `keytool -list -v -keystore PATH` or from Play App Signing for Play builds. Keep a separate record for each distribution track.

With Android Build Tools on PATH, verify the finished APK before distributing it.

```sh
bash scripts/verify-release.sh app.apk "$PACKAGE_ID" "$TRUSTED_CERT_SHA256" > app.apk.sha256
```

Require a successful exit. Publish the checksum alongside that exact APK and the certificate fingerprint through an independently trusted channel. Users can verify the APK with their own trusted copy of the script. A checksum from the same download site alone cannot authenticate a publisher. Verify version and release date too, since older genuine releases can still carry valid signatures.

Use two-factor authentication, restrict main and release tags to reviewed changes, and require CI checks. Review build scripts and dependency updates before merging. Keep signing secrets out of pull request jobs and restrict release environments to approved branches. If a key leaks, suspend releases and follow the distribution channel’s key recovery process.

Android checks signer continuity for updates. A third party can still distribute a modified copy as a separate install. These checks preserve offline use and access to all features.

## Signing material check

Run `python3 scripts/check-signing-files` before committing. CI checks the Git index for common keystore filenames and PEM private key headers. To check before each commit on another clone, copy the reviewed executable to `.git/hooks/pre-commit` if no hook exists, or integrate it with the existing hook. This check cannot recognize arbitrary encoded secrets, archives, or keys in earlier commits. A CI warning comes after upload, so treat actual leaked keys as compromised.
