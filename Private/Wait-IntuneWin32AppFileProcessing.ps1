# Bounded polling. Never turn an empty/error response into success.
function Wait-IntuneWin32AppFileProcessing {
    param([Parameter(Mandatory)][string]$Stage,[Parameter(Mandatory)][string]$Resource)
    for ($i=0;$i -lt 180;$i++) {
        $r=Invoke-MSGraphOperation -Get -APIVersion Beta -Resource $Resource
        if (-not $r -or -not $r.uploadState) {throw 'Intune content file status is missing.'}
        if ($r.uploadState -eq ($Stage+'Success')) {return $r}
        if ($r.uploadState -in @(($Stage+'Failed'),($Stage+'TimedOut'))) {throw "Intune content operation $Stage failed or timed out."}
        if ($r.uploadState -ne ($Stage+'Pending')) {throw "Unexpected Intune content operation state for $Stage."}
        if ($i -lt 179) {Start-Sleep -Seconds 5}
    }
    throw "Intune content operation $Stage exceeded polling limit."
}
