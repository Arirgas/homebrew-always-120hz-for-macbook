# Releasing Always 120Hz for MacBook

The repository serves as a Homebrew tap. Keep the Swift sources, versioned archives and cask in the same commit. For every new version, update `CFBundleShortVersionString` and increment `CFBundleVersion` in `Resources/Info.plist`. Never replace the contents of an archive you have already published.

## Build and sign

Run these commands from the repository root on Apple silicon. Set `SIGNING_IDENTITY` to the identifier of your Developer ID Application certificate. The signing key stays in your Keychain.

```sh
./scripts/package.sh
./scripts/verify.sh
./build.sh
codesign --force --sign "$SIGNING_IDENTITY" --timestamp --options runtime "build/Always 120Hz for MacBook.app"
./scripts/check-app.sh "build/Always 120Hz for MacBook.app" --before-notarization
ditto -c -k --keepParent "build/Always 120Hz for MacBook.app" build/signed.zip
```

## Notarize and package

Set `NOTARY_PROFILE` to your [notarytool Keychain profile](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). The first command submits the signed app to Apple. The script keeps submission records in `build/notary` so you can resume after an interruption by rerunning it with the same ZIP.

```sh
NOTARY_PROFILE="PROFILE" ./scripts/release.sh --submit build/signed.zip
./scripts/verify.sh
```

After Apple accepts the submission, the script checks the archive digest, attaches the ticket and checks the repackaged app with Gatekeeper. If you already have a signed ZIP with a stapled ticket, use `./scripts/release.sh --stage path/to/archive.zip` instead. Neither command publishes files to GitHub.

## Publish and verify

1. Update the download links in both READMEs. Include the sources, `Archives` files and generated `Casks/always-120hz.rb` in the release commit. Keep credentials, logs and intermediate builds out of Git.
2. Tag the commit as `vX.Y.Z`. Attach the stapled `Archives/Always-120Hz-for-MacBook-X.Y.Z-macOS.zip` and its SHA-256 checksum to the GitHub release.
3. Download the public asset, compare its checksum with the cask and test a fresh `brew install --cask arirgas/always-120hz-for-macbook/always-120hz`. Run `./scripts/check-app.sh "/Applications/Always 120Hz for MacBook.app"` to verify the installed bundle.
