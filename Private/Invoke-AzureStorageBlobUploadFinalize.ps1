# Adapted from upstream IntuneWin32App 1.5.0 (Nickolaj Andersen).
function Invoke-AzureStorageBlobUploadFinalize {
    param([Parameter(Mandatory)][string]$StorageUri,[Parameter(Mandatory)][string[]]$ChunkID)
    Assert-IntuneStorageUri $StorageUri
    $xml='<?xml version="1.0" encoding="utf-8"?><BlockList>'
    foreach ($chunk in $ChunkID) {
        if ($chunk -notmatch '^[A-Za-z0-9+/]+={0,2}$') {throw 'Invalid block identifier.'}
        $xml+='<Latest>'+$chunk+'</Latest>'
    }
    $xml+='</BlockList>'
    try {
        $null=Invoke-RestMethod -Uri ($StorageUri+'&comp=blocklist') -Method Put -ContentType 'application/xml; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($xml)) -TimeoutSec 120 -MaximumRedirection 0 -ErrorAction Stop -Verbose:$false -Debug:$false
    } catch {
        $status=0
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {$status=[int]$_.Exception.Response.StatusCode}
        throw "Azure Storage blocklist commit failed (HTTP $status)."
    }
}
