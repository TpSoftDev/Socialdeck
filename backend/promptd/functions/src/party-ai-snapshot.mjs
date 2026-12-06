import {createHash} from 'node:crypto';
import {fail} from './errors.mjs';

const canonical = value => Array.isArray(value) ? value.map(canonical)
  : value && typeof value === 'object'
    ? Object.fromEntries(Object.keys(value).sort().map(key => [key, canonical(value[key])])) : value;
export const setupFingerprint = setup => createHash('sha256').update(JSON.stringify(canonical({
  revision: setup.revision, sessionId: setup.sessionId, savedBy: setup.savedBy,
  settings: setup.settings, prompts: setup.prompts ?? [],
}))).digest('hex');

// Server-only snapshot has no session TTL. Membership is intentionally not part
// of its identity; editing the approved setup is. Never trust client session data.
export async function approvedPartySession(db, tx, partyId, party, setup, now) {
  if (!setup || setup.revision !== party.revision || !setup.sessionId)
    fail('failed-precondition', 'Save the approved AI setup before starting.');
  const ref = db.doc(`promptdPartySetups/${partyId}`);
  const saved = (await tx.get(ref)).data();
  const fingerprint = setupFingerprint(setup);
  if (saved?.fingerprint === fingerprint) return {session: saved.session};
  const record = (await tx.get(db.doc(`promptdSessions/${setup.sessionId}`))).data();
  const session = record?.value;
  if (!session || record.expiresAt?.toMillis() <= now || !record.expiresAt ||
      session.owner !== setup.savedBy || session.prompts?.length !== 5 ||
      !session.prompts.every(p => session.feedback?.some(f => f.promptId === p.id && f.accepted)))
    fail('failed-precondition', 'The approved AI session has expired or is incomplete. Ask the host to save AI setup again.');
  return {session, snapshot: {ref, value: {fingerprint, session, savedAt: new Date(now)}}};
}

export async function preservePartyAiSetup(db, uid, partyId, now = Date.now()) {
  if (!uid) fail('unauthenticated', 'Sign in.');
  if (typeof partyId !== 'string' || !/^\d{6}$/.test(partyId)) fail('invalid-argument', 'Invalid party code.');
  return db.runTransaction(async tx => {
    const [p, s] = await tx.getAll(db.doc(`parties/${partyId}`), db.doc(`parties/${partyId}/aiSetup/current`));
    const party = p.data();
    if (!party || party.hostId !== uid || !party.memberIds?.includes(uid) || party.phase !== 'lobby')
      fail('permission-denied', 'Only the current lobby host can save AI setup.');
    const {snapshot} = await approvedPartySession(db, tx, partyId, party, s.data(), now);
    if (snapshot) tx.set(snapshot.ref, snapshot.value);
    return {saved: true};
  });
}
