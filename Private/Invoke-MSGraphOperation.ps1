function Invoke-MSGraphOperation {
    <#
    .SYNOPSIS
        Perform a specific call to Intune Graph API, either as GET, POST, PATCH or DELETE methods.

    .DESCRIPTION
        Perform a specific call to Intune Graph API, either as GET, POST, PATCH or DELETE methods.
        This function handles nextLink objects including throttling based on retry-after value from Graph response.

    .PARAMETER Get
        Switch parameter used to specify the method operation as 'GET'.

    .PARAMETER Post
        Switch parameter used to specify the method operation as 'POST'.

    .PARAMETER Patch
        Switch parameter used to specify the method operation as 'PATCH'.

    .PARAMETER Put
        Switch parameter used to specify the method operation as 'PUT'.

    .PARAMETER Delete
        Switch parameter used to specify the method operation as 'DELETE'.

    .PARAMETER Resource
        Specify the full resource path, e.g. deviceManagement/auditEvents.

    .PARAMETER Body
        Specify the body construct.

    .PARAMETER APIVersion
        Specify to use either 'Beta' or 'v1.0' API version.

    .PARAMETER ContentType
        Specify the content type for the graph request.

    .NOTES
        Author:      Nickolaj Andersen & Jan Ketil Skanke
        Contact:     @JankeSkanke @NickolajA
        Created:     2020-10-11
        Updated:     2026-01-18

        Version history:
        1.0.0 - (2020-10-11) Function created
        1.0.1 - (2020-11-11) Tested and verified for rate-limit and nextLink
        1.0.2 - (2021-04-12) Adjusted for usage in MSGraphRequest module
        1.0.3 - (2021-08-19) Fixed bug to handle single result
        1.0.4 - (2021-09-08) Added cross platform support for error details and fixed an error where StreamReader was used but not supported on newer PS versions.
                             Fixed bug to handle empty results when using GET operation.
        1.0.5 - (2026-01-04) Added sophisticated retry logic with exponential backoff, Retry-After header support, and transient error handling.
        1.0.6 - (2026-01-04) Implemented automatic token refresh using Update-AccessTokenFromRefreshToken when token expires.
                             Supports up to 10 retry attempts with intelligent delay calculation based on Graph API throttling responses.
        1.0.7 - (2026-01-18) Fixed Issue #208: Ensured offline_access scope is included in automatic token refresh to maintain refresh token continuity
        1.0.8 - (2026-11-03) Empty collection responses now return an empty result instead of the raw response object (#206). Throttled requests without a
                             Retry-After header are retried with exponential backoff and Retry-After is read correctly on PowerShell 6+ (#203).
                             JSON bodies are sent as UTF-8 on Windows PowerShell 5.1 (#34). Token renewal works for all flows and missing authentication
                             throws a terminating error instead of using break (#225, #228).
    #>
    param(
        [parameter(Mandatory = $true, ParameterSetName = "GET", HelpMessage = "Switch parameter used to specify the method operation as 'GET'.")]
        [switch]$Get,

        [parameter(Mandatory = $true, ParameterSetName = "POST", HelpMessage = "Switch parameter used to specify the method operation as 'POST'.")]
        [switch]$Post,

        [parameter(Mandatory = $true, ParameterSetName = "PATCH", HelpMessage = "Switch parameter used to specify the method operation as 'PATCH'.")]
        [switch]$Patch,

        [parameter(Mandatory = $true, ParameterSetName = "PUT", HelpMessage = "Switch parameter used to specify the method operation as 'PUT'.")]
        [switch]$Put,

        [parameter(Mandatory = $true, ParameterSetName = "DELETE", HelpMessage = "Switch parameter used to specify the method operation as 'DELETE'.")]
        [switch]$Delete,

        [parameter(Mandatory = $true, ParameterSetName = "GET", HelpMessage = "Specify the full resource path, e.g. deviceManagement/auditEvents.")]
        [parameter(Mandatory = $true, ParameterSetName = "POST")]
        [parameter(Mandatory = $true, ParameterSetName = "PATCH")]
        [parameter(Mandatory = $true, ParameterSetName = "PUT")]
        [parameter(Mandatory = $true, ParameterSetName = "DELETE")]
        [ValidateNotNullOrEmpty()]
        [string]$Resource,

        [parameter(Mandatory = $true, ParameterSetName = "POST", HelpMessage = "Specify the body construct.")]
        [parameter(Mandatory = $true, ParameterSetName = "PATCH")]
        [parameter(Mandatory = $true, ParameterSetName = "PUT")]
        [ValidateNotNullOrEmpty()]
        [System.Object]$Body,

        [parameter(Mandatory = $false, ParameterSetName = "GET", HelpMessage = "Specify to use either 'Beta' or 'v1.0' API version.")]
        [parameter(Mandatory = $false, ParameterSetName = "POST")]
        [parameter(Mandatory = $false, ParameterSetName = "PATCH")]
        [parameter(Mandatory = $false, ParameterSetName = "PUT")]
        [parameter(Mandatory = $false, ParameterSetName = "DELETE")]
        [ValidateNotNullOrEmpty()]
        [ValidateSet("Beta", "v1.0")]
        [string]$APIVersion = "v1.0",

        [parameter(Mandatory = $false, ParameterSetName = "GET", HelpMessage = "Specify the content type for the graph request.")]
        [parameter(Mandatory = $false, ParameterSetName = "POST")]
        [parameter(Mandatory = $false, ParameterSetName = "PATCH")]
        [parameter(Mandatory = $false, ParameterSetName = "PUT")]
        [parameter(Mandatory = $false, ParameterSetName = "DELETE")]
        [ValidateNotNullOrEmpty()]
        [ValidateSet("application/json", "image/png")]
        [string]$ContentType = "application/json"
    )
    Process {
        $method=$PSCmdlet.ParameterSetName
        $uri="https://graph.microsoft.com/$APIVersion/$Resource"
        $seen=@{}
        $results=New-Object 'System.Collections.Generic.List[object]'
        do {
            if ($seen.ContainsKey($uri)) {throw 'Repeated Microsoft Graph pagination URL.'}
            $seen[$uri]=$true
            $response=Invoke-IntuneGraphHttp -Uri $uri -Method $method -Body $Body -ContentType $ContentType
            $isCollection=$null -ne $response -and $null -ne $response.PSObject.Properties['value'] -and ($response.value -is [array] -or $null -eq $response.value)
            if ($isCollection) {
                foreach ($item in $response.value) {if ($null -ne $item) {$results.Add($item)}}
            } elseif ($null -ne $response -and -not ($response -is [string] -and -not $response)) {
                $results.Add($response)
            }
            $uri=[string]$response.'@odata.nextLink'
            if ($uri -and ($method -ne 'GET' -or -not $isCollection)) {throw 'Unexpected Graph pagination.'}
        } while ($uri)
        return $results.ToArray()
    }
}
