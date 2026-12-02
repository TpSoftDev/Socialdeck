import { randomUUID } from 'node:crypto';
import { PromptError } from './errors.mjs';
export const POOL_PREFIX = 'promptd-pool-';
export const LEASE_MS = 30 * 60 * 1000;
const fail = (code, message) => { throw new PromptError(code, message); };
export function validPoolIdentity(auth, slots, now = Date.now()) {
  if (!auth?.uid) return false;
  if (!auth.uid.startsWith(POOL_PREFIX)) return true;
  const slot = slots?.[auth.uid];
  return !!slot?.leaseId && slot.leaseId === auth.token?.promptdPoolLease && slot.expiresAtMs > now;
}
export class TestPlayerPool {
  constructor(db, auth, now = Date.now) { this.db = db; this.auth = auth; this.now = now; }
  async assertIdentity(auth) {
    if (!auth?.uid) fail('unauthenticated', 'Sign in first.');
    if (!auth.uid.startsWith(POOL_PREFIX)) return;
    const state = (await this.db.doc('promptdTestPool/state').get()).data();
    if (!validPoolIdentity(auth, state?.slots, this.now())) fail('permission-denied', 'Your test session expired. Sign in to your own account to reserve players again.');
  }
  async manage(auth, data) {
    if (!auth?.uid) fail('unauthenticated', 'Sign in to your own account first.');
    if (!data || !['reserve', 'resume', 'renew', 'token', 'release'].includes(data.action)
        || Object.keys(data).some(k => !['action', 'count', 'uid'].includes(k))) fail('invalid-argument', 'Invalid test pool request.');
    if (data.action === 'reserve' && (!Number.isInteger(data.count) || data.count < 4 || data.count > 8)) fail('invalid-argument', 'Choose 4 to 8 players.');
    const stateRef = this.db.doc('promptdTestPool/state');
    const result = await this.db.runTransaction(async tx => {
      const state = (await tx.get(stateRef)).data();
      const access = (await tx.get(this.db.doc('promptdTestPool/access'))).data();
      const slots = structuredClone(state?.slots ?? {});
      const now = this.now();
      const isPool = auth.uid.startsWith(POOL_PREFIX);
      if (isPool && !validPoolIdentity(auth, slots, now)) fail('permission-denied', 'Your test session expired. Sign in to your own account again.');
      const owner = isPool ? slots[auth.uid].ownerUid : auth.uid;
      if (!access?.authorizedUids?.includes(owner)) fail('permission-denied', 'This account is not authorized for multiplayer testing.');
      let entries = Object.entries(slots).filter(([, s]) => s.ownerUid === owner && s.expiresAtMs > now);
      if (data.action === 'reserve') {
        if (entries.length && entries.length !== data.count) fail('failed-precondition', 'Finish testing before choosing a different number of players.');
        if (!entries.length) {
          const free = Object.entries(slots).filter(([, s]) => !s.leaseId || s.expiresAtMs <= now);
          if (free.length < data.count) fail('resource-exhausted', `Only ${free.length} test players are available. Try fewer players or wait for another tester to finish.`);
          const leaseId = randomUUID();
          entries = free.slice(0, data.count);
          for (const [, s] of entries) Object.assign(s, {ownerUid: owner, leaseId, expiresAtMs: now + LEASE_MS});
        }
      }
      if (!entries.length) fail('failed-precondition', 'No active test session. Start fresh to reserve players.');
      if (data.action === 'release') {
        for (const [, s] of entries) Object.assign(s, {ownerUid: null, leaseId: null, expiresAtMs: 0});
        tx.set(stateRef, {slots});
        return {released: true};
      }
      if (data.action === 'token' && !entries.some(([uid]) => uid === data.uid)) fail('permission-denied', 'That player belongs to another test session.');
      for (const [, s] of entries) s.expiresAtMs = now + LEASE_MS;
      tx.set(stateRef, {slots});
      return {players: entries.map(([uid, s]) => ({uid, username: s.username})), expiresAtMs: now + LEASE_MS,
        ...(data.action === 'token' ? {target: data.uid, leaseId: slots[data.uid].leaseId} : {})};
    });
    if (result.target) {
      try {
        const token = await this.auth.createCustomToken(result.target, {promptdPoolLease: result.leaseId});
        return {token};
      } catch (error) {
        // Do not log claims, tokens, account IDs or raw provider responses.
        const missingSigningPermission = /iam\.serviceAccounts\.signBlob|permission.*signBlob/i.test(error.message ?? '');
        console.error('Test pool token issuance failed', {
          code: typeof error.code === 'string' ? error.code : 'unknown',
          missingSigningPermission,
        });
        fail('failed-precondition', missingSigningPermission
          ? 'The server needs permission to sign test-player tokens. Ask the Firebase administrator to enable token signing.'
          : 'Test-player sign-in is temporarily unavailable. Please retry.');
      }
    }
    return result;
  }
}
