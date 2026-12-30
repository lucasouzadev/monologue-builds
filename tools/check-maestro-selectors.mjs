// Fails in seconds, before the 30-minute simulator build, when a Maestro flow points at something the app no longer has.
// Usage: node tools/check-maestro-selectors.mjs <flows-dir> <app-dir> [--write-contract <file>]
//   <flows-dir>  maestro/compasso/flows (support/ included)
//   <app-dir>    apps/mobile of the private source checkout (src, app and modules/*/ios are read)
//
// What it checks, flow by flow:
//   id: "X"    -> some testID (or Swift accessibilityIdentifier) in the app matches X
//   text: "X"  -> some text or accessibility label in the app matches X (the app's Portuguese strings are the keys), or the
//                 flow typed it itself (inputText), or it is iOS's own UI (SYSTEM below)
// A selector line ending in "# maestro-check: ignore" is skipped (say why on the line above).
// --write-contract writes the app strings the flows rely on, so the app repo can fail a PR that renames one of them.
// Prints only flow names, line numbers and the flow's own selectors (all public), never app source.
import { readFileSync, readdirSync, statSync, writeFileSync, existsSync } from 'node:fs';
import { join, relative } from 'node:path';

const [flowsDir, appDir, flag, contractOut] = process.argv.slice(2);
if (!flowsDir || !appDir) { console.error('usage: check-maestro-selectors.mjs <flows-dir> <app-dir> [--write-contract file]'); process.exit(2); }

// iOS's own screens and buttons (photo picker, text menu, permission alerts): never in the app's source.
const SYSTEM = ['Select All', 'Selecionar tudo', 'Photos', 'Fotos', 'Cancel', 'Cancelar', 'Close', 'Fechar', 'Allow', 'Permitir',
  'OK', 'Done', 'Concluído', 'Copy', 'Copiar', 'Paste', 'Colar', 'Cut', 'Recortar', 'Keep', 'Return', 'return'];

function walk(dir, keep, out = []) {
  if (!existsSync(dir)) return out;
  for (const name of readdirSync(dir)) {
    if (name === 'node_modules' || name.startsWith('.')) continue;
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p, keep, out); else if (keep(p)) out.push(p);
  }
  return out;
}

// ---- the app: ids and strings ----
const srcFiles = [
  ...walk(join(appDir, 'src'), (p) => /\.(tsx?|jsx?)$/.test(p) && !/\.test\./.test(p)),
  ...walk(join(appDir, 'app'), (p) => /\.(tsx?|jsx?)$/.test(p)),
  ...walk(join(appDir, 'modules'), (p) => /\/ios\/.*\.swift$/.test(p)),
];
if (srcFiles.length === 0) { console.error(`No app source under ${appDir}`); process.exit(2); }
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const ids = new Set(); const idTemplates = []; const strings = new Set(); const templates = [];
const addTemplate = (list, raw) => {
  const parts = raw.split(/\$\{[^}]*\}/);
  if ((parts.join('').match(/[A-Za-zÀ-ú]/g) || []).length < 3) return; // a template of little but expressions says nothing
  list.push({ raw, re: new RegExp(`^${parts.map(esc).join('.+')}$`, 'i') });
};
for (const file of srcFiles) {
  // Comments quote old labels ("the menu's \"Organizar\""); only code counts. `//` after a quote or colon is a URL, not a comment.
  const text = readFileSync(file, 'utf8').replace(/\/\*[\s\S]*?\*\//g, '').replace(/(^|[^:"'`\\])\/\/.*$/gm, '$1');
  for (const m of text.matchAll(/testID=(?:\{\s*)?"([^"]+)"/g)) ids.add(m[1]);
  for (const m of text.matchAll(/testID=\{\s*`([^`]+)`/g)) (m[1].includes('${') ? addTemplate(idTemplates, m[1]) : ids.add(m[1]));
  for (const m of text.matchAll(/(?:testID|scrollIdentifier|accessibilityIdentifier)\s*[:=(]\s*"([^"]+)"/g)) ids.add(m[1]);
  for (const m of text.matchAll(/"((?:[^"\\\n]|\\.){1,200})"|'((?:[^'\\\n]|\\.){1,200})'/g)) strings.add((m[1] ?? m[2]).replace(/\\(.)/g, '$1'));
  for (const m of text.matchAll(/`([^`]{1,200})`/g)) (m[1].includes('${') ? addTemplate(templates, m[1]) : strings.add(m[1]));
  for (const m of text.matchAll(/>\s*([^<>{}\n]*[A-Za-zÀ-ú][^<>{}\n]*?)\s*</g)) strings.add(m[1].trim());
}

// ---- the flows ----
const flowFiles = walk(flowsDir, (p) => /\.ya?ml$/.test(p)).sort();
const SHORT = /^\s*-?\s*(tapOn|doubleTapOn|longPressOn|assertVisible|assertNotVisible|copyTextFrom|visible|notVisible):\s*(.+?)\s*$/;
const KEYED = /^\s*-?\s*(id|text):\s*(.+?)\s*$/;
const unquote = (v) => v.replace(/\s+#.*$/, '').replace(/^["']|["']$/g, '');
// "(Criar|Adicionar) tag ideias" -> the concrete strings it can mean, so templates like `Criar tag ${q}` can be tried on them.
function samples(pattern) {
  let out = [''];
  for (const part of pattern.split(/(\([^()]*\))/)) {
    const alts = /^\(.*\)$/.test(part) ? part.slice(1, -1).split('|') : [part];
    out = out.flatMap((o) => alts.map((a) => o + a)).slice(0, 64);
  }
  return out.map((s) => s.replace(/\.\*|\.\+/g, ' ').replace(/\\(.)/g, '$1').trim()).filter(Boolean);
}
const fullRe = (p) => { try { return new RegExp(`^(?:${p})$`, 'i'); } catch { return null; } };

const typed = new Map(); // flow -> what it typed (support flows count for everyone)
for (const f of flowFiles) {
  const words = [];
  for (const m of readFileSync(f, 'utf8').matchAll(/inputText:\s*(.+)/g)) words.push(unquote(m[1].trim()));
  typed.set(f, words);
}
const allTyped = [...typed.values()].flat(); // 04 reads what 02 wrote on the same simulator

const problems = []; const contract = { ids: new Set(), texts: new Set() };
let checked = 0;
for (const f of flowFiles) {
  const lines = readFileSync(f, 'utf8').split('\n');
  const mine = allTyped;
  // A measurement flow for a special build ("# only-when-named") may use ids and texts that only that build has: reported, not failed.
  const probe = /#\s*only-when-named/.test(readFileSync(f, 'utf8').split('\n').slice(0, 6).join('\n'));
  lines.forEach((line, i) => {
    if (/#\s*maestro-check:\s*ignore/.test(line) || /^\s*#/.test(line)) return;
    let kind; let value;
    const k = line.match(KEYED); const s = line.match(SHORT);
    if (k) { kind = k[1]; value = unquote(k[2]); }
    else if (s && !/^\s*$/.test(s[2]) && !/^\{/.test(s[2])) { kind = 'text'; value = unquote(s[2]); }
    if (!kind || value === '' || /\$\{/.test(value)) return;
    checked += 1;
    const re = fullRe(value);
    const where = `${relative(flowsDir, f)}:${i + 1}`;
    if (!re) { problems.push(`${where} ${kind} "${value}" is not a valid pattern`); return; }
    if (kind === 'id') {
      const hit = [...ids].find((x) => re.test(x)) ?? idTemplates.find((t) => samples(value).some((v) => t.re.test(v)))?.raw;
      if (hit) contract.ids.add(hit);
      else if (probe) console.log(`MAESTRO-SELECTOR NOTE ${where} id "${value}" exists only in its measurement build`);
      else problems.push(`${where} id "${value}" is not a testID in the app`);
      return;
    }
    const hit = [...strings].find((x) => re.test(x)) ?? templates.find((t) => samples(value).some((v) => t.re.test(v)))?.raw;
    if (hit) { contract.texts.add(hit); return; }
    const sub = (w) => re.test(w) || samples(value).some((v) => w.toLowerCase().includes(v.toLowerCase()));
    if (mine.some(sub)) return;
    if (SYSTEM.some((w) => re.test(w))) return;
    if (probe) { console.log(`MAESTRO-SELECTOR NOTE ${where} text "${value}" is not in this app source (the flow runs only when named)`); return; }
    problems.push(`${where} text "${value}" is not a text or label in the app (renamed, translated, or gone?)`);
  });
}

// A flow may not "pass" without checking where it landed: after its last action (tap, typing, swipe, key) there must be an
// assertion (assertVisible / assertNotVisible / extendedWaitUntil / assertTrue). A screenshot alone proves nothing: the flow
// would pass with the wrong screen open. Measurement flows that only collect screenshots say "# diagnostic" in their first lines.
const ACTION = /^-\s*(tapOn|doubleTapOn|longPressOn|inputText|eraseText|swipe|pressKey|scroll|scrollUntilVisible|back|hideKeyboard|launchApp|openLink)\b/;
const ASSERT = /^-\s*(assertVisible|assertNotVisible|extendedWaitUntil|assertTrue|assertWithAI)\b/;
for (const f of flowFiles) {
  if (f.includes('/support/')) continue;
  const text = readFileSync(f, 'utf8');
  if (/^#\s*(diagnostic|only-when-named)/m.test(text.split('\n').slice(0, 6).join('\n'))) continue;
  let lastAction = -1; let lastAssert = -1;
  text.split('\n').forEach((line, i) => {
    if (/^\s*#/.test(line)) return;
    const t = line.replace(/^\s{0,2}/, '');
    if (!/^-\s/.test(line)) return; // top-level commands only
    if (ACTION.test(t)) lastAction = i; else if (ASSERT.test(t)) lastAssert = i;
  });
  if (lastAction >= 0 && lastAssert < lastAction) {
    problems.push(`${relative(flowsDir, f)}:${lastAction + 1} ends without checking the result: add an assertion (id first) after the last action`);
  }
}

if (flag === '--write-contract' && contractOut) {
  writeFileSync(contractOut, `${JSON.stringify({
    note: 'Written by monologue-builds tools/check-maestro-selectors.mjs. The Maestro flows rely on these; rename one only together with its flow.',
    ids: [...contract.ids].sort(), texts: [...contract.texts].sort(),
  }, null, 2)}\n`);
}
for (const p of problems) console.log(`MAESTRO-SELECTOR FAIL ${p}`);
console.log(`Maestro selectors: ${checked} checked in ${flowFiles.length} flows, ${problems.length} not found in the app.`);
process.exit(problems.length ? 1 : 0);
