// Finalized matchup scoring. Only roster members outside the matchup vote.
export function scoreMatch(game, match, matchId) {
 const roster=game.playerIds||[], competitors=match.players||[];
 const ballots=Object.fromEntries(Object.entries(match.votes||{}).filter(([id,choice])=>roster.includes(id)&&!competitors.includes(id)&&competitors.includes(choice)));
 const counts=Object.fromEntries(competitors.map(id=>[id,Object.values(ballots).filter(choice=>choice===id).length]));
 const top=Math.max(0,...Object.values(counts));
 const winnerIds=top>0?competitors.filter(id=>counts[id]===top):[];
 const outcome=winnerIds.length===1?'winner':'tie';
 const prior=new Map((game.players||[]).map(p=>[p.playerId,p]));
 const awards={};
 const players=roster.map(id=>{
  const old=prior.get(id)||{};
  const previous=old.points??game.scores?.[id]??0;
  const competitor=competitors.includes(id);
  const votes=counts[id]||0;
  const opponentVotes=Math.max(0,...competitors.filter(other=>other!==id).map(other=>counts[other]));
  const delta=competitor?5*votes*(votes+1)-Math.max(0,opponentVotes-votes)*10
    :!ballots[id]?-50:outcome==='winner'&&winnerIds.includes(ballots[id])?20:10;
  const points=Math.max(0,previous+delta);
  awards[id]={role:competitor?'competitor':'voter',delta,change:points-previous,previous,points};
  return {playerId:id,playerName:old.playerName||id,points,totalVotes:(old.totalVotes||0)+(competitor?votes:0),matchWins:(old.matchWins||0)+(competitor&&outcome==='winner'&&winnerIds.includes(id)?1:0)};
 });
 return {players,display:{matchId,outcome,winnerIds,players:competitors.map(id=>({playerId:id,votes:counts[id]})),missingVoters:roster.filter(id=>!competitors.includes(id)&&!ballots[id]),ballots,awards}};
}
// Give every completed side its own reading pause, then show both totals.
export const resultsDurationMs = display => {
 const groups=display.players.filter(p=>p.votes>0).length;
 return 1500 + Object.keys(display.ballots).length*600 + groups*2000 + 3000 + 1000 + 6000 + 600;
};
