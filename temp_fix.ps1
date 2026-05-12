# Read the file
$filePath = "E:/Projects/DevEcoStudioProjects/YummyTime/entry/src/main/ets/pages/PostDetailPage.ets"
$content = Get-Content $filePath -Raw

# Change 1: Comment button - allow author to comment
# Replace: if (this.isAuthor()) { ... return; } if (!this.hasUserRated) { ... return; } this.showReviewPanel = true;
# With:    if (!this.isAuthor() && !this.hasUserRated) { ... return; } this.showReviewPanel = true;
$oldCommentCheck = "if (this.isAuthor()) { promptAction.showToast({ message: '不能评论自己的笔记哦', duration: 2000 }); return; }"
$content = $content -replace [regex]::Escape($oldCommentCheck), ""

Write-Host "=== Step 1: Removed author comment block ==="

# Change 2: Rating button - disable for author
$oldRatingCheck = "if (this.isAuthor()) { promptAction.showToast({ message: '不能给自己的笔记评分哦', duration: 2000 }); return; }"
$content = $content -replace [regex]::Escape($oldRatingCheck), "/*RATING_CHECK_REMOVED*/"

Write-Host "=== Step 2: Tagged rating check ==="

# Save the file
Set-Content $filePath -Value $content -NoNewline

Write-Host "=== Done ==="
