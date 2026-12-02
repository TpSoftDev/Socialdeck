// Server-owned dense ranking: score, votes, wins; names only order true ties.
export function rankLeaderboard(players) {
 const sorted=players.map(p=>({...p})).sort((a,b)=>
  b.points-a.points || b.totalVotes-a.totalVotes || b.matchWins-a.matchWins ||
  a.playerName.localeCompare(b.playerName,'en',{sensitivity:'base'}) || a.playerId.localeCompare(b.playerId));
 let rank=0, previous;
 return sorted.map(p=>{
  const key=[p.points,p.totalVotes,p.matchWins].join(':');
  if(key!==previous){rank++;previous=key;}
  return {...p,rank};
 });
}
// Blank/header, podium bands, player rows, six seconds to read, exit fade.
export const leaderboardDurationMs = rows => 1500 + rows.filter(p=>p.rank<=3).length*600 + rows.length*700 + 6000 + 500;
