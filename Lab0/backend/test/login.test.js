import test from 'node:test';
import assert from 'node:assert/strict';
import { hashPassword, verifyPassword } from '../src/auth.js';

test('Кадр принимает верный пароль и отклоняет ошибочный', async () => {
  const hash = await hashPassword('cinema-demo');
  assert.equal(await verifyPassword('cinema-demo', hash), true);
  assert.equal(await verifyPassword('wrong-demo', hash), false);
});
