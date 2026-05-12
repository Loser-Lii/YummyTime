const fs = require('fs');
const filePath = 'E:/Projects/DevEcoStudioProjects/YummyTime/entry/src/main/ets/pages/PostDetailPage.ets';
let content = fs.readFileSync(filePath, 'utf-8');

// Fix line 187 (submitRating) - restore toast
content = content.replace(
  "if (this.isAuthor()) { return; /* BOTTOM_BAR */ }",
  "if (this.isAuthor()) { promptAction.showToast({ message: '不能给自己的笔记评分哦', duration: 2000 }); return; }"
);

// Fix line 651 (BottomBar) - broken toast, replace with silent return
content = content.replace(
  "if (this.isAuthor()) { promptAction.showToast({ message: 'if (this.isAuthor()) { return; }",
  "if (this.isAuthor()) { return; }"
);

// Verify the changes
const lines = content.split('\n');
console.log('=== verify ===');
for (let i = 185; i <= 190; i++) {
  console.log(`L${i}: ${lines[i-1]}`);
}
console.log('---');
for (let i = 649; i <= 654; i++) {
  console.log(`L${i}: ${lines[i-1]}`);
}

fs.writeFileSync(filePath, content, 'utf-8');
console.log('Done');
