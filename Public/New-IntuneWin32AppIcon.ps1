# Preserve local ICO support and actually convert all supported images to PNG.
function New-IntuneWin32AppIcon {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$FilePath)
    $ErrorActionPreference='Stop'
    $file=Get-Item -LiteralPath $FilePath
    if ($file.PSIsContainer -or $file.Extension -notin @('.png','.jpg','.jpeg','.ico')) {throw 'Unsupported icon file.'}
    Add-Type -AssemblyName System.Drawing
    $image=$null;$ico=$null;$stream=$null
    try {
        if ($file.Extension -eq '.ico') {$ico=New-Object Drawing.Icon($file.FullName);$image=$ico.ToBitmap()}
        else {$image=[Drawing.Image]::FromFile($file.FullName)}
        $stream=New-Object IO.MemoryStream
        $image.Save($stream,[Drawing.Imaging.ImageFormat]::Png)
        return [Convert]::ToBase64String($stream.ToArray())
    } finally {
        if ($stream) {$stream.Dispose()}
        if ($image) {$image.Dispose()}
        if ($ico) {$ico.Dispose()}
    }
}
