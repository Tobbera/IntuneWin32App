# Adapted from upstream IntuneWin32App 1.5.0 and PR #246.
# 6 MiB blocks, bounded retries, same-blob renewal and redacted errors.
# File sizes and offsets remain Int64. BinaryReader.ReadBytes only receives a bounded block size.
function Get-IntuneUploadBlockLength {
    param([long]$Length,[long]$Offset,[int]$BlockSize)
    if ($Length -le 0 -or $Offset -lt 0 -or $Offset -ge $Length -or $BlockSize -le 0) {
        throw 'Invalid upload block bounds.'
    }
    return [int][Math]::Min([long]$BlockSize, [long]($Length - $Offset))
}
function Invoke-AzureStorageBlobUpload {
    param([Parameter(Mandatory)][string]$StorageUri,[Parameter(Mandatory)][string]$FilePath,[Parameter(Mandatory)][string]$Resource)
    $ErrorActionPreference='Stop'
    Assert-IntuneStorageUri $StorageUri
    $size=6MB
    $ids=New-Object 'System.Collections.Generic.List[string]'
    $reader=New-Object IO.BinaryReader([IO.File]::Open($FilePath,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read))
    $timer=[Diagnostics.Stopwatch]::StartNew()
    function Update-UploadSas {
        param([string]$Current)
        Update-AccessTokenIfRequired -RenewalThresholdMinutes 10
        $renewed=Invoke-AzureStorageBlobUploadRenew -Resource $Resource
        Assert-IntuneStorageUri -StorageUri $renewed -PreviousUri $Current
        $timer.Restart()
        return $renewed
    }
    try {
        $length=$reader.BaseStream.Length
        if ($length -le 0) {throw 'Cannot upload empty content.'}
        $blockCount=[Math]::Ceiling($length/$size)
        if ($blockCount -gt 50000) {throw 'Content exceeds Azure Storage block count limit.'}
        $count=[int]$blockCount
        Start-Sleep -Seconds 2
        for ($i=0;$i -lt $count;$i++) {
            Update-AccessTokenIfRequired -RenewalThresholdMinutes 10
            if ($timer.ElapsedMilliseconds -ge 450000) {$StorageUri=Update-UploadSas $StorageUri}
            $id=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($i.ToString('000000')))
            $need=Get-IntuneUploadBlockLength -Length $length -Offset ([long]$i*$size) -BlockSize $size
            $bytes=$reader.ReadBytes($need)
            if ($bytes.Length -ne $need) {throw 'Content changed or was truncated during upload.'}
            Write-Progress -Activity 'Uploading Intune content' -Status "Block $($i+1) of $count" -PercentComplete (($i+1)*100/$count)
            for ($attempt=1;$attempt -le 4;$attempt++) {
                try {
                    Invoke-AzureStorageBlobUploadChunk -StorageUri $StorageUri -ChunkID $id -Bytes $bytes
                    break
                } catch {
                    if ($attempt -eq 4) {throw "Block $($i+1) upload failed after 4 attempts; content not committed."}
                    if ($_.Exception.Message -match 'HTTP 403' -or $timer.ElapsedMilliseconds -ge 450000) {$StorageUri=Update-UploadSas $StorageUri}
                    Write-Warning "Block $($i+1) failed, retry $attempt of 3."
                    Start-Sleep -Seconds (2*$attempt)
                }
            }
            $ids.Add($id)
        }
        Update-AccessTokenIfRequired -RenewalThresholdMinutes 10
        if ($timer.ElapsedMilliseconds -ge 450000) {$StorageUri=Update-UploadSas $StorageUri}
        for ($attempt=1;$attempt -le 4;$attempt++) {
            try {
                Invoke-AzureStorageBlobUploadFinalize -StorageUri $StorageUri -ChunkID $ids.ToArray()
                break
            } catch {
                if ($attempt -eq 4) {throw 'Storage blocklist commit failed after 4 attempts.'}
                if ($_.Exception.Message -match 'HTTP 403' -or $timer.ElapsedMilliseconds -ge 450000) {$StorageUri=Update-UploadSas $StorageUri}
                Write-Warning "Storage blocklist commit failed, retry $attempt of 3."
                Start-Sleep -Seconds (2*$attempt)
            }
        }
    } finally {
        $reader.Dispose()
        $timer.Stop()
        Write-Progress -Activity 'Uploading Intune content' -Completed
    }
}
