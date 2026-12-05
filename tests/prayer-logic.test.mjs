// Test the exact bundled JavaScript with only the Qt-only pragma removed.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import vm from 'node:vm';

process.env.TZ = 'Africa/Cairo';
const root = dirname(dirname(fileURLToPath(import.meta.url)));
const source = readFileSync(join(root, 'plasmoid/contents/ui/PrayerLogic.js'), 'utf8')
  .replace(/^\.pragma library\s*\n/m, '');
const logic = vm.createContext({ Date, Math, Number, Object, String, Array,
  RegExp, encodeURIComponent, isFinite, Error });
vm.runInContext(source, logic, { filename: 'PrayerLogic.js' });
const { timestamp, nightTimestamp, view, compactState, compactExtra,
  countdownText, formatTime, label, parseTime, urlFor } = logic;

function day(fajr = '05:02', dhuhr = '11:44', midnight = '22:58', hijri = 22) {
  return { times: { Fajr: fajr, Sunrise: '06:34', Dhuhr: dhuhr,
    Asr: '14:36', Maghrib: '16:55', Isha: '18:17',
    Midnight: midnight, Lastthird: '01:22' },
    hijri: { day: hijri, month: 6, year: 1448 } };
}
function cache() {
  return { '2026-12-01': day('05:02', '11:44', '22:58', 21),
    '2026-12-02': day(),
    '2026-12-03': day('05:03', '11:44', '22:58', 23),
    '2026-12-04': day('05:04', '11:45', '22:58', 24),
    '2026-12-05': day('05:05', '11:45', '22:58', 25) };
}
const at = (iso) => new Date(iso);
const popup = (data, time) => view(data, at(time), 0, 30, 30);

test('validates AlAdhan clock strings', () => {
  assert.equal(parseTime('5:03 (EET)'), '05:03');
  assert.equal(parseTime('24:03'), null);
  assert.equal(parseTime('05:61'), null);
});

test('next-day Fajr: heading and highlighted row use one timestamp', () => {
  const state = popup(cache(), '2026-12-02T23:15:00+02:00');
  assert.equal(state.state.next.name, 'Fajr');
  assert.equal(state.state.next.day, '2026-12-03');
  const selected = state.rows.filter((row) => row.active);
  assert.equal(selected.length, 1);
  assert.equal(selected[0].key, 'Fajr');
  assert.equal(selected[0].ts, state.state.next.ts);
  assert.equal(formatTime(selected[0].ts, false), '5:03 AM');
  assert.match(countdownText(state.state.next, at('2026-12-02T23:15:00+02:00').getTime()), /^In /);
});

test('pill shows Midnight after Isha, while popup still shows Fajr', () => {
  const data = cache();
  const now = at('2026-12-02T19:00:00+02:00');
  assert.equal(compactState(data, now, 30, 30).next.name, 'Midnight');
  assert.equal(popup(data, '2026-12-02T19:00:00+02:00').state.next.name, 'Fajr');
});

test('pill shows Sunrise between Fajr and sunrise, then Dhuhr', () => {
  const data = cache();
  assert.equal(compactState(data, at('2026-12-03T05:30:00+02:00'), 30, 30).next.name, 'Sunrise');
  assert.equal(compactState(data, at('2026-12-03T06:35:00+02:00'), 30, 30).next.name, 'Dhuhr');
  assert.equal(popup(data, '2026-12-03T05:30:00+02:00').state.next.name, 'Dhuhr');
});

test('Islamic midnight after civil midnight uses the following day', () => {
  const data = cache();
  data['2026-12-02'].times.Midnight = '00:30';
  assert.equal(nightTimestamp('2026-12-02', data['2026-12-02'].times, 'Midnight'),
    timestamp('2026-12-03', '00:30'));
  const state = compactState(data, at('2026-12-03T00:12:00+02:00'), 30, 30);
  assert.equal(state.next.name, 'Midnight');
  assert.equal(state.next.ts, timestamp('2026-12-03', '00:30'));
  assert.equal(state.short, '−18m');
  assert.equal(compactExtra(data, at('2026-12-03T00:31:00+02:00')), null);
});

test('Hijri date advances at Maghrib; next Dhuhr is Friday Jumu\'ah', () => {
  const data = cache();
  const before = popup(data, '2026-12-03T16:54:00+02:00');
  const after = popup(data, '2026-12-03T16:56:00+02:00');
  assert.equal(before.rollover, false);
  assert.equal(before.hijriKey, '2026-12-03');
  assert.equal(after.rollover, true);
  assert.equal(after.hijriKey, '2026-12-04');
  assert.equal(after.hijri.day, 24);
  const dhuhr = after.rows.find((row) => row.key === 'Dhuhr');
  assert.equal(dhuhr.name, 'Jumu\'ah');
  assert.equal(dhuhr.ts, timestamp('2026-12-04', '11:45'));
});

test('Friday Jumu\'ah is determined from the prayer date', () => {
  const state = popup(cache(), '2026-12-04T10:00:00+02:00').state;
  assert.equal(state.next.name, 'Dhuhr');
  assert.equal(label(state.next.name, state.next.ts), 'Jumu\'ah');
});

test('highlight is unique and follows the next prayer at transitions', () => {
  const data = cache();
  for (const time of [ '2026-12-03T04:59:00+02:00',
    '2026-12-03T05:10:00+02:00', '2026-12-03T11:50:00+02:00',
    '2026-12-03T14:45:00+02:00', '2026-12-03T17:00:00+02:00',
    '2026-12-03T19:00:00+02:00' ]) {
    const state = popup(data, time);
    const active = state.rows.filter((row) => row.active);
    assert.equal(active.length, 1, time);
    assert.equal(active[0].key, state.state.next.name);
    assert.equal(active[0].ts, state.state.next.ts);
  }
});

test('AlAdhan URL chooses the configured coordinate/city endpoint', () => {
  const base = { mode: 'coordinates', latitude: '29.97', longitude: '31.27',
    school: 0, method: 'auto', midnightMode: 1 };
  const coords = new URL(urlFor('2026-12-03', base));
  assert.equal(coords.pathname, '/v1/timings/03-12-2026');
  assert.equal(coords.searchParams.get('latitude'), '29.97');
  assert.equal(coords.searchParams.has('city'), false);
  const city = new URL(urlFor('2026-12-03', { ...base, mode: 'city', city: 'Cairo', country: 'Egypt' }));
  assert.equal(city.pathname, '/v1/timingsByCity/03-12-2026');
  assert.equal(city.searchParams.get('city'), 'Cairo');
});
