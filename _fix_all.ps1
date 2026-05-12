$file = 'E:\Projects\DevEcoStudioProjects\YummyTime\entry\src\main\ets\services\DataService.ets'
$lines = [System.Collections.ArrayList]@(Get-Content $file -Encoding UTF8)

# Edit 1: Add addUnreadForUser call in sendMessage (before "return new MessageItem" in sendMessage)
for ($i = 0; $i -lt $lines.Count - 1; $i++) {
    $prev = if ($i -gt 0) { $lines[$i-1] } else { '' }
    if ($lines[$i] -match 'return new MessageItem\(id, this\.currentUser\.id' `
        -and $prev -match '\);' ) {
        $indent = $lines[$i] -replace '^( *).*', '$1'
        $lines.Insert($i, $indent + '// 对方未读数 +1')
        $lines.Insert($i + 1, $indent + 'DataService.addUnreadForUser(toUserId, this.currentUser.id);')
        Write-Host "Edit1: Added addUnreadForUser at line $($i+1)"
        break
    }
}

# Edit 2: Fix getConversations to pass unread count
for ($i = 0; $i -lt $lines.Count - 6; $i++) {
    if ($lines[$i] -match 'conversations\.push\(new ConversationItem\(') {
        # Find the matching closing parenthesis for this ConversationItem(
        # Look ahead for the line with row['timestamp'] as number
        for ($j = $i; $j -lt [Math]::Min($i + 8, $lines.Count); $j++) {
            if ($lines[$j] -match "row\['timestamp'\] as number") {
                $indent = $lines[$i] -replace '^( *).*', '$1'
                # Insert getUnreadCountForPeer call before the push
                $lines.Insert($i, $indent + 'const unread = DataService.getUnreadCountForPeer(this.currentUser.id, peerId);')
                $actualPushLine = $i + 1
                # Now add unread param after row['timestamp'] as number line
                $tsLine = $j + 1
                $tsContent = $lines[$tsLine]
                if ($tsContent.Trim() -eq ')') {
                    # Replace ) with , unread)
                    $lines[$tsLine] = $tsContent.Replace(')', ', unread)')
                }
                Write-Host "Edit2: Added unread count at push line $($i+1)"
                break
            }
        }
        break
    }
}

# Edit 3: Add 3 new methods after getConversations closing brace
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s+return conversations;\s*$') {
        # Next line should be closing brace
        for ($j = $i + 1; $j -lt [Math]::Min($i + 3, $lines.Count); $j++) {
            if ($lines[$j] -match '^\s+\}\s*$') {
                $insertPos = $j + 1
                $methods = @(
                    '',
                    '  static addUnreadForUser(userId: string, fromPeerId: string): void {',
                    '    const key = `msg_unread_${userId}_${fromPeerId}`;',
                    '    const current = AppStorage.get<number>(key) ?? 0;',
                    '    AppStorage.setOrCreate(key, current + 1);',
                    '  }',
                    '',
                    '  static getUnreadCountForPeer(currentUserId: string, peerId: string): number {',
                    '    return AppStorage.get<number>(`msg_unread_${currentUserId}_${peerId}`) ?? 0;',
                    '  }',
                    '',
                    '  clearUnreadCount(peerId: string): void {',
                    '    if (!this.currentUser) return;',
                    '    AppStorage.setOrCreate(`msg_unread_${this.currentUser.id}_${peerId}`, 0);',
                    '  }'
                )
                for ($k = $methods.Count - 1; $k -ge 0; $k--) {
                    $lines.Insert($insertPos, $methods[$k])
                }
                Write-Host "Edit3: Added 3 methods after line $($j+1)"
                break
            }
        }
        break
    }
}

$lines | Set-Content $file -Encoding UTF8
Write-Host "All edits applied. Total lines: $($lines.Count)"
