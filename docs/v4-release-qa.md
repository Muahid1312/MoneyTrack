# MoneyTrack v4 release QA

Status: NOT APPROVED FOR RELEASE. Development branch only.

## Phase 0 verification snapshot (2026-12-10)

| Gate | Result |
| --- | --- |
| CI and APK | 165 Flutter tests passed and the normal and isolated debug APKs built on `83cf9ec`. [Validation run](https://github.com/Muahid1312/MoneyTrack/actions/runs/48340986928) |
| Invoice samples | The [same-commit sample run](https://github.com/Muahid1312/MoneyTrack/actions/runs/48340986660) passed structural XLSX and PDF checks. |
| Offline Android invoice smoke test | The owner reported the app and tested invoices worked offline in the isolated MoneyTrack QA app. Exact balance, individual export actions and an in-place upgrade were not separately confirmed. |
| Spreadsheet compatibility | The corrected AFN and Dari chart samples at `260219a` imported in Google Sheets. Desktop Microsoft Excel and final visual sign-off remain pending. |
| Data preservation | Automated migration, encrypted backup/restore and rollback cases passed using test data. A signed, on-device in-place upgrade is not verified. |

### Upgrade preflight (do not test on the only copy)

The ordinary debug APK from [artifact 16304113237](https://github.com/Muahid1312/MoneyTrack/actions/runs/48340986928/artifacts/16304113237) matches its published archive checksum. Its APK v2 certificate SHA-256, extracted from the archived APK, is `a4dbf592bf25a44ed1a2da1c17cced915f2439aacb655056eda0bc58d7d25e64`. It differs from the certificate fingerprints published for all three historical GitHub downloads:

| Historical APK | Published signing certificate SHA-256 |
| --- | --- |
| [v3.4.0-test](https://github.com/Muahid1312/MoneyTrack/releases/tag/v3.4.0-test) | `b8248ddf12420c947779a4262489ccec13774e6c76aa5327c0cd9cea7e0a3e3d` |
| [v3.4.0-test.2](https://github.com/Muahid1312/MoneyTrack/releases/tag/v3.4.0-test.2) | `53b5a20cf5e5e697556b03512602ef21ec3b744e96f79b5508ce69ae227e866b` |
| [v4.0.0-dev.1](https://github.com/Muahid1312/MoneyTrack/releases/tag/v4.0.0-dev.1) | `cc719e838967bf15b9aca3bd377d361dc4bcf5e9f1928106562e3eca172ae58b` |

Do not use the CI debug APK as an upgrade for those builds. The owner's installed build and signing identity are still unknown. The QA package (`com.moneytrack.moneytrack.qa`) deliberately has separate storage and cannot validate an in-place update of the normal package.

For release, confirm the installed baseline and distribution channel; compare the actual package ID, signing certificate or valid rotation lineage, and version code against the release candidate. Increment the release version code for Play and compare the Play app-signing certificate, not just the upload certificate. Per [Android's update requirements](https://developer.android.com/google/play/app-updates#how-android-handles-app-updates), do not try to resolve a mismatch by uninstalling the only copy.

Rehearse the signed update on a disposable emulator using synthetic personal, managed-fund and group records. Compare transaction IDs/counts, balances, receipts and settlements before and after updating and restarting. If the original signing key is unavailable, keep direct-upgrade sign-off open and separately validate encrypted backup export and restore between test installations. Never request a real ledger or signing key for QA.

## Remaining-defect pass

| ID | Fix or limitation | Verification |
| --- | --- | --- |
| MT-QA-01 | Stage temporary PDF/CSV/XLSX/encrypted backup writes until complete; clean up failed and stale partial files. | Regression tests cover a failed write, a short write, and successful publication. |
| MT-QA-02 | Clear the previous backup selection and typed restore credentials after a rejected replacement file. Picker cancellation alone keeps the previous selection. | Widget regressions cover invalid bytes, unreadable files, and cancellation. |
| MT-QA-03 | If Android Save fails during the copy, try to delete the new incomplete document. | APK compilation checks the native implementation. Repeat with an Android document provider that rejects a write; some providers do not support deletion. |
| MT-QA-04 | Android's current print adapter copies the whole PDF even when the caller requests a subset. | Whole-document printing and page-range handling still need device verification; do not mark page-range printing complete. |

## Automated gates
- Report validation: analyze, all Flutter tests, debug APK build must pass on the release candidate commit.
- Invoice samples: openpyxl workbook structure, cached totals, filters and chart; PDF rendering and mini page count.
- Inspect English and Dari rendered pages for clipping, shaping, direction and totals.
- Open generated XLSX in Microsoft Excel and Google Sheets; verify no repair warning, formulas, filters, charts and totals.

## Physical Android acceptance
Use a backup of existing data, not the only copy. Install the candidate with matching signing identity for upgrade testing. Verify existing personal, group and managed fund records and balances. Test fresh install separately.

1. Enable airplane mode. Create a fund with 10,000 AFN and expenses of 6,750 AFN. Verify 3,250 AFN cash remaining.
2. Generate full PDF, mini PDF and XLSX; preview, save, share and print where supported. Cancel save and share; verify no false success or crash.
3. Repeat in Dari and with custom date ranges, refunds and reversals.
4. Test long reports, insufficient storage and missing viewer. Verify recovery and no ledger mutation.
5. Restart app; verify data and settings. Restore a backup on a separate test installation.
6. Record device model, Android version, candidate commit, results and screenshots. Any failure blocks release until fixed and retested.

## Known limitations
Mini receipts are limited to 200 lines pending performance measurements. PDF/XLSX structural checks are not full semantic validation. Physical-device and native spreadsheet application checks require external execution. No QR feature is in scope.

## Sign-off
Record CI run links, device evidence, visual approval, spreadsheet application results, migration results and unresolved defects before approving release.
