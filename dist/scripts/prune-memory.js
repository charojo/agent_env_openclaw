const fs = require('fs');
const path = require('path');

const memoryPath = path.resolve(__dirname, '../../upstream/openclaw_data/workspace-main/MEMORY.md');
const archiveDir = path.resolve(__dirname, '../../upstream/openclaw_data/workspace-main/archive');

if (!fs.existsSync(memoryPath)) {
  console.error(`MEMORY.md not found at ${memoryPath}`);
  process.exit(1);
}

const content = fs.readFileSync(memoryPath, 'utf8');
const lines = content.split('\n');

const heartbeats = [];
let currentHeartbeat = null;
let mainHeader = [];
let footer = [];

let inHeader = true;

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  if (line.startsWith('## 🌍 System Heartbeat')) {
    inHeader = false;
    if (currentHeartbeat) {
      heartbeats.push(currentHeartbeat);
    }
    currentHeartbeat = {
      header: line,
      content: [],
      date: null
    };
    // Extract date from header: ## 🌍 System Heartbeat (2026-03-10 - 10:04 PM)
    const dateMatch = line.match(/\((\d{4}-\d{2}-\d{2})/);
    if (dateMatch) {
      currentHeartbeat.dateString = dateMatch[1];
    }
  } else if (inHeader) {
    mainHeader.push(line);
  } else if (currentHeartbeat) {
    if (line.trim() === '---' || line.startsWith('## ')) {
        // End of heartbeat or start of another section? 
        // Actually the pattern seems to be heartbeats followed by other sections.
        // Let's check for other section markers.
    }
    currentHeartbeat.content.push(line);
  }
}

if (currentHeartbeat) {
  heartbeats.push(currentHeartbeat);
}

// Separating heartbeats from the rest of the file (User Profile, Key Configuration, etc.)
// Looking at the file content, heartbeats are at the top, followed by other ## sections.
// Let's refine the split.

const finalSections = [];
let heartbeatsList = [];
let otherSections = [];

let recordingHeartbeats = true;
let currentSection = null;

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  if (line.startsWith('## 🌍 System Heartbeat')) {
    if (currentSection) heartbeatsList.push(currentSection);
    currentSection = { type: 'heartbeat', lines: [line] };
  } else if (line.startsWith('## ') && !line.startsWith('## 🌍 System Heartbeat')) {
    recordingHeartbeats = false;
    if (currentSection) {
        if (currentSection.type === 'heartbeat') heartbeatsList.push(currentSection);
        else otherSections.push(currentSection);
    }
    currentSection = { type: 'other', lines: [line] };
  } else if (i === 0 && !line.startsWith('## ')) {
      currentSection = { type: 'header', lines: [line] };
  } else if (currentSection) {
      currentSection.lines.push(line);
  }
}
if (currentSection) {
    if (currentSection.type === 'heartbeat') heartbeatsList.push(currentSection);
    else otherSections.push(currentSection);
}

// Keep only heartbeats from the last 24 hours (for safety, let's just keep the last 5 if we can't parse date easily, 
// or parse the date string "2026-03-10" and compare with "today").
// Given the file content, there are many from 2026-03-06.

const now = new Date();
const yesterday = new Date(now.getTime() - (24 * 60 * 60 * 1000));
const yesterdayStr = yesterday.toISOString().split('T')[0];

const toKeep = [];
const toArchive = [];

heartbeatsList.forEach(hb => {
    const match = hb.lines[0].match(/\((\d{4}-\d{2}-\d{2})/);
    if (match && match[1] >= yesterdayStr) {
        toKeep.push(hb);
    } else {
        toArchive.push(hb);
    }
});

// If nothing to keep, at least keep the last one
if (toKeep.length === 0 && heartbeatsList.length > 0) {
    toKeep.push(heartbeatsList[0]);
    toArchive.shift();
}

// Write to MEMORY.md
let newContent = "";
const headerSection = otherSections.find(s => s.type === 'header');
if (headerSection) newContent += headerSection.lines.join('\n') + '\n';

toKeep.forEach(hb => {
    newContent += hb.lines.join('\n') + '\n';
});

otherSections.filter(s => s.type !== 'header').forEach(s => {
    newContent += s.lines.join('\n') + '\n';
});

fs.writeFileSync(memoryPath, newContent);
console.log(`Pruned ${toArchive.length} heartbeats from MEMORY.md`);

// Optional: write to archive
if (toArchive.length > 0) {
    if (!fs.existsSync(archiveDir)) fs.mkdirSync(archiveDir, { recursive: true });
    const archivePath = path.join(archiveDir, `memory-archive-${new Date().toISOString().split('T')[0]}.md`);
    let archiveContent = toArchive.map(hb => hb.lines.join('\n')).join('\n');
    fs.appendFileSync(archivePath, archiveContent);
    console.log(`Archived ${toArchive.length} heartbeats to ${archivePath}`);
}
