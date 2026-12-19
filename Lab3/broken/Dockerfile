FROM kadr-rollback:last-good

USER root

RUN node <<'NODE'
const fs = require('node:fs');

const file = '/app/backend/src/app.js';
const source = fs.readFileSync(file, 'utf8');

const good = "res.json({ status: 'ok', database: 'connected' });";
const broken = "res.status(500).json({ status: 'error', reason: 'broken-release' });";

if (source.split(good).length !== 2) {
    throw new Error('Cannot identify the health response');
}

fs.writeFileSync(file, source.replace(good, broken));

console.log('Broken health endpoint created');
NODE

RUN node --check /app/backend/src/app.js

USER node
