// Seed Prompt'd match documents into the local emulator only.
// Four ready players, seven card links each, three picks already filled
// so this phone can close the round. Pass 5 for the throuple run.
// Party 123456 is Ibrahim's eight-player lobby seed and is left alone.
//
// Usage:
//   GCLOUD_PROJECT=demo-socialdeck-gameplay \
//   FIRESTORE_EMULATOR_HOST=127.0.0.1:8280 \
//   FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9299 \
//   node scripts/seed-matchup-local.mjs
//   node scripts/seed-matchup-local.mjs 5
import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';
import {getAuth} from 'firebase-admin/auth';
import config from '../shared/config.json' with {type: 'json'};
import {matchRounds} from '../src/matchups.mjs';

if (
  process.env.GCLOUD_PROJECT !== 'demo-socialdeck-gameplay' ||
  process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8280' ||
  process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9299'
) {
  throw Error('Demo emulators required');
}

const authApp = initializeApp({projectId: process.env.GCLOUD_PROJECT});
const phoneApp = initializeApp({projectId: 'socialdeck-dev'}, 'phone');
const db = getFirestore(phoneApp);
const auth = getAuth(authApp);
const throuple = process.argv[2] === '5';
const roster = throuple
  ? ['host-test', 'player2', 'player3', 'player4', 'player5']
  : ['host-test', 'player2', 'player3', 'player4'];
const names = {
  'host-test': 'Host',
  player2: 'Amy',
  player3: 'Ben',
  player4: 'Cal',
  player5: 'Dana',
};
const gameId = throuple ? 'matchup-five' : 'matchup-four';
const partyId = throuple ? '555555' : '444444';
const prompts = Array.from({length: 5}, (_, i) => ({
  id: `preview-${i}`,
  text: `Example excluded from gameplay ${i}`,
  topics: ['Pets'],
}));
const profile = {
  contractVersion: 1,
  groupTypes: ['close_friends'],
  groupNote: '',
  styleLevel: 'bold',
  moreOf: ['funny'],
  moreOfNote: '',
  lessOf: [],
  lessOfNote: '',
  safeMode: true,
  averageAge: 25,
  groupDescription: 'Friends who like pets, food and weekend trips.',
  topicLabels: ['Pets', 'Food', 'Weekend Trips'],
};
const session = {
  owner: 'host-test',
  profile,
  effective: config.styles.bold.base,
  prompts,
  feedback: prompts.map((prompt) => ({
    promptId: prompt.id,
    text: prompt.text,
    accepted: true,
  })),
  history: prompts.map((prompt) => prompt.text),
  priorPrompts: [],
};

for (const uid of roster) {
  const email = uid === 'host-test' ? 'host@local.test' : `${uid}@local.test`;
  try {
    await auth.createUser({
      uid,
      email,
      password: 'local-test-password',
      emailVerified: true,
    });
  } catch (error) {
    if (
      error.code !== 'auth/uid-already-exists' &&
      error.code !== 'auth/email-already-exists'
    ) {
      throw error;
    }
  }
  const cards = Array.from({length: 7}, (_, index) => ({
    id: `card-${index + 1}`,
    deckId: 'seed-deck',
    imageUrl: `https://example.invalid/${uid}-card-${index + 1}.jpg`,
  }));
  await db.doc(`users/${uid}`).set({
    username: names[uid],
    onboardingComplete: true,
    email,
  });
  await db.doc(`parties/${partyId}/hands/${uid}`).set({revision: 1, cards});
}

await db.doc('promptdSessions/local-approved').set({
  value: session,
  expiresAt: new Date(Date.now() + 86400000),
});
await db.doc(`parties/${partyId}`).set({
  hostId: 'host-test',
  phase: 'lobby',
  revision: 1,
  game: {
    id: 'promptd',
    rounds: 1,
    requiredCards: 7,
    mixCards: false,
    safeMode: true,
  },
  memberIds: roster,
  members: Object.fromEntries(
    roster.map((uid) => [
      uid,
      {
        name: names[uid],
        characterId: null,
        ready: true,
        cardCount: 7,
        selectionRevision: 1,
      },
    ]),
  ),
  createdAt: new Date(),
  updatedAt: new Date(),
});
await db.doc(`parties/${partyId}/aiSetup/current`).set({
  schemaVersion: 1,
  revision: 1,
  sessionId: 'local-approved',
  savedBy: 'host-test',
  updatedAt: new Date(),
  settings: {
    groups: ['Friends'],
    customGroups: [],
    description: profile.groupDescription,
    topics: profile.topicLabels,
    customTopics: [],
    style: 'bold',
    averageAge: 25,
    safeMode: true,
    rounds: 1,
    mixCards: false,
  },
  prompts,
});
await db.doc('partySessions/host-test').set({partyId});

const schedule = matchRounds(roster, 1);
await db.doc(`promptdGames/${gameId}`).set({
  partyId,
  playerIds: roster,
  roundAmount: 1,
  currentRound: 1,
  phase: 'picking',
  pickEndsAt: new Date(Date.now() + 20000),
  scores: Object.fromEntries(roster.map((id) => [id, 0])),
});

let matchIndex = 0;
for (const players of schedule[0]) {
  matchIndex += 1;
  const picks = Object.fromEntries(
    players.map((id) => [
      id,
      id === 'host-test' ? '' : `${names[id].toLowerCase()}-card`,
    ]),
  );
  await db.doc(`promptdGames/${gameId}/matches/r1m${matchIndex}`).set({
    round: 1,
    players,
    promptId: `prompt-${matchIndex}`,
    picks,
  });
}

console.log(
  `Seeded party ${partyId} and ${gameId}: ${roster.length} ready players.`,
);
