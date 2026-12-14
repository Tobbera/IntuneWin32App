# Windows PowerShell 5.1. No real network calls; certificate signing is local.
& {
    $ErrorActionPreference='Stop'
    $root=Split-Path $PSScriptRoot -Parent
    function Assert-Equal($expected,$actual,[string]$message) {
        if ([string]$expected -cne [string]$actual) {throw "FAIL: $message (expected $expected, got $actual)"}
        Write-Host "PASS: $message"
    }
    function Assert-Throws([scriptblock]$action,[string]$message,[string]$pattern='*') {
        $caught=$null
        try {& $action | Out-Null} catch {$caught=$_}
        if (-not $caught -or $caught.Exception.Message -notlike $pattern) {throw "FAIL: $message"}
        if ($caught.Exception.Message -match 'FAKE_SECRET') {throw 'FAIL: secret in exception'}
        Write-Host "PASS: $message"
    }
    $module=Import-Module (Join-Path $root 'IntuneWin32App.psd1') -Force -PassThru -ErrorAction Stop
    Assert-Equal '1.5.0.3' $module.Version.ToString() 'module imports without MSAL.PS dependency'
    foreach ($file in Get-ChildItem (Join-Path $root 'Private'),(Join-Path $root 'Public') -Filter '*.ps1') {
        . $file.FullName
    }
    function Start-Sleep {param($Seconds)}
    Add-Type -TypeDefinition @'
using System;
using System.Net;
public class OfflineGraphResponse {
    public int StatusCode { get; set; }
    public WebHeaderCollection Headers { get; set; }
    public OfflineGraphResponse(int code) { StatusCode=code; Headers=new WebHeaderCollection(); }
}
public class OfflineGraphException : Exception {
    public OfflineGraphResponse Response { get; private set; }
    public OfflineGraphException(int code) : base("FAKE_SECRET") { Response=new OfflineGraphResponse(code); }
}
'@
    $tmp=Join-Path ([IO.Path]::GetTempPath()) ('IntuneModule-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($tmp)
    $state=@{Calls=0;Mode='Token';TokenCalls=0;Body=$null;Headers=$null;Status=0;Assertions=@();ChunkCalls=0;FinalizeCalls=0}
    $tenant='11111111-1111-1111-1111-111111111111'
    $client='22222222-2222-2222-2222-222222222222'
    $cert=$null
    function Invoke-RestMethod {
        [CmdletBinding()]param($Method,$Uri,$Body,$Headers,$ContentType,$TimeoutSec,$MaximumRedirection)
        $state.Calls++
        if ($Uri -like 'https://login.microsoftonline.com/*') {
            if ($state.Mode -eq 'TokenFailure') {throw (New-Object OfflineGraphException(401))}
            if ($Uri -ne "https://login.microsoftonline.com/$tenant/oauth2/v2.0/token") {throw 'Wrong token destination.'}
            $state.TokenCalls++
            $state.Assertions+=@($Body.client_assertion)
            return [pscustomobject]@{access_token='FAKE_SECRET_TOKEN';expires_in=3600}
        }
        if ($Uri -notlike 'https://graph.microsoft.com/*' -and $Uri -notlike 'https://test.blob.core.windows.net/*') {throw 'Unexpected mock destination.'}
        $state.Body=$Body;$state.Headers=$Headers;$state.ContentType=$ContentType
        switch ($state.Mode) {
            'Empty' {return [pscustomobject]@{value=@()}}
            'Single' {return [pscustomobject]@{value=@([pscustomobject]@{id='one'})}}
            'Entity' {return [pscustomobject]@{id='one'}}
            'Page' {
                if ($Uri -like '*page2') {return [pscustomobject]@{value=@([pscustomobject]@{id='two'})}}
                return [pscustomobject]@{value=@([pscustomobject]@{id='one'});'@odata.nextLink'='https://graph.microsoft.com/beta/page2'}
            }
            'BadPage' {return [pscustomobject]@{value=@();'@odata.nextLink'='https://example.invalid/beta/page2'}}
            'Fail' {throw (New-Object OfflineGraphException($state.Status))}
            'Retry' {
                if ($state.Calls -eq 1) {throw (New-Object OfflineGraphException(429))}
                return [pscustomobject]@{id='one'}
            }
            'Finalize' {$state.FinalizeCalls++;return}
            default {throw 'Unexpected mock state.'}
        }
    }
    function Invoke-WebRequest {
        [CmdletBinding()]param($Uri,$Method,$ContentType,$Headers,$Body,[switch]$UseBasicParsing,$TimeoutSec,$MaximumRedirection)
        $state.ChunkCalls++
        $state.ChunkBytes=$Body
        $state.ChunkUri=$Uri
        if ($state.Mode -eq 'ChunkFail') {throw (New-Object OfflineGraphException(403))}
        return [pscustomobject]@{StatusCode=201}
    }
    try {
        $cert=New-SelfSignedCertificate -Subject ('CN=IntuneOffline-'+[guid]::NewGuid().ToString('N')) -CertStoreLocation 'Cert:\CurrentUser\My' -KeyAlgorithm RSA -KeyLength 2048 -KeyExportPolicy NonExportable -Provider 'Microsoft Software Key Storage Provider' -NotAfter (Get-Date).AddDays(1)
        $out=@(Connect-MSIntuneGraph -TenantID $tenant -ClientID $client -ClientCert $cert)
        Assert-Equal 0 $out.Count 'certificate connect does not output bearer token'
        Assert-Equal 1 $state.TokenCalls 'native token acquisition'
        Assert-Equal $tenant $Global:AccessTokenTenantID 'tenant stored'
        Assert-Equal $client $Global:AccessTokenClientID 'client stored'
        Assert-Equal $false $Global:AuthenticationHeader.ContainsKey('ExpiresOn') 'no ExpiresOn HTTP header'
        # Verify the actual locally signed client assertion.
        $parts=$state.Assertions[0].Split('.')
        function Convert-Base64Url([string]$v) {
            $v=$v.Replace('-','+').Replace('_','/')
            while ($v.Length % 4) {$v+='='}
            return ,([Convert]::FromBase64String($v))
        }
        $rsa=[Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPublicKey($cert)
        try {
            $ok=$rsa.VerifyData([Text.Encoding]::UTF8.GetBytes($parts[0]+'.'+$parts[1]),(Convert-Base64Url $parts[2]),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)
            Assert-Equal $true $ok 'non-exportable certificate signs valid JWT'
        } finally {$rsa.Dispose()}
        $claims=[Text.Encoding]::UTF8.GetString((Convert-Base64Url $parts[1])) | ConvertFrom-Json
        Assert-Equal $client $claims.iss 'assertion issuer'
        Assert-Equal $true ($claims.exp -gt [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) 'assertion UTC expiry'
        $culture=[Threading.Thread]::CurrentThread.CurrentCulture
        try {
            foreach ($name in @('sv-SE','en-GB','de-DE','en-US')) {
                [Threading.Thread]::CurrentThread.CurrentCulture=[Globalization.CultureInfo]::GetCultureInfo($name)
                Assert-Equal $true (Test-AccessToken -RenewalThresholdMinutes 0) "valid token in $name"
            }
        } finally {[Threading.Thread]::CurrentThread.CurrentCulture=$culture}
        $Global:AccessToken.ExpiresOn=[datetime]::UtcNow.AddMinutes(-1)
        Update-AccessTokenIfRequired -RenewalThresholdMinutes 10
        Assert-Equal 2 $state.TokenCalls 'expired certificate token renewed without prompt'
        Assert-Equal $true (Test-AccessToken -RenewalThresholdMinutes 0) 'renewed token valid'

        $state.Mode='Empty'
        Assert-Equal 0 @(Invoke-MSGraphOperation -Get -Resource 'deviceAppManagement/mobileApps').Count 'empty collection returns no bogus object'
        $state.Mode='Single'
        Assert-Equal 1 @(Invoke-MSGraphOperation -Get -Resource 'deviceAppManagement/mobileApps').Count 'one Graph item on PS5.1'
        $state.Mode='Page'
        Assert-Equal 2 @(Invoke-MSGraphOperation -Get -APIVersion Beta -Resource 'deviceAppManagement/mobileApps').Count 'Graph paging'
        $state.Mode='BadPage'
        Assert-Throws {Invoke-MSGraphOperation -Get -Resource 'deviceAppManagement/mobileApps'} 'untrusted pagination blocked' '*destination*'
        $state.Mode='Entity'
        $json='{"name":"R' + [char]0xE4 + 'ksm' + [char]0xF6 + 'rg' + [char]0xE5 + 's"}'
        $null=Invoke-MSGraphOperation -Post -Resource 'deviceAppManagement/mobileApps' -Body $json
        Assert-Equal $json ([Text.Encoding]::UTF8.GetString($state.Body)) 'JSON sent as UTF8 bytes'
        Assert-Equal 'application/json; charset=utf-8' $state.ContentType 'JSON content type'
        Assert-Equal $false $state.Headers.ContainsKey('ExpiresOn') 'transport only sends authorization header'
        $state.Mode='Fail';$state.Status=503;$state.Calls=0
        Assert-Throws {Invoke-MSGraphOperation -Post -Resource 'deviceAppManagement/mobileApps' -Body '{}'} 'ambiguous POST failure stops' '*HTTP 503*'
        Assert-Equal 1 $state.Calls 'no automatic POST retry on 503'
        Assert-Throws {Invoke-MSGraphOperation -Post -Resource 'deviceAppManagement/mobileApps' -Body '{}'} 'failure includes safe operation and correlation ID' '*Operation=CreateApp*UTC=*RequestId=*ClientRequestId=*'
        Assert-Equal $true $state.Headers.ContainsKey('client-request-id') 'correlation header sent'
        $state.Mode='Fail';$state.Status=400
        Assert-Throws {Invoke-MSGraphOperation -Get -Resource 'deviceAppManagement/mobileApps'} 'GET failure is terminating, no false empty result' '*HTTP 400*'
        $state.Mode='Retry';$state.Calls=0
        $null=Invoke-MSGraphOperation -Get -Resource 'deviceAppManagement/mobileApps'
        Assert-Equal 2 $state.Calls '429 without Retry-After retries'
        $sas='https://test.blob.core.windows.net/a/b?sig=FAKE_SECRET_OLD'
        $newSas='https://test.blob.core.windows.net/a/b?sig=FAKE_SECRET_NEW'
        Assert-Throws {Assert-IntuneStorageUri 'https://example.invalid/a/b?sig=FAKE_SECRET'} 'non-storage URI rejected'
        Assert-Throws {Assert-IntuneStorageUri 'https://test.blob.core.windows.net/a/c?sig=FAKE_SECRET' -PreviousUri $sas} 'renewal cannot change blob'
        $state.Mode='ChunkFail'
        Assert-Throws {Invoke-AzureStorageBlobUploadChunk -StorageUri $sas -ChunkID 'AA==' -Bytes ([byte[]](0,127,255))} 'chunk HTTP error redacted' '*HTTP 403*'
        $state.Mode='ChunkOK'
        $null=Invoke-AzureStorageBlobUploadChunk -StorageUri $sas -ChunkID 'AA==' -Bytes ([byte[]](0,127,255))
        Assert-Equal '00-7F-FF' ([BitConverter]::ToString($state.ChunkBytes)) 'binary data preserved'
        Assert-Equal $true ($state.ChunkUri -match 'blockid=AA%3D%3D') 'block id escaped'
        $state.Mode='Finalize'
        $null=Invoke-AzureStorageBlobUploadFinalize -StorageUri $sas -ChunkID @('AA==','AQ==')
        Assert-Equal $true ([Text.Encoding]::UTF8.GetString($state.Body) -match '<Latest>AA==</Latest>') 'block list submitted'
        # Large-file arithmetic without creating a multi-GB test file or making network calls.
        $blockSize=6MB
        foreach ($length in @([long]2147483647,[long]2147483648,[long]4294967296,[long]5596449008,[long](30GB))) {
            $count=[int][Math]::Ceiling($length/$blockSize)
            $total=[long]0
            for ($block=0;$block -lt $count;$block++) {
                $offset=[long]$block*$blockSize
                $need=Get-IntuneUploadBlockLength -Length $length -Offset $offset -BlockSize $blockSize
                if ($need -le 0 -or $need -gt $blockSize -or $need -isnot [int]) {throw "Invalid block length for $length at $offset"}
                $total+=$need
            }
            Assert-Equal $length $total "all blocks cover $length bytes exactly"
        }
        Assert-Equal $blockSize (Get-IntuneUploadBlockLength -Length 5596449008 -Offset 0 -BlockSize $blockSize) 'AutoCAD first block fits Int32'
        Assert-Equal 1 (Get-IntuneUploadBlockLength -Length (6MB+1) -Offset 6MB -BlockSize $blockSize) 'one-byte final block'
        Assert-Throws {Get-IntuneUploadBlockLength -Length 10 -Offset 10 -BlockSize 6MB} 'out-of-range block rejected' '*Invalid upload block bounds*'
        # Exercise real upload orchestrator with controlled chunk/renew/finalize outcomes.
        $state.UploadMode='Renew';$state.UploadCalls=0;$state.Renewals=0;$state.Finalized=0
        function Invoke-AzureStorageBlobUploadChunk {
            param($StorageUri,$ChunkID,$Bytes)
            $state.UploadCalls++
            if ($state.UploadMode -eq 'Fail') {throw 'Azure Storage block upload failed (HTTP 500).'}
            if ($state.UploadCalls -eq 1) {throw 'Azure Storage block upload failed (HTTP 403).'}
            if ($StorageUri -ne $newSas) {throw 'Renewed SAS was not applied.'}
        }
        function Invoke-AzureStorageBlobUploadRenew {param($Resource) $state.Renewals++; $newSas}
        function Invoke-AzureStorageBlobUploadFinalize {
            param($StorageUri,$ChunkID)
            if ($StorageUri -ne $newSas) {throw 'Finalize used old SAS.'}
            $state.Finalized++;$state.FinalizedIds=@($ChunkID)
        }
        $bin=Join-Path $tmp 'mock.bin'
        [IO.File]::WriteAllBytes($bin,(New-Object byte[] (6MB+1)))
        $resource='deviceAppManagement/mobileApps/a/microsoft.graph.win32LobApp/contentVersions/1/files/b'
        $null=Invoke-AzureStorageBlobUpload -StorageUri $sas -FilePath $bin -Resource $resource
        Assert-Equal 3 $state.UploadCalls '403 retry then two successful blocks'
        Assert-Equal 1 $state.Renewals 'SAS renewed once'
        Assert-Equal 2 $state.FinalizedIds.Count 'finalization uses exactly uploaded block IDs'
        $state.UploadMode='Fail';$state.UploadCalls=0;$state.Finalized=0
        Assert-Throws {Invoke-AzureStorageBlobUpload -StorageUri $sas -FilePath $bin -Resource $resource} 'persistent block failure terminates' '*failed after 4 attempts*'
        Assert-Equal 4 $state.UploadCalls 'bounded upload retry'
        Assert-Equal 0 $state.Finalized 'no finalize after failed chunk'
        $file=[IO.File]::Open($bin,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        $file.Dispose()
        Write-Host 'PASS: failed upload releases file handle'
        $rule=New-IntuneWin32AppRequirementRule -Architecture All -MinimumSupportedWindowsRelease W11_24H2
        Assert-Equal 'x64,x86' $rule.allowedArchitectures 'legacy All excludes ARM64'
        Assert-Equal 'none' $rule.applicableArchitectures 'modern architecture field'
        Assert-Equal 'Windows11_24H2' $rule.minimumSupportedWindowsRelease '24H2 supported'
        $rule=New-IntuneWin32AppRequirementRule -Architecture arm64 -MinimumSupportedWindowsRelease W11_23H2
        Assert-Equal 'arm64' $rule.allowedArchitectures 'ARM64 support'
        $ps=Join-Path $tmp 'Rule.ps1';[IO.File]::WriteAllText($ps,'Write-Output 1.25')
        $rule=New-IntuneWin32AppRequirementRuleScript -FloatOutputDataType -ScriptFile $ps -ScriptContext system -FloatComparisonOperator equal -FloatValue '1.25'
        Assert-Equal '1.25' $rule.detectionValue 'Float requirement validation corrected'
        Assert-Equal 'float' $rule.detectionType 'Float rule type'
        $state.Mode='TokenFailure'
        Assert-Throws {Connect-MSIntuneGraph -TenantID $tenant -ClientID $client -ClientCert $cert} 'failed reconnect does not expose token'
        Assert-Equal $false ([bool]$Global:AuthenticationHeader) 'failed reconnect clears stale header'
        Write-Host 'ALL MODULE MODERNIZATION TESTS PASSED' -ForegroundColor Green
    } finally {
        if ($cert) {Remove-Item -LiteralPath ('Cert:\CurrentUser\My\'+$cert.Thumbprint) -DeleteKey -Force -ErrorAction SilentlyContinue}
        Remove-Variable -Name AccessToken,AuthenticationHeader,AccessTokenTenantID,AccessTokenClientID -Scope Global -ErrorAction SilentlyContinue
        Remove-Module IntuneWin32App -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $tmp -Recurse -Force
    }
}
