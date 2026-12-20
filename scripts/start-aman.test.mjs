import test from 'node:test';
import assert from 'node:assert/strict';
import { parseAdbDevices, parseArgs, resolveAndroidApiUrl } from './start-aman.mjs';

test('parseArgs handles phone flags and preserves backwards-compatible defaults', () => {
  assert.deepEqual(parseArgs([]).phone, 'auto');
  assert.equal(parseArgs(['--phone']).phone, 'usb');
  assert.equal(parseArgs(['--phone=wifi']).phone, 'wifi');
  assert.equal(parseArgs(['--no-phone']).phone, 'skip');
  assert.equal(parseArgs(['--phone=off']).phone, 'skip');
  assert.equal(parseArgs(['--device=2A091FDH20045X']).device, '2A091FDH20045X');
});

test('parseAdbDevices classifies ready, unauthorized, and offline devices with models', () => {
  const sample = `
List of devices attached
* daemon not running; starting now at tcp:5037
* daemon started successfully
2A091FDH20045X         device product:panther model:Pixel_7 device:panther transport_id:2
ABCDEF123456           unauthorized transport_id:3
OLD999                 offline transport_id:4
`;
  const parsed = parseAdbDevices(sample);
  assert.deepEqual(parsed.ready, [{ serial: '2A091FDH20045X', state: 'device', model: 'Pixel 7' }]);
  assert.deepEqual(parsed.unauthorized, [{ serial: 'ABCDEF123456', state: 'unauthorized', model: null }]);
  assert.deepEqual(parsed.offline, [{ serial: 'OLD999', state: 'offline', model: null }]);
});

test('resolveAndroidApiUrl uses localhost for USB reverse and LAN IP for wifi', () => {
  assert.equal(
    resolveAndroidApiUrl({ phoneMode: 'auto', webPort: 3000, lanIp: '192.168.192.14' }),
    'http://localhost:3000'
  );
  assert.equal(
    resolveAndroidApiUrl({ phoneMode: 'usb', webPort: 3005, lanIp: '192.168.192.14' }),
    'http://localhost:3005'
  );
  assert.equal(
    resolveAndroidApiUrl({ phoneMode: 'wifi', webPort: 3000, lanIp: '192.168.192.14' }),
    'http://192.168.192.14:3000'
  );
  assert.throws(() => resolveAndroidApiUrl({ phoneMode: 'wifi', webPort: 3000, lanIp: null }));
});

