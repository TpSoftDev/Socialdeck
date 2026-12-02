// Creates an isolated test roster through normal Firebase Auth and Firestore rules.
// No Admin SDK, service-account key, or shared credentials.
import {randomBytes} from 'node:crypto';
import {mkdir, readFile, writeFile, rename, open, unlink} from 'node:fs/promises';
import {homedir} from 'node:os';
import {dirname, join, resolve, relative, isAbsolute} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

export const projectId = 'socialdeck-dev';
export function newRoster() {
  const namespace = randomBytes(8).toString('hex');
  return {version: 1, projectId, namespace, accounts: Array.from({length: 8}, (_, i) => ({
    email: `sdtest-${namespace}-p${i + 1}@example.invalid`,
    password: `Sd!9${randomBytes(24).toString('base64url')}`,
    username: `test_${namespace}_p${i + 1}`,
    uid: null,
  }))};
}
export function validateRoster(state) {
  if (state?.version !== 1 || state.projectId !== projectId ||
      !/^[a-f0-9]{16}$/.test(state.namespace) || !Array.isArray(state.accounts) || state.accounts.length !== 8) {
    throw Error('Invalid saved roster. Keep this file and investigate; do not create replacement accounts.');
  }
  state.accounts.forEach((a, i) => {
    if (a.email !== `sdtest-${state.namespace}-p${i + 1}@example.invalid` ||
        typeof a.password !== 'string' || a.password.length < 24 ||
        a.username !== `test_${state.namespace}_p${i + 1}` ||
        !(a.uid === null || (typeof a.uid === 'string' && /^[A-Za-z0-9_-]+$/.test(a.uid)))) {
      throw Error('Invalid saved test account.');
    }
  });
  const ids = state.accounts.map(a => a.uid).filter(Boolean);
  if (new Set(ids).size !== ids.length) throw Error('Duplicate test identities.');
}
export function firebaseConfig(source, platform) {
  if (!['android', 'ios'].includes(platform)) throw Error('Use --platform android or --platform ios.');
  const block = source.match(new RegExp(`static const FirebaseOptions ${platform} = FirebaseOptions\\(([\\s\\S]*?)\\);`))?.[1];
  if (!block || !block.includes(`projectId: '${projectId}'`)) throw Error('Only socialdeck-dev is supported.');
  const apiKey = block.match(/apiKey:\s*'([^']+)'/)?.[1];
  if (!apiKey) throw Error('Firebase app configuration was not found.');
  return {apiKey};
}
export class FirebaseRequestError extends Error {
  constructor(code) { super(`Firebase request failed (${code}). Re-run the same command to resume.`); this.code = code; }
}
export function firebaseClient(apiKey, fetchImpl = fetch) {
  async function request(url, options = {}) {
    let response;
    try { response = await fetchImpl(url, {...options, signal: AbortSignal.timeout(30000)}); }
    catch { throw new FirebaseRequestError('NETWORK_OR_TIMEOUT'); }
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      const raw = data.error?.status || data.error?.message || `HTTP_${response.status}`;
      // Never echo response bodies, URLs, passwords, or tokens.
      const code = /^[A-Z_0-9]+$/.test(raw) ? raw : `HTTP_${response.status}`;
      throw new FirebaseRequestError(code);
    }
    return data;
  }
  const auth = (action, account) => request(
    `https://identitytoolkit.googleapis.com/v1/accounts:${action}?key=${encodeURIComponent(apiKey)}`,
    {method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({email: account.email, password: account.password, returnSecureToken: true})},
  );
  return {
    signUp: a => auth('signUp', a),
    signIn: a => auth('signInWithPassword', a),
    async ensureProfile(account, token) {
      const url = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/users/${account.uid}`;
      const headers = {Authorization: `Bearer ${token}`, 'Content-Type': 'application/json'};
      try { await request(url, {headers}); return; }
      catch (e) { if (e.code !== 'NOT_FOUND') throw e; }
      // Create only. A repeated run must never overwrite a player's profile/decks.
      try {
        await request(`${url}?currentDocument.exists=false`, {method: 'PATCH', headers,
          body: JSON.stringify({fields: {
            username: {stringValue: account.username},
            username_insensitive: {stringValue: account.username.toLowerCase()},
            email: {stringValue: account.email},
            onboardingComplete: {booleanValue: true},
          }})});
      } catch (e) { if (e.code !== 'ALREADY_EXISTS' && e.code !== 'FAILED_PRECONDITION') throw e; }
    },
  };
}
export async function provisionRoster(state, client, save, progress = () => {}) {
  validateRoster(state);
  // Passwords are persisted BEFORE requests so a timeout can be resumed safely.
  await save(state);
  for (const [i, account] of state.accounts.entries()) {
    let auth;
    if (account.uid) auth = await client.signIn(account);
    else {
      try { auth = await client.signUp(account); }
      catch (e) {
        if (e.code !== 'EMAIL_EXISTS') throw e;
        auth = await client.signIn(account);
      }
    }
    if (typeof auth.localId !== 'string' || !/^[A-Za-z0-9_-]+$/.test(auth.localId) ||
        !auth.idToken || (account.uid && account.uid !== auth.localId)) throw Error('Test identity mismatch.');
    account.uid = auth.localId;
    await save(state);
    await client.ensureProfile(account, auth.idToken);
    progress(i + 1);
  }
  validateRoster(state);
  return {SOCIALDECK_TEST_ACCOUNTS: Buffer.from(JSON.stringify(state.accounts)).toString('base64'),
    PROMPTD_TEST_30_SECONDS: 'false'};
}
async function savePrivate(path, value) {
  const temporary = `${path}.tmp`;
  await writeFile(temporary, JSON.stringify(value, null, 2), {mode: 0o600});
  await rename(temporary, path);
}
export async function main(args = process.argv.slice(2)) {
  if (args.includes('--help')) {
    console.log('node tool/setup-test-players.mjs [--platform android|ios]\nCreates/reuses eight personal test accounts, then prints the Flutter launch command.');
    return;
  }
  if (args.length && (args.length !== 2 || args[0] !== '--platform')) throw Error('Use --help for supported arguments.');
  const platform = args[1] || 'android';
  const repo = resolve(dirname(fileURLToPath(import.meta.url)), '..');
  const config = firebaseConfig(await readFile(join(repo, 'lib/firebase_options.dart'), 'utf8'), platform);
  const directory = join(homedir(), '.socialdeck', 'test-players', projectId);
  const inside = relative(repo, directory);
  if (!inside || (!inside.startsWith('..') && !isAbsolute(inside))) throw Error('Credential storage must be outside the checkout.');
  await mkdir(directory, {recursive: true, mode: 0o700});
  const lockPath = join(directory, 'setup.lock');
  let lock;
  try { lock = await open(lockPath, 'wx', 0o600); }
  catch { throw Error(`Another setup may be running. If it stopped unexpectedly, remove only ${lockPath} and retry.`); }
  try {
    const statePath = join(directory, 'accounts.json');
    let state;
    try { state = JSON.parse(await readFile(statePath, 'utf8')); }
    catch (e) { if (e.code !== 'ENOENT') throw Error('Cannot read saved roster; it has not been overwritten.'); state = newRoster(); }
    const definitions = await provisionRoster(state, firebaseClient(config.apiKey),
      value => savePrivate(statePath, value), n => console.log(`Player ${n}/8 ready`));
    const definesPath = join(directory, 'host-switcher-defines.json');
    await savePrivate(definesPath, definitions);
    console.log('Eight personal Firebase test players are ready. Existing profiles and decks are preserved.');
    console.log(`Run from this checkout:\nflutter run --dart-define-from-file="${definesPath}"`);
    console.log('Then: Profile > Dev Tools > Prompt\'d Dev > Host Lobby Test.');
  } finally { await lock.close(); await unlink(lockPath); }
}
if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
