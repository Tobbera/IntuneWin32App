# Shared Graph transport. Retry only explicit throttling and safe reads.
# Never emit authorization, request bodies, response bodies, or full URLs.
function Invoke-IntuneGraphHttp {
    param([string]$Uri,[string]$Method,$Body,[string]$ContentType='application/json')
    $u=$null
    if (-not [uri]::TryCreate($Uri,[UriKind]::Absolute,[ref]$u) -or $u.Scheme -ne 'https' -or
        $u.Host -ne 'graph.microsoft.com' -or -not $u.IsDefaultPort -or $u.UserInfo -or $u.Fragment -or
        $u.AbsolutePath -notmatch '^/(beta|v1\.0)/') {
        throw 'Invalid Microsoft Graph request destination.'
    }
    # Classify known routes, never print the raw path or query.
    $operation=switch -Regex ($u.AbsolutePath) {
        '/mobileApps/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $clientRequestId=[guid]::NewGuid().ToString()
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization;'client-request-id'=$clientRequestId;'return-client-request-id'='true'};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                $requestId='unavailable'
                $parsed=[guid]::Empty
                if ($response -and $response.Headers -and [guid]::TryParse([string]$response.Headers['request-id'],[ref]$parsed)) {$requestId=$parsed.ToString()}
                $utc=[DateTimeOffset]::UtcNow.ToString('o')
                throw "Microsoft Graph $Method failed (HTTP $status). Operation=$operation; UTC=$utc; RequestId=$requestId; ClientRequestId=$clientRequestId. Inspect publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {if ($Method -eq 'POST') {'CreateApp'} else {'ListApps'};break}
        '/contentVersions/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'CreateContentVersion';break}
        '/files/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'CreateContentFile';break}
        '/commit/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'CommitContentFile';break}
        '/renewUpload/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'RenewStorageUri';break}
        '/assignments/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'Assignments';break}
        '/assign/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {'AssignApp';break}
        '/mobileApps/[0-9a-f-]{36}/?$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
 {if ($Method -eq 'PATCH') {'UpdateApp'} else {'ReadApp'};break}
        default {'GraphOperation'}
    }
    for ($attempt=1;$attempt -le 6;$attempt++) {
        Update-AccessTokenIfRequired
        if (-not $Global:AuthenticationHeader.Authorization) {throw 'Graph authorization is missing.'}
        $p=@{Uri=$Uri;Method=$Method;Headers=@{Authorization=$Global:AuthenticationHeader.Authorization};ErrorAction='Stop';Verbose=$false;Debug=$false;TimeoutSec=120;MaximumRedirection=0}
        if ($Method -in @('POST','PATCH','PUT')) {
            if ($Body -is [string] -and $ContentType -like 'application/json*') {
                $p.Body=[Text.Encoding]::UTF8.GetBytes($Body)
                $p.ContentType='application/json; charset=utf-8'
            } else {$p.Body=$Body;$p.ContentType=$ContentType}
        }
        try {
            return Invoke-RestMethod @p
        } catch {
            $status=0
            $response=$_.Exception.Response
            if ($response -and $response.StatusCode) {$status=[int]$response.StatusCode}
            $retry=$status -eq 429 -or ($Method -eq 'GET' -and $status -in @(502,503,504))
            if (-not $retry -or $attempt -eq 6) {
                throw "Microsoft Graph $Method failed (HTTP $status). Inspect the service and publication journal before retrying."
            }
            $seconds=0
            $header=$response.Headers['Retry-After']
            if (-not [int]::TryParse([string]$header,[ref]$seconds) -or $seconds -lt 1) {
                $date=[DateTimeOffset]::MinValue
                if ([DateTimeOffset]::TryParse([string]$header,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal,[ref]$date)) {
                    $seconds=[Math]::Max(1,[int][Math]::Ceiling(($date-[DateTimeOffset]::UtcNow).TotalSeconds))
                } else {$seconds=[int][Math]::Pow(2,$attempt)}
            }
            if ($seconds -gt 300) {throw 'Graph requested a retry delay longer than 300 seconds; retry later.'}
            Write-Warning "Microsoft Graph HTTP $status; retry $attempt of 5."
            Start-Sleep -Seconds $seconds
        }
    }
}
