# Adapted from upstream PR #246 / #221. Resource is already route-qualified.
function Invoke-AzureStorageBlobUploadRenew {
    param([Parameter(Mandatory)][string]$Resource)
    if ($Resource -notmatch '^deviceAppManagement/mobileApps/[^?]+/files/[^/?]+$') {
        throw 'Invalid Intune content file resource for SAS renewal.'
    }
    $null=Invoke-MSGraphOperation -Post -APIVersion Beta -Resource "$Resource/renewUpload" -Body '{}'
    for ($i=0;$i -lt 24;$i++) {
        $result=Invoke-MSGraphOperation -Get -APIVersion Beta -Resource $Resource
        if ($result.uploadState -eq 'azureStorageUriRenewalSuccess') {
            Assert-IntuneStorageUri $result.azureStorageUri
            return $result.azureStorageUri
        }
        if ($result.uploadState -in @('azureStorageUriRenewalFailed','azureStorageUriRenewalTimedOut')) {throw 'SAS renewal failed.'}
        if ($i -lt 23) {Start-Sleep -Seconds 5}
    }
    throw 'SAS renewal did not complete within the polling limit.'
}
