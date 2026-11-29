import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { buildCss } from '../src/css.ts';

const out = join(dirname(fileURLToPath(import.meta.url)), '..', 'tokens.css');
writeFileSync(out, buildCss());
console.log(`wrote ${out}`);
