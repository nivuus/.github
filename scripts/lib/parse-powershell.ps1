# Parse the NUL-separated paths read on stdin with the PowerShell language
# parser, without running anything, and print each error as
# path:line:column: message. Exits 1 if any file has a parse error.
#
# Parser.ParseFile is the parser PowerShell itself runs before executing a
# script, so an error here is a script that cannot run at all. It is the
# parser of the pwsh running this file: PowerShell 7 accepts some syntax that
# Windows PowerShell 5.1 rejects (`??`, the ternary operator, `&&`), so a
# clean parse here does not prove a script runs under 5.1.
$ErrorActionPreference = 'Stop'

$paths = [Console]::In.ReadToEnd().Split([char]0, [StringSplitOptions]::RemoveEmptyEntries)
$broken = 0
$errorCount = 0

foreach ($path in $paths) {
    $tokens = $null
    $errors = $null
    $full = [System.IO.Path]::GetFullPath($path)
    [void][System.Management.Automation.Language.Parser]::ParseFile($full, [ref]$tokens, [ref]$errors)
    if ($errors.Count -eq 0) { continue }
    $broken++
    foreach ($e in $errors) {
        $errorCount++
        '{0}:{1}:{2}: {3}' -f $path, $e.Extent.StartLineNumber, $e.Extent.StartColumnNumber, $e.Message
    }
}

'Parsed {0} PowerShell file(s) with pwsh {1}: {2} error(s) in {3} file(s).' -f `
    $paths.Count, $PSVersionTable.PSVersion, $errorCount, $broken
if ($broken -gt 0) { exit 1 }
exit 0
