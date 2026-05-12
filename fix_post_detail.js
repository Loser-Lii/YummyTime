const fs = require('fs');
const path = require('path');

const filePath = 'E:/Projects/DevEcoStudioProjects/YummyTime/entry/src/main/ets/pages/PostDetailPage.ets';
let content = fs.readFileSync(filePath, 'utf-8');

// Count original lines
const originalLines = content.split('\n');
console.log('Total lines:', originalLines.length);

// Helper: find line containing a substring
function findLine(text, lineNum) {
    const lines = content.split('\n');
    if (lineNum) return lines[lineNum - 1];
    return null;
}

// Show context around comment button (lines 639-645)
console.log('\n--- Comment button context (lines 639-645) ---');
const lines = content.split('\n');
for (let i = 638; i < Math.min(645, lines.length); i++) {
    console.log(`${i+1}: ${lines[i]}`);
}

// Show context around rating button (lines 646-655)
console.log('\n--- Rating button context (lines 646-655) ---');
for (let i = 645; i < Math.min(655, lines.length); i++) {
    console.log(`${i+1}: ${lines[i]}`);
}

// Show ReviewPanel hint text
console.log('\n--- ReviewPanel hint (around "你的评分已提交") ---');
for (let i = 0; i < lines.length; i++) {
    if (lines[i].includes('你的评分已提交')) {
        for (let j = Math.max(0, i-2); j <= Math.min(lines.length-1, i+2); j++) {
            console.log(`${j+1}: ${lines[j]}`);
        }
        break;
    }
}

// Show ReviewItem area
console.log('\n--- ReviewItem (around "@Builder ReviewItem") ---');
for (let i = 0; i < lines.length; i++) {
    if (lines[i].includes('ReviewItem') && lines[i].includes('Builder')) {
        for (let j = i; j < Math.min(lines.length-1, i+5); j++) {
            console.log(`${j+1}: ${lines[j]}`);
        }
        break;
    }
}
