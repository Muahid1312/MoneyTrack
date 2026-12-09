# MoneyTrack v4 release QA

Status: NOT APPROVED FOR RELEASE. Development branch only.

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
