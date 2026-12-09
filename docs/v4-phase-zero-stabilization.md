# MoneyTrack Phase 0: stabilization tracker

**Release gate: closed.** Work is limited to `feature/professional-financial-reports`. No changes to main, approved PDF layout, user data, or v5 functionality are part of this pass.

## Baseline evidence

- Branch baseline `8fc026e`: [report validation](https://github.com/Muahid1312/MoneyTrack/actions/runs/48247289723) passed dependency installation and analysis; 162 tests passed and one failed. APK compilation was skipped.
- [Same-commit invoice artifacts](https://github.com/Muahid1312/MoneyTrack/actions/runs/48247289706/artifacts/16256388988): both mini PDFs are one page. The four-sheet AFN sample recalculated in LibreOffice: 10,000 received, 6,750 spent, 3,250 returnable. Checked chart, filters, and sheet structure, not native Excel or Google Sheets.
- Local `python3 tool/check_sqlite.py`: populated schema 1–7 to 8 upgrade fixtures, 11 rollback/receipt/history checks passed. Synthetic fixtures do not prove a signed in-place upgrade.
- Baseline `planning_migration_test.dart`, `wallet_finance_test.dart`, `backup_restore_test.dart`, `group_fund_test.dart`, and the passing cases of `managed_fund_test.dart` cover transactional rollback, portable restore, atomic transfers, and fixed-point ledger/reimbursement behavior.

## Stabilization verification

- Flutter 3.35.7: reproduced the original failure after font initialization; directly catching the same error in the test did not eliminate the failure. Moving the oversize guard ahead of asynchronous font asset loading eliminated it. The regression still verifies the exact rejection and all 220-purchase totals, and no line limit was removed.
- The full local Flutter suite passed **165 tests**. Synthetic report fixtures include an empty period, AFN, JPY, and KWD with a refund, plus mixed Dari/English data. PDF text and spreadsheet amount formats/cached values passed their sample checks.
- Rendered the updated mixed-script PDF, checked the formerly overlapping words, the refund reference, and the single-line English mini reference. PDF layout and Vazirmatn are retained.
- This document travels with the stabilization commit. Exact-commit GitHub Actions and Android artifact links should be added to release evidence after CI completes; a local suite is not a release build.

## Development tracker and defect register

| ID | Status | Result or next gate | Files/evidence |
|---|---|---|---|
| MT0-01 | 🟢 | Reproduced locally; early guard fixes the failure with unchanged protection and a stricter assertion. | `test/managed_fund_test.dart`, `fund_invoice.dart`, report validation run above |
| MT0-02 | 🟢 | Verified PDF-only spacing correction on the mixed-script sample; other inputs and devices are not implied. | `fund_invoice.dart` and generated mixed-script samples |
| MT0-03 | 🟢 | Verified KWD and JPY positive amounts, negative refunds, and currency-specific XLSX cell formats; native spreadsheet rendering remains separate. | `fund_invoice.dart`, `fund_workbook.dart`, `test/managed_fund_test.dart` |
| MT0-04 | 🟢 | Synthetic SQLite migration, rollback, receipt restore, and history checks passed locally on the baseline. | `tool/check_sqlite.py`; no changes required |
| MT0-05 | 🔴 | Google Sheets preserved formulas, filters, freeze panes and Dari RTL, but dropped the original chart. Fix the literal chart end-row token and verify the actual new export. Native Excel remains open. | Workbook artifact above |
| MT0-06 | 🔴 | Test offline native save/print/share, canceled picker, insufficient storage and partial destination files. Temporary-file cleanup and basic corruption checks are not proof for a destination provider. | `DocumentBridge.kt`, `report_exporter.dart`, release QA checklist |
| MT0-07 | 🔴 | Build Android on the same passing commit; current application ID is com.moneytrack.moneytrack and the manifest build identifies as 3.4.0+8. Confirm the intended release version, signing identity and increasing version code; rehearse upgrade and restore with populated test data. | `pubspec.yaml`, Android Gradle config, backup and migration fixtures |
| MT0-08 | 🔴 | Inspect release logs on Android and confirm no private financial data escapes. Device testing is reserved for the product owner. | Device checklist and redacted test evidence |
| MT0-09 | 🔴 | Screen-to-PDF-to-XLSX parity across empty, refund, reversal, reimbursement and large periods. Existing tests cover parts of this, not the full user flow. | Fund period and managed fund tests |

## Android handoff checklist

1. Record candidate commit, APK SHA-256, app ID, version code and signer; compare with the intended installed build. A debug APK is a clean-device candidate only unless signatures match. Do not uninstall an existing app to force installation.
2. Make an encrypted backup and verify its restore on a spare test installation before trying an in-place upgrade. Compare records, balances, receipts, settings and all three finance modules.
3. With airplane mode on, run the AFN sample above and compare the dashboard with A4 PDF, 80 mm mini PDF and XLSX. Repeat in Dari, with a selected date range, an advance/reimbursement, a merchant refund and a reversal.
4. Try a large report and an empty period. Cancel save/share, check print preview, test storage-full recovery and verify that no report operation changes balances. Check fallback to A4 for an oversized receipt.
5. Report device/OS and any visible defects with synthetic data. Release requires these checks, a separate signed upgrade gate, and explicit owner approval.

## Chart compatibility addendum

- Google Sheets imported the exact `11c6add` AFN and Dari KWD workbooks. It retained formulas and correct totals, filters, freeze panes and Dari right-to-left formatting, but dropped both embedded charts.
- The chart formulas contained a literal `$end` instead of the final row number. An A/B import of the same AFN workbook with only the two chart ranges corrected retained the chart in Google Sheets. The exporter now interpolates the numeric end row and CI checks the chart references for one and multiple categories.
- The debug APK for `11c6add` was compiled and signature-verified (com.moneytrack.moneytrack, version 3.4.0, code 8). It predates this chart correction and its signer does not establish compatibility with any installed release. Use only a clean test target until an exact new APK and a signed migration rehearsal are verified.

## v5 boundary

No v5 implementation. Existing transfers, budgets, savings goals and recurring rules already overlap with proposals. Reconcile remaining gaps and present a final, approval-ready specification only after the Phase 0 gate passes.

## Single-phone smoke testing

Use only the `moneytrack-isolated-qa` artifact when the production app is already installed. The explicit `MONEYTRACK_ISOLATED_QA=1` build flag only changes the Android debug variant. This build has package `com.moneytrack.moneytrack.qa`, launcher name **MoneyTrack QA**, and its own private file-provider authority and data directory. The regular app keeps package `com.moneytrack.moneytrack` and the **MoneyTrack** label. The CI workflow verifies the isolated APK's identity and writes a SHA-256 checksum before upload.

Start with synthetic transactions in **MoneyTrack QA**. Do not uninstall the regular app, choose an installer offer to update it, or give the QA app a real financial backup. Side-by-side smoke testing and an in-place signed upgrade are different gates.
