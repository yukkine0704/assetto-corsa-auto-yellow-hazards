const fs = require('node:fs');
const path = require('node:path');
const luaparse = require('luaparse');

const roots = [
  path.join(__dirname, '..', 'apps', 'lua', 'ACRaceLights'),
  path.join(__dirname, '..', 'tests'),
];
const files = roots.flatMap(root => fs.readdirSync(root, { recursive: true })
  .filter(file => file.endsWith('.lua'))
  .map(file => path.join(root, file)));

for (const file of files) {
  luaparse.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.2' });
  console.log(`Lua syntax OK: ${path.relative(path.join(__dirname, '..'), file)}`);
}
