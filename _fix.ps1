$file = 'E:\Projects\DevEcoStudioProjects\YummyTime\entry\src\main\ets\services\DataService.ets'
$tmpFile = 'E:\Projects\DevEcoStudioProjects\YummyTime\entry\src\main\ets\services\DataService_fixed.ets'
$lines = [System.Collections.ArrayList]@(Get-Content $file -Encoding UTF8)

# Edit 1: Add addUnreadForUser call in sendMessage
for ($i = 0; $i -lt $lines.Count - 1; $i++) {
    $prev = if ($i -gt 0) { $lines[$i-1] } else { '' }
    if ($lines[$i] -match 'return new MessageItem\(id, this\.currentUser\.id' -and $prev -match '\);') {
        $indent = $lines[$i] -replace '^( *).*', '$1'
        $lines.Insert($i, $indent + 'DataService.addUnreadForUser(toUserId, this.currentUser.id);')
        Write-Host "Edit1 done"
        break
    }
}

# Edit 2: Fix getConversations to pass unread count
$alreadyAddedUnread = $false
for ($i = 0; $i -lt $lines.Count - 2; $i++) {
    if ($lines[$i] -match "row\['content'\].*as string" -and $lines[$i+1] -match "row\['timestamp'\].*as number" -and $lines[$i+2] -match '^\s+\)\s*;\s*$') {
        if (-not $alreadyAddedUnread) {
            $indent = $lines[$i] -replace '^( *).*', '$1'
            $lines[$i+1] = $lines[$i+1] + ','
            $lines.Insert($i+2, $indent + 'unread')
            $alreadyAddedUnread = $true
            Write-Host "Edit2 done at line $($i+1)"
        }
    }
}

# Add unread var before the push
for ($i = 0; $i -lt $lines.Count - 1; $i++) {
    if ($lines[$i] -match 'conversations\.push\(new ConversationItem\(') {
        $indent = $lines[$i] -replace '^( *).*', '$1'
        $lines.Insert($i, $indent + 'const unread = DataService.getUnreadCountForPeer(this.currentUser.id, peerId);')
        Write-Host "Edit2b done"
        break
    }
}

# Edit 3: Add 3 new methods after getConversations closing brace
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s+return conversations;\s*$') {
        for ($j = $i + 1; $j -lt [Math]::Min($i + 3, $lines.Count); $j++) {
            if ($lines[$j] -match '^\s+\}\s*$') {
                $methods = @(
                    '',
                    '  /** 新增未读消息计数 */',
                    '  static addUnreadForUser(userId: string, fromPeerId: string): void {',
                    '    const key = `msg_unread_${userId}_${fromPeerId}`;',
                    '    const current = AppStorage.get<number>(key) ?? 0;',
                    '    AppStorage.setOrCreate(key, current + 1);',
                    '  }',
                    '',
                    '  /** 获取未读消息数 */',
                    '  static getUnreadCountForPeer(currentUserId: string, peerId: string): number {',
                    '    return AppStorage.get<number>(`msg_unread_${currentUserId}_${peerId}`) ?? 0;',
                    '  }',
                    '',
                    '  /** 清除未读消息 */',
                    '  clearUnreadCount(peerId: string): void {',
                    '    if (!this.currentUser) return;',
                    '    AppStorage.setOrCreate(`msg_unread_${this.currentUser.id}_${peerId}`, 0);',
                    '  }'
                )
                for ($k = $methods.Count - 1; $k -ge 0; $k--) {
                    $lines.Insert($j + 1, $methods[$k])
                }
                $j += $methods.Count
                Write-Host "Edit3 done, methods added after line $($j+1)"
                break
            }
        }
        break
    }
}

$lines | Set-Content $tmpFile -Encoding UTF8
Write-Host "Written to temp file. Lines: $($lines.Count)"
Write-Host "Now replace original..."
Move-Item -Force $tmpFile $file
Write-Host "Done!"
