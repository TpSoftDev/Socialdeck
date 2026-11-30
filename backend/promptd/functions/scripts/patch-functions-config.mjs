// firebase-tools calls functions.config() while loading a function.
// firebase-functions v7 throws from that call and the worker dies, so
// Start never answers. Return an empty config instead.
import {readFileSync, writeFileSync} from 'node:fs';

const path = new URL(
  '../node_modules/firebase-functions/lib/v1/config.js',
  import.meta.url,
);
const source = readFileSync(path, 'utf8');
const patched = source.replace(
  /const config = \(\(\) => \{[\s\S]*?\}\);/,
  'const config = () => ({});',
);
if (patched === source && !source.includes('const config = () => ({});')) {
  throw new Error('Could not patch firebase-functions config().');
}
writeFileSync(path, patched);
