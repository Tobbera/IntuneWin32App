# Adapted from upstream IntuneWin32App 1.5.0 (Nickolaj Andersen).
function Invoke-AzureStorageBlobUploadChunk {
    param([Parameter(Mandatory)][string]$StorageUri,[Parameter(Mandatory)][string]$ChunkID,[Parameter(Mandatory)][byte[]]$Bytes)
    Assert-IntuneStorageUri $StorageUri
    $uri=$StorageUri+'&comp=block&blockid='+[uri]::EscapeDataString($ChunkID)
    try {
        $null=Invoke-WebRequest -Uri $uri -Method Put -ContentType 'application/octet-stream' -Headers @{'x-ms-blob-type'='BlockBlob'} -Body $Bytes -UseBasicParsing -TimeoutSec 120 -MaximumRedirection 0 -ErrorAction Stop -Verbose:$false -Debug:$false
    } catch {
        $status=0
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {$status=[int]$_.Exception.Response.StatusCode}
        throw "Azure Storage block upload failed (HTTP $status)."
    }
}
