// Circle schedule for one game. Seat 0 stays. The others step one place
// each round, and lines are drawn straight across. An odd room has one
// leftover. That person joins the pair that adds the fewest repeated
// meetings, and a tie reuses the oldest meeting.
export function matchRounds(playerIds, rounds = 5) {
  if (!Array.isArray(playerIds) || playerIds.length < 4 || playerIds.length > 8) {
    throw new Error('A game has 4 to 8 players.');
  }
  if (!Number.isInteger(rounds) || rounds < 1 || rounds > 5) {
    throw new Error('A game has 1 to 5 rounds.');
  }
  const bye = Symbol('bye');
  let seats = playerIds.length % 2 === 0 ? [...playerIds] : [...playerIds, bye];
  const met = new Map();
  const schedule = [];
  for (let round = 0; round < rounds; round++) {
    const across = pairsAcross(seats);
    let leftover = null;
    const pairs = [];
    for (const pair of across) {
      if (pair.includes(bye)) leftover = pair.find(id => id !== bye);
      else pairs.push(pair);
    }
    const matches = leftover == null ? pairs : withThrouple(leftover, pairs, met);
    remember(matches, round, met);
    schedule.push(matches);
    seats = step(seats);
  }
  return schedule;
}

function pairsAcross(seats) {
  const pairs = [];
  for (let i = 0; i < seats.length / 2; i++) pairs.push([seats[i], seats[seats.length - 1 - i]]);
  return pairs;
}

function withThrouple(leftover, pairs, met) {
  let chosen = 0;
  let bestRepeats = Infinity;
  let oldest = Infinity;
  pairs.forEach((pair, index) => {
    const edges = [[leftover, pair[0]], [leftover, pair[1]], pair];
    let repeats = 0;
    let age = Infinity;
    for (const [a, b] of edges) {
      const when = met.get(key(a, b));
      if (when == null) continue;
      repeats += 1;
      if (when < age) age = when;
    }
    if (repeats < bestRepeats || (repeats === bestRepeats && age < oldest)) {
      bestRepeats = repeats;
      oldest = age;
      chosen = index;
    }
  });
  return pairs.map((pair, index) => index === chosen ? [leftover, pair[0], pair[1]] : pair);
}

function remember(matches, round, met) {
  for (const match of matches) {
    for (let i = 0; i < match.length; i++) {
      for (let j = i + 1; j < match.length; j++) {
        const id = key(match[i], match[j]);
        if (!met.has(id)) met.set(id, round);
      }
    }
  }
}

function key(a, b) {
  return a < b ? `${a}\0${b}` : `${b}\0${a}`;
}

function step(seats) {
  const next = [seats[0], seats[seats.length - 1], ...seats.slice(1, -1)];
  return next;
}
