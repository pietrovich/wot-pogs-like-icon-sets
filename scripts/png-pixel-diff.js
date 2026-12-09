#!/usr/bin/env node
// Tells whether modified PNGs differ by decoded pixels (real change) or only by bytes (encoder noise).
//
//   node scripts/png-pixel-diff.js [--ref REV] [--list same|diff] [PATH...]
//
// Compares each working-tree PNG with its version at REV (default HEAD). Without PATHs, uses every PNG
// modified vs REV (`git diff --name-only --diff-filter=M`); new/deleted files are skipped (no pair to compare).
// Output: a summary on stderr; with --list, only the chosen file names on stdout (one per line), e.g.
//   node scripts/png-pixel-diff.js --list same | xargs -d '\n' git add --
// Exit code 0 always, unless an error occurs.
const { execFileSync } = require('child_process');
const sharp = require('sharp');

const args = process.argv.slice(2);
let ref = 'HEAD', list = null;
const paths = [];
for (let i = 0; i < args.length; i++) {
  if (args[i] === '--ref') ref = args[++i];
  else if (args[i] === '--list') list = args[++i];
  else paths.push(args[i]);
}
if (list && list !== 'same' && list !== 'diff') { console.error('--list must be same or diff'); process.exit(2); }

const git = (a, opts = {}) => execFileSync('git', a, { maxBuffer: 1 << 28, ...opts });
const files = paths.length
  ? paths
  : git(['diff', '--name-only', '--diff-filter=M', ref, '--', '*.png']).toString().split('\n').filter(Boolean);

const decode = async (input) => {
  const { data, info } = await sharp(input).raw().toBuffer({ resolveWithObject: true });
  return { data, w: info.width, h: info.height, c: info.channels };
};

(async () => {
  const same = [], diff = [];
  for (const f of files) {
    const [a, b] = await Promise.all([decode(git(['show', `${ref}:${f}`])), decode(f)]);
    const equal = a.w === b.w && a.h === b.h && a.c === b.c && a.data.equals(b.data);
    (equal ? same : diff).push(f);
  }
  console.error(`checked ${files.length}: pixel-identical ${same.length}, different ${diff.length}`);
  if (list) process.stdout.write((list === 'same' ? same : diff).map((f) => f + '\n').join(''));
  else if (diff.length) console.error('different:\n' + diff.map((f) => '  ' + f).join('\n'));
})().catch((e) => { console.error(e.message); process.exit(1); });
