$lines = Get-Content 'E:\Projects\DevEcoStudioProjects\YummyTime\entry\src\main\ets\services\DataService.ets' -Encoding UTF8
Write-Host "Total lines: $($lines.Count)"
for ($i = 536; $i -lt 600; $i++) {
    if ($i -lt $lines.Count) {
        Write-Host "$($i+1): $($lines[$i])"
    }
}
