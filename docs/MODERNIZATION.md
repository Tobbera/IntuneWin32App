# Modernization candidate 1.5.0.1

Development branch only. Master 21b0c09691d864f30a00d611f568a6fde10b7afb is unchanged. Upstream stable 1.5.0 cff3196000e5bab3943c6c1e1937f05817fd0908; selected unmerged PR #246 193bf9259ed527e37e05ea1dd769840732d60ee2 as a coherent candidate baseline after reviewing overlapping PRs #247, #221, #241–245, #219. Not an official upstream release.

Local hardening: native RSA certificate signing without exporting private keys, typed UTC token expiry, no default bearer output, bounded native blob retries with SAS renewal restricted to same blob, safe transport logs, strict Graph pagination, no ambiguous POST retry, actual PNG conversion/ICO support, legacy All alias (x86+x64), ARM64 and W11_23H2/W11_24H2, Float validation. Publisher does not use AzCopy; automatic download disabled in Add-IntuneWin32App. Public Azure cloud only.

Windows PowerShell 5.1 offline suite: 47 PASS messages at 8c9b8ace6a026bbb93220d051d4df9b4160748c3, https://github.com/Tobbera/IntuneWin32App/actions/runs/47655306247. Real local non-exportable RSA signing, mocked HTTP. No live Entra or Azure storage acceptance. Delegated/device-code/managed identity and other standalone cmdlets not fully integration-tested. Publisher uses this exact code commit as bundle provenance. Do not release until live acceptance and review.

## Candidate 1.5.0.2
Clear Tobbera Modified Build description retains original attribution. Safe operation labels, UTC and GUID-only server/client request IDs in Graph errors; upload step status is visible without verbose payloads. Retry policy unchanged; ambiguous POST failure never blindly retried. Publisher 1.5.0.1 live Citrix test succeeded after operator-authorized retry; new candidate needs separate acceptance.
