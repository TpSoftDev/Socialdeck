import test from 'node:test';
import assert from 'node:assert/strict';
import {newRoster, validateRoster, firebaseConfig, firebaseClient, provisionRoster, FirebaseRequestError} from './setup-test-players.mjs';

function fixture() {
  const users = new Map(), profiles = new Map(), events = [];
  let next = 1;
  const client = {
    async signUp(a) {
      events.push('signup');
      if (users.has(a.email)) throw new FirebaseRequestError('EMAIL_EXISTS');
      const uid = `uid-${next++}`;
      users.set(a.email, {uid, password: a.password});
      return {localId: uid, idToken: `token-${uid}`};
    },
    async signIn(a) {
      events.push('signin');
      const user = users.get(a.email);
      assert.equal(user.password, a.password);
      return {localId: user.uid, idToken: `token-${user.uid}`};
    },
    async ensureProfile(a) { if (!profiles.has(a.uid)) profiles.set(a.uid, {username: a.username}); },
  };
  let saved;
  return {users, profiles, events, client, save: async s => {events.push('save'); saved = structuredClone(s);}, saved: () => saved};
}
test('each developer gets eight distinct accounts and different random credentials', () => {
  const a = newRoster(), b = newRoster(); validateRoster(a); validateRoster(b);
  assert.notEqual(a.namespace, b.namespace);
  assert.equal(new Set(a.accounts.map(p => p.email)).size, 8);
  assert.equal(new Set(a.accounts.map(p => p.password)).size, 8);
});
test('rejects production, malformed and duplicate rosters before any request', async () => {
  const a = newRoster(); a.projectId = 'production';
  await assert.rejects(provisionRoster(a, {}, async () => assert.fail()), /Invalid saved roster/);
  const b = newRoster(); b.accounts[0].uid = 'same'; b.accounts[1].uid = 'same';
  assert.throws(() => validateRoster(b), /Duplicate/);
});
test('writes credentials before signup and emits the existing eight-player config', async () => {
  const f = fixture(), state = newRoster();
  const result = await provisionRoster(state, f.client, f.save);
  assert.equal(f.events[0], 'save'); assert.equal(f.users.size, 8);
  assert.equal(f.profiles.size, 8);
  const decoded = JSON.parse(Buffer.from(result.SOCIALDECK_TEST_ACCOUNTS, 'base64'));
  assert.deepEqual(decoded, state.accounts);
  assert.equal(result.PROMPTD_TEST_30_SECONDS, 'false');
});
test('rerun keeps identities, edited profiles and decks; creates no more accounts', async () => {
  const f = fixture(), state = newRoster();
  await provisionRoster(state, f.client, f.save);
  const original = structuredClone(state);
  f.profiles.set(state.accounts[0].uid, {username: 'Changed', decks: ['saved-deck']});
  f.events.length = 0;
  await provisionRoster(state, f.client, f.save);
  assert.deepEqual(state, original); assert.equal(f.users.size, 8);
  assert.equal(f.events.filter(e => e === 'signup').length, 0);
  assert.deepEqual(f.profiles.get(state.accounts[0].uid), {username: 'Changed', decks: ['saved-deck']});
});
test('recovers a signup that succeeded remotely before timeout/checkpoint', async () => {
  const f = fixture(), state = newRoster();
  await f.save(state); await f.client.signUp(state.accounts[0]);
  await provisionRoster(f.saved(), f.client, f.save);
  assert.equal(f.users.size, 8); assert.equal(f.profiles.size, 8);
});
test('resumes after profile failure without replacing created accounts', async () => {
  const f = fixture(), state = newRoster(); let fail = true;
  const client = {...f.client, async ensureProfile(a) {
    if (fail) throw new FirebaseRequestError('PERMISSION_DENIED');
    return f.client.ensureProfile(a);
  }};
  await assert.rejects(provisionRoster(state, client, f.save), /PERMISSION_DENIED/);
  assert.equal(f.saved().accounts[0].uid, 'uid-1');
  fail = false; await provisionRoster(f.saved(), client, f.save);
  assert.equal(f.users.size, 8);
});
test('does not silently replace deleted or mismatched identities', async () => {
  const f = fixture(), state = newRoster(); await provisionRoster(state, f.client, f.save);
  await assert.rejects(provisionRoster(state, {...f.client, signIn: async () => ({localId:'other',idToken:'token'})}, f.save), /identity mismatch/);
});
test('reads only dev Firebase configuration for requested mobile platform', () => {
  const source = "static const FirebaseOptions android = FirebaseOptions(apiKey: 'public-key', projectId: 'socialdeck-dev');";
  assert.deepEqual(firebaseConfig(source, 'android'), {apiKey:'public-key'});
  assert.throws(() => firebaseConfig(source.replace('socialdeck-dev', 'prod'), 'android'));
  assert.throws(() => firebaseConfig(source, 'web'));
});
test('Firestore uses the player token and never overwrites an existing profile', async () => {
  const calls = [];
  const client = firebaseClient('public-key', async (url, options) => {
    calls.push({url, options}); return {ok:true, json: async () => ({fields:{username:{stringValue:'Existing'}}})};
  });
  await client.ensureProfile({uid:'uid-1'}, 'player-token');
  assert.equal(calls.length, 1); assert.equal(calls[0].options.headers.Authorization, 'Bearer player-token');
  assert.equal(calls[0].options.method, undefined);
});
test('profile creation is conditional and errors do not expose response secrets', async () => {
  const calls = [];
  const client = firebaseClient('public-key', async (url, options) => {
    calls.push({url, options}); return calls.length === 1
      ? {ok:false, status:404, json:async()=>({error:{status:'NOT_FOUND'}})}
      : {ok:true, json:async()=>({})};
  });
  await client.ensureProfile({uid:'uid-1', username:'test', email:'test@example.invalid'}, 'token');
  assert.ok(calls[1].url.endsWith('?currentDocument.exists=false'));
  assert.equal(calls[1].options.method, 'PATCH');
  const bad = firebaseClient('public-key', async()=>({ok:false,status:400,json:async()=>({error:{message:'secret password token'}})}));
  await assert.rejects(bad.signIn({}), error => !error.message.includes('secret') && error.code === 'HTTP_400');
});
