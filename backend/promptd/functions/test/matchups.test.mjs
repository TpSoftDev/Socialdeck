import {test} from 'node:test';
import assert from 'node:assert/strict';
import {matchRounds} from '../src/matchups.mjs';

const eight = ['1','2','3','4','5','6','7','8'];

test('eight players follow the circle table', () => {
  const rounds = matchRounds(eight);
  assert.deepEqual(rounds, [
    [['1','8'],['2','7'],['3','6'],['4','5']],
    [['1','7'],['8','6'],['2','5'],['3','4']],
    [['1','6'],['7','5'],['8','4'],['2','3']],
    [['1','5'],['6','4'],['7','3'],['8','2']],
    [['1','4'],['5','3'],['6','2'],['7','8']],
  ]);
});

test('even rooms are pairs and odd rooms have one throuple', () => {
  for (const count of [4, 6, 8]) {
    for (const round of matchRounds(Array.from({length: count}, (_, i) => String(i + 1)))) {
      assert.ok(round.every(match => match.length === 2));
    }
  }
  for (const count of [5, 7]) {
    for (const round of matchRounds(Array.from({length: count}, (_, i) => String(i + 1)))) {
      assert.equal(round.filter(match => match.length === 3).length, 1);
      assert.ok(round.every(match => match.length === 2 || match.length === 3));
      const seen = round.flat();
      assert.equal(new Set(seen).size, count);
    }
  }
});

test('four players repeat rounds 1 and 2 as rounds 4 and 5', () => {
  const rounds = matchRounds(['1','2','3','4']);
  assert.deepEqual(rounds[3], rounds[0]);
  assert.deepEqual(rounds[4], rounds[1]);
});

test('five players repeat a meeting in round 2', () => {
  assert.equal(firstRepeat(matchRounds(['1','2','3','4','5'])), 1);
});

function firstRepeat(rounds) {
  const seen = new Set();
  for (let round = 0; round < rounds.length; round++) {
    for (const match of rounds[round]) {
      for (let i = 0; i < match.length; i++) {
        for (let j = i + 1; j < match.length; j++) {
          const id = [match[i], match[j]].sort().join('-');
          if (seen.has(id)) return round;
          seen.add(id);
        }
      }
    }
  }
  return -1;
}
