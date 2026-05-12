const fs = require('fs');
const filePath = 'E:/Projects/DevEcoStudioProjects/YummyTime/entry/src/main/ets/pages/PostDetailPage.ets';
const content = fs.readFileSync(filePath, 'utf-8');
fs.writeFileSync('E:/Projects/DevEcoStudioProjects/YummyTime/test_output.txt', 'Lines: ' + content.split('\n').length);
console.log('OK');
