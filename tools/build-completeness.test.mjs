// Every real build ships with everything on: all iOS extensions, Sentry, PostHog and the debug symbols.
// It must fail loudly when something is missing, never ship it silently off.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (file) => readFileSync(new URL(`../${file}`, import.meta.url), 'utf8');
const build = read('.github/workflows/build.yml');
const ota = read('.github/workflows/ota.yml');
const ci = read('tools/ci.sh');

const step = (yaml, name) => {
  const start = yaml.indexOf(`- name: ${name}`);
  assert.notEqual(start, -1, `step "${name}" is missing`);
  const next = yaml.indexOf('\n      - ', start + 1);
  return yaml.slice(start, next === -1 ? undefined : next);
};

test('no iOS extension can be turned off', () => {
  for (const kind of ['SHARE', 'WIDGET', 'NOTIFICATION']) {
    assert.match(build, new RegExp(`MONOLOGUE_IOS_${kind}_EXTENSION: 'on'`), `${kind} must be always on`);
  }
  assert.ok(!build.includes('ios_widget_extension'), 'the switch that leaves widgets out is gone');
});

const KEYS = { EXPO_PUBLIC_SENTRY_DSN: 'SENTRY_DSN', EXPO_PUBLIC_POSTHOG_KEY: 'POSTHOG_KEY' };

test('the service keys come from GitHub, under names without the Expo prefix', () => {
  for (const [app, github] of Object.entries(KEYS)) {
    const line = `${app}: \${{ vars.${github} || secrets.${github} }}`;
    assert.ok(build.includes(line), `build.yml: ${line}`);
    assert.ok(step(ota, 'Publish update').includes(line), `ota.yml: ${line}`);
  }
  assert.ok(!build.includes('eas env:exec') && !ota.includes('eas env:exec'), 'the keys are not looked up in Expo');
});

test('both native builds stop when a service key is missing, before compiling', () => {
  const checks = build.split('- name: Require every service key before compiling').length - 1;
  assert.equal(checks, 2, 'one check for Android and one for iOS');
  const check = step(build, 'Require every service key before compiling');
  for (const name of [...Object.values(KEYS), 'SENTRY_AUTH_TOKEN']) assert.ok(check.includes(name), name);
  assert.ok(build.indexOf('Require every service key') < build.indexOf('eas build --local'));
});

test('the compile steps receive the symbol upload token', () => {
  for (const name of ['Compile signed Release APK', 'Compile signed App Store IPA']) {
    assert.ok(step(build, name).includes('SENTRY_AUTH_TOKEN: ${{ secrets.SENTRY_AUTH_TOKEN }}'), name);
  }
});

test('an OTA cannot remove Sentry or PostHog from the installed app', () => {
  const publish = step(ota, 'Publish update');
  assert.match(publish, /Missing GitHub variable/);
  assert.ok(publish.indexOf('Missing GitHub variable') < publish.indexOf('eas update'));
});

test('there is one command to build, with everything on', () => {
  assert.match(ci, /^ {2}build\)/m);
  assert.ok(ci.includes('--owner-authorized'), 'a real build needs the owner order');
});
