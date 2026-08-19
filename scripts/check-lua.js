const fs = require('node:fs');
const path = require('node:path');
const luaparse = require('luaparse');

const appRoot = path.join(__dirname, '..', 'apps', 'lua', 'AutoYellowHazards');
const files = fs.readdirSync(appRoot, { recursive: true })
  .filter(file => file.endsWith('.lua'))
  .map(file => path.join(appRoot, file));

for (const file of files) {
  luaparse.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.2' });
  console.log(`Lua syntax OK: ${path.relative(path.join(__dirname, '..'), file)}`);
}
