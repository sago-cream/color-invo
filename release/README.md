# Releases

**Opt-in:** Existing local release commands remain available without new GitHub setup. Configure the credentials and environments below, run the release doctor, then set the repository Actions variable `VERIFIED_RELEASES_ENABLED=true`. Before enablement, the automatic preparation, candidate and publication jobs are skipped. Unset the variable to pause new runs; do not interrupt an active submission.

Use the OnTrack-style **review preparation PR → test the distributed candidate → approve publication** path for app releases. The independently Git-connected Vercel website continues to deploy through its existing integration. Its existing `Production` environment is separate from `release-production`.

### Internal iOS iteration

While an iOS-only version is prepared and untagged, merge one reviewed app PR into main. Its checks run the palette tests and UI coverage for setup, saved colors and Apply/Revert. Metadata-only PRs run Linux checks. A main push changing the iOS app automatically signs and distributes the same version with a fresh build number. No second preparation PR is needed. Test-only changes under ColorInvoUITests do not trigger distribution. Use `[skip testflight]` in the merge subject for debug-only changes. Keep preparation changes separate from app changes.

Run `IOS_TEST_SCOPE=smoke scripts/ios-check.sh --test` locally or use `bun run ios:test` for the full suite. A manual Release checks run on main also runs the full suite. The candidate manifest records the actual merge SHA. The preparation SHA identifies the reviewed version baseline. Review final bilingual notes on main before publication, including changes since that baseline.

### New versions and publication

1. Main pushes open/update the Release preparation PR with the next version and bilingual notes. Dispatch **Release preparation** manually on main to choose a different version or Android/both platforms. Review and edit `release/notes/en-US.txt` and `release/notes/zh-TW.txt` to remove TODOs and internal changes, then merge.
2. **Release candidate** verifies the release tools, archives iOS and runs the selected Android verification. It allocates store build numbers, signs and archives once, seals artifact inventories, and uploads the same IPA/AAB to internal TestFlight/Play. Test the distributed candidate. Do not dispatch from an unreviewed branch.
3. Run **Release publication** from main with the successful candidate run ID and latest attempt. The full iOS simulator suite must pass on the selected candidate SHA before production approval. Verify and approve the `release-production` environment. It checks artifact provenance and the candidate manifest before using the exact tested iOS build for App Review and/or the exact internal Android version for Play production. Publication does not rebuild. Apple releases after review.
4. The GitHub Release and `release/vX.Y.Z` tag record the binary source SHA, metadata revision and localized notes after all selected store submissions succeed. Store reviews can still be pending.

Use `bun run release:doctor` to check account configuration (names only). Configure GitHub Actions to create PRs; the preparation workflow explicitly dispatches the release checks and Android checks since bot-created pull requests don't trigger those checks automatically. Keep candidate environments restricted to main. Restrict `release-production` to main with a reviewer; no release credentials in PR workflows.

| Environment | Secrets | Variables |
| --- | --- | --- |
| app-store | APPLE_TEAM_ID, ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY, IOS_CERTIFICATE_BASE64, IOS_CERTIFICATE_PASSWORD, IOS_PROFILES_BASE64 | TESTFLIGHT_INTERNAL_GROUP_ID |
| google-play | ANDROID_UPLOAD_KEYSTORE_BASE64, ANDROID_UPLOAD_STORE_PASSWORD, ANDROID_UPLOAD_KEY_ALIAS, ANDROID_UPLOAD_KEY_PASSWORD, PLAY_SERVICE_ACCOUNT_JSON | — |
| release-production | ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (iOS); PLAY_SERVICE_ACCOUNT_JSON (Android) | — |

Use app-specific iOS App Store signing profiles for `dev.hsichen.colorinvo` and `dev.hsichen.colorinvo.widget`, with the existing app group and Apple Distribution certificate. Base64-encode a password-protected P12 including the private key and a ZIP of profiles named `app.mobileprovision` and `widget.mobileprovision`. The API key is the complete p8 text. The internal TestFlight group must exist. Existing store listings, review details, legal declarations and agreements must be complete. Android retains the original upload certificate; complete the [Play release prerequisites](../apps/android/PLAY_RELEASE.md) before internal distribution.

Store notes use fragments in `release/changes/PR_NUMBER.json` (en-US and zh-TW); review generated notes (max 500 characters per locale). Final notes may change on main without changing the candidate manifest. Existing Apple listing languages are updated, not newly created. Notes and artifact provenance remain separate.

Rerun failed distribution jobs rather than rebuilding signed artifacts. If a store upload succeeded but is not visible yet, wait for processing and retry; the store adapter resumes the exact build. Candidate artifacts are retained 90 days. Retry a failed publication with the same candidate run/attempt; do not overwrite unrelated active submissions. Local iOS releases and manually dispatched Android releases remain supported alternatives; Android release workflows share a serialized queue.

Local checks: `bun run release:test`, `actionlint .github/workflows/release*.yml`, `bun run ios:check`, `bun run ios:test`. Store operations require actual configured credentials.
