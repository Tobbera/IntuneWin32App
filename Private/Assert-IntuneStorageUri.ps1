# Validate without including the signed query in any output.
function Assert-IntuneStorageUri {
    param([Parameter(Mandatory)][string]$StorageUri,[string]$PreviousUri)
    $u=$null
    if (-not [uri]::TryCreate($StorageUri,[UriKind]::Absolute,[ref]$u) -or
        $u.Scheme -ne 'https' -or -not $u.IsDefaultPort -or $u.UserInfo -or $u.Fragment -or
        $u.Host -notmatch '^[a-z0-9]+\.blob\.core\.windows\.net$' -or
        $u.Query -notmatch '(?:^\?|&)sig=[^&]+') {
        throw 'Invalid Azure Storage SAS URI (public Azure cloud required).'
    }
    if ($PreviousUri) {
        $old=[uri]$PreviousUri
        if ($old.Host -ne $u.Host -or $old.AbsolutePath -cne $u.AbsolutePath) {
            throw 'Renewed SAS URI points to a different storage blob.'
        }
    }
}
