$file = 'E:\Projects\DevEcoStudioProjects\YummyTime\entry\src\main\ets\services\DataService.ets'
$lines = [System.Collections.ArrayList]@(Get-Content $file -Encoding UTF8)

# Find and replace the insertMessage call to add addUnreadForUser before return
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s+\);\s*$' -and ($i -gt 0) -and ($lines[$i-1] -match 'timestamp: timestamp')) {
        # Found the closing of insertMessage
        $nextLine = $i + 1
        if ($nextLine -lt $lines.Count -and $lines[$nextLine] -match 'return new MessageItem') {
            # Insert addUnreadForUser line
            $indent = '    '
            $lines.Insert($nextLine, $indent + '// 对方未读数 +1')
            $lines.Insert($nextLine + 1, $indent + 'DataService.addUnreadForUser(toUserId, this.currentUser.id);')
            Write-Host "Added addUnreadForUser at line $($nextLine+1)"
            break
        }
    }
}

$lines | Set-Content $file -Encoding UTF8
Write-Host "Done - sendMessage fix"
