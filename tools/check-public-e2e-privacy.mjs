// Tripwire: a public repo must never push raw Maestro screenshots or log artifacts.
import { readFileSync, readdirSync } from 'node:fs';
import assert from 'node:assert/strict';
for (const platform of ['android', 'compasso']) {
  const workflow = readFileSync(new URL(`../.github/workflows/e2e-${platform}.yml`, import.meta.url), 'utf8');
  assert(!/git push[^\n]*screens-(android|ios)/.test(workflow),
    `Public screenshot branch publication is forbidden: ${platform}`);
  assert(workflow.includes('visual-evidence.tgz.enc'),
    `Only encrypted QA evidence may be uploaded: ${platform}`);
  assert(workflow.includes('encrypt-visual-evidence.mjs'),
    `Evidence encryption is required: ${platform}`);
  assert(workflow.includes('ARTIFACT_PASSPHRASE: ${{ secrets.M2_QA_EVIDENCE_PASSPHRASE }}'),
    `Encryption must fail closed without a GitHub secret: ${platform}`);
  // Owner decision 2026-12-15: e2e-compasso uploads its still screens (PNG only, one path) in plain text. Nothing else.
  const allowed = platform === 'compasso' ? ['${{ runner.temp }}/e2e-screens/*.png'] : [];
  const rawPaths = [...workflow.matchAll(/^\s+path:\s*(.+)$/gm)].map((m) => m[1].trim())
    .filter((v) => /\.(?:png|jpe?g|mp4|log|xml|txt|ips|crash)$|\*/i.test(v));
  assert.deepEqual(rawPaths, allowed, `Raw screenshot/video/log upload forbidden: ${platform}`);
  assert(!/e2e-screens[^\n]*(\.mp4|\.log|\.ips|\.crash|logcat|syslog)/i.test(workflow), `Only PNG screens in the plaintext upload: ${platform}`);
}
console.log('PASS: E2E workflows upload no plaintext video or log, and no public screenshot branch (compasso: PNG screens only)');

// Build artifacts: authenticated encryption only, and the passphrase never on a command line (SEC-23).
const wfDir = new URL('../.github/workflows/', import.meta.url);
for (const file of readdirSync(wfDir).filter((f) => f.endsWith('.yml'))) {
  const text = readFileSync(new URL(file, wfDir), 'utf8');
  assert(!/openssl\s+enc\b/.test(text), `Unauthenticated openssl enc is forbidden for artifacts: ${file}`);
  assert(!/decrypt-artifact\.mjs[^\n]*\$\{?ARTIFACT_PASSPHRASE/.test(text),
    `Passphrase must come from the environment, never a command-line argument: ${file}`);
}
const buildYml = readFileSync(new URL('build.yml', wfDir), 'utf8');
assert((buildYml.match(/encrypt-artifact\.mjs/g) || []).length === 3, 'build.yml must encrypt the APK, its link file and the IPA with encrypt-artifact.mjs');
console.log('PASS: build artifacts use AES-256-GCM tooling; no passphrase on command lines');

// SEC-22: the logs are public; build.yml must never print the APK link, only store it in the encrypted artifact.
const buildSrc = readFileSync(new URL('../.github/workflows/build.yml', import.meta.url), 'utf8');
for (const line of buildSrc.split('\n')) {
  if (/(echo|aws s3 presign)[^\n]*(APK:|APK \(signed|Stable APK|presign)/.test(line)) {
    assert(/apk-link\.txt|link="\$\(aws s3 presign/.test(line), `APK link must not be printed to the public log: ${line.trim().slice(0, 80)}`);
  }
}
assert(buildSrc.includes('::add-mask::') && buildSrc.includes('apk-link.txt.enc'), 'build.yml must mask the APK link and ship it encrypted');
console.log('PASS: APK link is masked and only stored in the encrypted artifact');

// The one plaintext exception (owner decision 2026-12-06): still screens of the lab's SYNTHETIC fixtures, from lab-simulator.yml only.
// It stays narrow: manual trigger, a fixed fixture list, one plaintext path, one day of retention, no crash report upload.
const lab = readFileSync(new URL('../.github/workflows/lab-simulator.yml', import.meta.url), 'utf8');
assert(!/^\s{0,2}(push|pull_request|pull_request_target|schedule):/m.test(lab.split('\njobs:')[0]),
  'lab-simulator.yml must be workflow_dispatch only');
assert(/fixture:\s*\n[^\n]*\n\s+type: choice\n/.test(lab),
  'lab-simulator.yml: the fixture must be a fixed choice, never free text');
// The list is the exception: widening it (owner 2026-12-06: the synthetic fixtures, plus `diary`, a clean install; owner 2026-12-11: plus the five `diary-*` starts of that same clean install: no data, one tab, the drawer or the calendar) needs the owner.
const labOptions = (lab.match(/fixture:[\s\S]*?options: \[([^\]]*)\]/) || [])[1];
assert(labOptions, 'lab-simulator.yml: the fixture options must be a fixed list');
// `all` (2026-12-14) is not a new screen: it runs every item of this same list in one build (ALL_FIXTURES must equal it).
assert.deepEqual(labOptions.split(',').map((v) => v.trim()), ['all', 'tab-bar-states', 'tab-bar', 'format-bar', 'tag-field', 'probe-selftest', 'diary', 'diary-letters', 'diary-tags', 'diary-pages', 'diary-drawer', 'diary-calendar'],
  'lab-simulator.yml: the fixed fixture list changed, which widens what is published unencrypted');
const labAll = ((lab.match(/^\s+ALL_FIXTURES:\s*(.+)$/m) || [])[1] || '').trim().split(/\s+/);
assert.deepEqual(labAll, labOptions.split(',').map((v) => v.trim()).filter((v) => v !== 'all'),
  'lab-simulator.yml: ALL_FIXTURES must be exactly the fixed fixture list (without all)');
const labPaths = [...lab.matchAll(/^\s+path:\s*(.+)$/gm)].map((m) => m[1].trim()).filter((v) => /\.(?:png|jpe?g|mp4|log|xml|txt)$|\*/i.test(v));
assert.deepEqual(labPaths, ['${{ runner.temp }}/lab-screens/lab-*.png'],
  'lab-simulator.yml may publish plaintext only the lab-*.png screens');
assert(lab.includes('retention-days: 1\n'), 'lab-simulator.yml: plaintext lab screens must keep a 1 day retention');
assert(!/lab-screens[^\n]*(\.log|\.ips|\.crash|logcat|syslog)/i.test(lab), 'lab-simulator.yml: no logs next to the plaintext screens');
console.log('PASS: lab-simulator.yml publishes only synthetic lab screens in plaintext (manual, fixed fixtures, 1 day)');

for (const name of ['lab-simulator.yml', 'nav-simulator.yml']) {
  const workflow = readFileSync(new URL(name, wfDir), 'utf8');
  assert(!/M2_QA_EVIDENCE_PASSPHRASE|encrypt-visual-evidence/.test(workflow), `${name} must run without the QA key`);
}
