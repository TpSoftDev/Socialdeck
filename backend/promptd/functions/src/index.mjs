import { GameplayPrompts } from './gameplay.mjs';
import {preservePartyAiSetup} from './party-ai-snapshot.mjs';
import { FastGameplayPromptProvider } from './fast-gameplay-provider.mjs';
import { deliverGameplay, publishCurrentPrompts } from './gameplay-delivery.mjs';
import { initializeApp, getApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall as firebaseOnCall, HttpsError } from 'firebase-functions/v2/https';
import { getAuth } from 'firebase-admin/auth';
import { TestPlayerPool, POOL_PREFIX } from './test-player-pool.mjs';
import { SharedTestPlayerPool, SHARED_PREFIX } from './shared-test-player-pool.mjs';
import { SharedTestMedia } from './shared-test-media.mjs';
import { getStorage } from 'firebase-admin/storage';
import { defineSecret, defineString } from 'firebase-functions/params';
import { PromptService } from './service.mjs';
import { providerSettings } from './provider.mjs';
import { createSetupPromptProvider } from './setup-provider.mjs';
import { FirestoreStore } from './firestore-store.mjs';
import { PromptError } from './errors.mjs';
import { authorizedUid } from './access.mjs';
import { validate } from './validation.mjs';
import config from '../shared/config.json' with { type: 'json' };

initializeApp();
const testPool = new TestPlayerPool(getFirestore(), getAuth());
const sharedTestPool = new SharedTestPlayerPool(getFirestore());
// Normal identities take the unchanged handler. Only newly reserved pool UIDs
// require an active lease, including when their Firebase token is still valid.
function onCall(config, handler) {
  return firebaseOnCall(config, async request => {
    if (request.auth?.uid?.startsWith(POOL_PREFIX)) {
      await safe(() => testPool.assertIdentity(request.auth));
    }
    if (request.auth?.uid?.startsWith(SHARED_PREFIX)) {
      await safe(() => sharedTestPool.assertIdentity(request.auth));
    }
    return handler(request);
  });
}

// Non-secret env selection is resolved at startup/deployment so only the chosen key is bound.
const selected = providerSettings(process.env.PROMPT_PROVIDER || 'gemini');
// IA: Cloud deployment uses a Prompt'd-only secret, leaving teammates' keys alone.
// Local emulators keep the original provider key names from .secret.local.
const apiKey = defineSecret(process.env.PROMPTD_API_KEY_SECRET || selected.secret);
const model = defineString(selected.modelEnv, { default: selected.defaultModel });
const testers = defineString('PROMPTD_TESTER_UIDS', { default: '' });
const emulator = process.env.FUNCTIONS_EMULATOR === 'true';
const store = new FirestoreStore(getFirestore());
const options = { region: 'us-central1', timeoutSeconds: 90, maxInstances: 3, concurrency: 10, enforceAppCheck: process.env.PROMPTD_ENFORCE_APP_CHECK === 'true' };
function uidOf(request) {
  return authorizedUid(request.auth, { emulator, mode: process.env.PROMPTD_ACCESS_MODE || 'allowlist', testers: testers.value() });
}
// IA: Compact setup is local-demo-only by default; explicit legacy selection preserves rollback.
// Existing cloud defaults remain legacy until a separately approved deployment.
function service(withProvider = false) {
  return new PromptService({ store, provider: withProvider ? createSetupPromptProvider({ strategy: process.env.PROMPTD_SETUP_STRATEGY || (emulator && process.env.GCLOUD_PROJECT === 'demo-socialdeck-gameplay' && selected.name === 'openai' ? 'compact' : 'legacy'), name: selected.name, apiKey: apiKey.value(), model: model.value(), thinking: 'low' }) : null });
}
async function safe(action) {
  try { return await action(); } catch (error) {
    if (error instanceof HttpsError) throw error;
    const supported = ['invalid-argument','unauthenticated','permission-denied','aborted','already-exists','failed-precondition','resource-exhausted','unavailable'];
    if (error instanceof PromptError && supported.includes(error.code)) throw new HttpsError(error.code, error.message);
    // Never include raw profile text, provider response, tokens, or credentials in logs/errors.
    throw new HttpsError('internal', 'The prompt service could not complete this request. Please retry.');
  }
}
export const getPromptdServerTime = onCall({ ...options, invoker: 'public' }, request => safe(async () => {
  uidOf(request);
  return { serverTimeMs: Date.now() };
}));

export const getPromptConfiguration = onCall(options, request => safe(async () => {
  uidOf(request); validate('configurationRequest', request.data);
  return { contractVersion: 1, groups: config.groups, more: config.more, less: config.less, styles: Object.fromEntries(Object.entries(config.styles).map(([id, { label, desc, icon }]) => [id, { label, desc, icon }])), reasons: config.reasons };
}));
export const generatePromptExamples = onCall({ ...options, secrets: [apiKey] }, request => safe(() => { const uid = uidOf(request); return service(true).generate(uid, request.data); }));
export const generateNextPrompts = onCall({ ...options, secrets: [apiKey] }, request => safe(() => { const uid = uidOf(request); return service(true).generate(uid, request.data, true); }));
export const submitPromptFeedback = onCall(options, request => safe(() => service().feedback(uidOf(request), request.data)));

// On real cloud, default getFirestore() already targets socialdeck-dev.
// On the local demo-socialdeck-gameplay emulator, the iPhone app is locked
// to socialdeck-dev by GoogleService-Info.plist, so gameplay writes go there.
function gameplayFirestore() {
  if (!emulator || process.env.GCLOUD_PROJECT !== 'demo-socialdeck-gameplay') {
    return getFirestore();
  }
  const name = 'gameplay-phone';
  let app;
  try { app = getApp(name); } catch { app = initializeApp({ projectId: 'socialdeck-dev' }, name); }
  return getFirestore(app);
}
async function gameplayAction(request, method) {
  const { GameStartService } = await import('./game-start.mjs');
  const data = request.data;
  if (!data || Object.keys(data).some(k => k !== 'partyId' && !(method === 'start' && k === 'testActionSeconds'))) {
    throw new HttpsError('invalid-argument', 'Only partyId is accepted.');
  }
  const uid=uidOf(request);
  let testSeconds=null;
  if(data.testActionSeconds!=null){
    const testers=(process.env.PROMPTD_TIMING_TESTERS||'').split(',');
    if(process.env.GCLOUD_PROJECT!=='socialdeck-dev'||data.testActionSeconds!==30||!testers.includes(uid))
      throw new HttpsError('permission-denied','Test timing is restricted to configured development accounts.');
    testSeconds=30;
  }
  return safe(() => new GameStartService(gameplayFirestore())[method](uid, data.partyId,testSeconds));
}
async function localGameAction(request, method) {
  if (!emulator || process.env.GCLOUD_PROJECT !== 'demo-socialdeck-gameplay') {
    throw new HttpsError('failed-precondition', 'Gameplay integration is currently enabled only for local testing.');
  }
  return gameplayAction(request, method);
}
export const startPromptdGame = onCall(options, request => gameplayAction(request, 'start'));
export const preservePromptdPartySetup = onCall({...options, invoker:'public'}, request => safe(() => {
  if (!request.data || Object.keys(request.data).some(key => key !== 'partyId'))
    throw new HttpsError('invalid-argument', 'Only partyId is accepted.');
  return preservePartyAiSetup(gameplayFirestore(), uidOf(request), request.data.partyId);
}));
export const getPromptdGamePreparation = onCall(options, request => localGameAction(request, 'status'));
export const retryPromptdGamePreparation = onCall(options, request => localGameAction(request, 'retry'));
export const closePromptdTutorial = onCall(options, request => {
  const data = request.data;
  if (!data || Object.keys(data).some(k => k !== 'gameId')) {
    throw new HttpsError('invalid-argument', 'Only gameId is accepted.');
  }
  return safe(async () => {
    const { GameStartService } = await import('./game-start.mjs');
    return new GameStartService(gameplayFirestore()).closeTutorial(uidOf(request), data.gameId);
  });
});
export const openPromptdPick = onCall(options, request => {
  const data = request.data;
  if (!data || Object.keys(data).some(k => k !== 'gameId')) {
    throw new HttpsError('invalid-argument', 'Only gameId is accepted.');
  }
  return safe(async () => {
    const { GameStartService } = await import('./game-start.mjs');
    return new GameStartService(gameplayFirestore()).openPick(uidOf(request), data.gameId);
  });
});
export const closePromptdPick = onCall(options, request => {
  const data = request.data;
  if (!data || Object.keys(data).some(k => k !== 'gameId')) {
    throw new HttpsError('invalid-argument', 'Only gameId is accepted.');
  }
  return safe(async () => {
    const { GameStartService } = await import('./game-start.mjs');
    return new GameStartService(gameplayFirestore()).closePick(uidOf(request), data.gameId);
  });
});
export const closePromptdVote = onCall(options, request => {
  const data = request.data;
  if (!data || Object.keys(data).some(k => k !== 'gameId')) {
    throw new HttpsError('invalid-argument', 'Only gameId is accepted.');
  }
  return safe(async () => {
    const { GameStartService } = await import('./game-start.mjs');
    const db=gameplayFirestore();
    const result=await new GameStartService(db).closeVote(uidOf(request), data.gameId);
    await publishCurrentPrompts(db,data.gameId);
    return result;
  });
});
export const castPromptdVote = onCall(options, request => {
  const data = request.data ?? {};
  const allowed = ['gameId', 'round', 'matchId', 'voterPlayerId', 'submissionPlayerId'];
  if (Object.keys(data).some(k => !allowed.includes(k))) {
    throw new HttpsError('invalid-argument', 'Only a single ballot is accepted.');
  }
  return safe(async () => {
    const { GameStartService } = await import('./game-start.mjs');
    return new GameStartService(gameplayFirestore()).castVote(uidOf(request), data);
  });
});

// Authenticated callable awaits generation on the server. The app watches
// Firestore while this request runs, so changing the visible player is harmless.
export const ensurePromptdPreparation = onCall({...options,secrets:[apiKey],timeoutSeconds:540,concurrency:3,invoker:'public'}, request => safe(async()=>{
 const uid=uidOf(request),partyId=request.data?.partyId;
 if(typeof partyId!=='string'||!/^\d{6}$/.test(partyId)||Object.keys(request.data).some(k=>k!=='partyId'))throw new HttpsError('invalid-argument','Only partyId is accepted.');
 const db=getFirestore();
 const party=(await db.doc(`parties/${partyId}`).get()).data();
 if(!party?.memberIds?.includes(uid)||party.phase!=='playing')throw new HttpsError('permission-denied','Join this game first.');
 const id=party.activeGameId;
 const record=(await db.doc(`promptdGameplay/${id}`).get()).data();
 if(!record?.value)throw new HttpsError('failed-precondition','AI job unavailable. Start a new game.');
 const provider=new FastGameplayPromptProvider({apiKey:apiKey.value(),model:model.value(),thinking:'low'});
 const worker=new GameplayPrompts({store:new FirestoreStore(db),generator:new PromptService({store:null,provider})});
 for(let attempt=0;attempt<3;attempt++){
  try { await deliverGameplay(db,worker,id); return {gameId:id,status:(await worker.read(id))?.status}; }
  catch(error){
   if(error.code==='aborted')return {gameId:id,status:'preparing'};
   if(attempt===2)throw error;
   await new Promise(resolve=>setTimeout(resolve,1000));
  }
 }
}));

export const finishPromptdGame = onCall(options, request => {
 const data=request.data;
 if(!data||Object.keys(data).some(k=>!['gameId','mode'].includes(k)))throw new HttpsError('invalid-argument','Only gameId and mode are accepted.');
 return safe(async()=>{
  const {GameStartService}=await import('./game-start.mjs');
  return new GameStartService(gameplayFirestore()).finish(uidOf(request),data.gameId,data.mode);
 });
});

export const managePromptdTestPlayers = onCall({...options, invoker: 'public'}, request => safe(() => {
  if (!emulator && process.env.GCLOUD_PROJECT !== 'socialdeck-dev') {
    throw new HttpsError('permission-denied', 'Shared testing is limited to socialdeck-dev.');
  }
  return testPool.manage(request.auth, request.data);
}));

export const managePromptdSharedPlayers = onCall({...options, invoker: 'public'}, request => safe(() => {
  if (!emulator && process.env.GCLOUD_PROJECT !== 'socialdeck-dev') throw new HttpsError('permission-denied','Shared testing is limited to socialdeck-dev.');
  return sharedTestPool.manage(request.auth,request.data);
}));

export const managePromptdSharedMedia = onCall({...options,invoker:'public'},request=>safe(()=>{
  if(!emulator&&process.env.GCLOUD_PROJECT!=='socialdeck-dev')throw new HttpsError('permission-denied','Development project only.');
  return new SharedTestMedia(sharedTestPool,getStorage().bucket('socialdeck-dev.firebasestorage.app')).manage(request.auth,request.data);
}));
