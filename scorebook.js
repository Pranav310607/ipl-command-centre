/* The scorebook has no runtime dependencies, including on file://. */
'use strict';

const { matches, names, teams } = window.IPL;
const $ = s => document.querySelector(s);
const page = $('#page'), modal = $('#modal'), detail = $('#detail');
const labels = {overview:'Season overview', matches:'Match archive', players:'Player leaderboard', compare:'Head to head'};
const colors = {
  RCB:'#bc1f3e', GT:'#17446a', CSK:'#f8c22e', MI:'#1661bd', DC:'#1857a8', LSG:'#008498',
  SRH:'#d74a12', RR:'#c52775', KKR:'#563592', PBKS:'#d52939', DD:'#253b7a', DEC:'#365d7f',
  PWI:'#087991', RPS:'#832e77', KXIP:'#bc2531', GL:'#e65e1a', KTK:'#682fa4'
};
const years = Object.keys(teams).reverse();
let year = years[0], games, clubs, featured, roster, tab, pair;
let metric = 'runs', team = '', keyword = '', leagueOnly = false, across = false;
const icon = (path, size=18) => `<svg aria-hidden="true" width="${size}" height="${size}" viewBox="0 0 24 24"><path d="${path}"/></svg>`;
const next = icon('M5 12h14m-6-6 6 6-6 6');
const arrow = icon('m9 6 6 6-6 6');
const trophy = icon('M6 4h12v6a6 6 0 1 1-12 0zM6 6H2q0 7 5 7m11-7h4q0 7-5 7M12 16v4m-4 1h8',16);
const magnify = `<svg aria-hidden="true" viewBox="0 0 24 24"><circle cx="10" cy="10" r="6.7"/><path d="m15 15 6 6"/></svg>`;
const esc = s => String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const date = d => new Date(d+'T12:00:00').toLocaleDateString('en-GB',{day:'numeric',month:'short',year:'numeric'});
const venue = m => m.venue + (m.city && !m.venue.includes(m.city) ? ', '+m.city : '');
const stage = m => m.stage || 'Match '+m.number;
const overs = balls => Math.floor(balls/6) + '.' + (balls%6);
const score = i => i ? i.runs + '/' + i.wickets : '—';
const ratio = (v,n) => n ? (v/n).toFixed(2) : '—';
const name = id => esc(names[id]);
const link = (url,text) => `<a class="link" href="#${url}">${text}${next}</a>`;
const badge = t => `<span class="club" style="--club:${colors[t]};color:${t==='CSK'?'#432e06':'white'}">${t}</span>`;
const selectOptions = (list,active) => list.map(([key,label]) =>
  `<option value="${esc(key)}" ${active===key?'selected':''}>${esc(label)}</option>`).join('');
const teamOptions = value => selectOptions(clubs.map(t=>[t,teams[year][t]]),value);
const has = (s,q) => String(s).toLowerCase().includes(q.trim().toLowerCase());
const gameText = m => [stage(m),venue(m),m.date,date(m.date),...m.teams,...m.teams.map(t=>teams[m.date.slice(0,4)][t])].join(' ');
const empty = msg => `<p class="empty">${msg}</p>`;
const opponent = (m,t) => m.teams.find(x=>x!==t);
const regular = m => m.innings.slice(0,2);

function seasonStats(list) {
  const rows = new Map();
  for (const m of list) {
    const get = (id,club) => {
      if (!rows.has(id)) rows.set(id, {id,club,runs:0,balls:0,fours:0,sixes:0,wickets:0,conceded:0,bowled:0,bat:0,bowl:0});
      return rows.get(id);
    };
    for (const i of regular(m)) {
      for (const [id,r,b,f,s] of i.bat) {
        const p = get(id,i.team);
        p.runs+=r; p.balls+=b; p.fours+=f; p.sixes+=s; p.bat++;
      }
      for (const [id,b,r,w] of i.bowl) {
        const p = get(id,opponent(m,i.team));
        p.wickets+=w; p.conceded+=r; p.bowled+=b; p.bowl++;
      }
    }
  }
  return [...rows.values()];
}

function changeYear(value) {
  year=value;
  $('#year').value=value;
  games=matches.filter(m=>m.date.startsWith(year));
  clubs=Object.keys(teams[year]).sort();
  featured=games[0];
  pair=[...featured.teams];
  roster=seasonStats(games);
  team=keyword=''; leagueOnly=false;
}
function showPage() {
  const hash=location.hash.slice(1);
  tab = Object.hasOwn(labels,hash) ? hash : 'overview';
  document.title=labels[tab]+' · '+year+' | IPL Command Centre';
  document.querySelectorAll('nav a').forEach(a=>{
    if (a.hash==='#'+tab) a.setAttribute('aria-current','page');
    else a.removeAttribute('aria-current');
  });
  $('#heading').textContent=labels[tab];
  $('#meta').textContent=`${games.length} matches   ·   ${clubs.length} teams   ·   ${new Set(games.map(m=>m.venue)).size} venues`;
  ({overview, matches:matchPage, players:playerPage, compare:comparePage})[tab]();
}

function scoreLines(m) {
  const order = [...regular(m).map(i=>i.team)];
  for(const t of m.teams) if(!order.includes(t)) order.push(t);
  return order.map(t=>{
    const i=regular(m).find(x=>x.team===t);
    return `<div class="side">${badge(t)}<span><b>${t}</b><small>${esc(teams[m.date.slice(0,4)][t])}</small></span>
        <strong>${score(i)}</strong><small>${i ? '('+overs(i.balls)+')':'DNB'}</small></div>`;
  }).join('');
}

function highlight() {
  const m=featured;
  return `<section class="feature ${m.stage==='Final'?'final':''}">
    <div class="feature-head"><strong>${m.stage==='Final'?trophy:''}${esc(stage(m))}</strong><span>${date(m.date)}</span>
    <div class="arrows"><button data-move="1" aria-label="Earlier match">${arrow}</button><button data-move="-1" aria-label="Later match">${arrow}</button></div></div>
    <div class="venue">${icon('M19 10c0 5-7 11-7 11S5 15 5 10a7 7 0 1 1 14 0M14 10a2 2 0 1 1-4 0 2 2 0 1 1 4 0',15)}${esc(venue(m))}</div>
    <div class="scores">${scoreLines(m)}</div>
    <div class="result">${esc(m.result)}</div>
    <button class="cta" data-match="${m.id}">View scorecard ${next}</button>
  </section>`;
}

function switcher() {
  return `<div class="switch">${['runs','wickets'].map(x=>`<button data-metric="${x}" aria-pressed="${metric===x}">${x==='runs'?'Runs':'Wickets'}</button>`).join('')}</div>`;
}
function ranked(filter='') {
  return roster.filter(p=>p[metric==='runs'?'bat':'bowl'] && (!filter || p.club===filter))
    .sort((a,b)=>b[metric]-a[metric] || names[a.id].localeCompare(names[b.id]));
}
function leaders() {
  const top=ranked().slice(0,5);
  return `<section class="panel leaders">
    <div class="panel-title"><h2>Season leaders</h2>${switcher()}</div>
    <div class="leader-list">${top.map((p,j)=>`<button data-player="${p.id}" class="leader">
      <span class="rank">${j+1}</span>${badge(p.club)}<span class="player">${name(p.id)}</span>
      <span class="bar"><i style="width:${p[metric]*100/top[0][metric]}%;background:${colors[p.club]}"></i></span>
      <strong>${p[metric]}</strong></button>`).join('')}</div>
    ${link('players','All players')}</section>`;
}

function formTable() {
  const league=games.filter(m=>!m.stage);
  const rows=clubs.map(t=>{
    const played=league.filter(m=>m.teams.includes(t));
    const form=played.map(m=>!m.winner?'N':m.winner===t?'W':'L');
    return {t, form, wins:form.filter(x=>x==='W').length, losses:form.filter(x=>x==='L').length};
  }).sort((a,b)=>b.wins-a.wins || a.losses-b.losses || a.t.localeCompare(b.t));
  return `<section class="panel form-panel">
    <div class="panel-title"><h2>League form</h2><button class="link" data-about>How it works</button></div>
    <div class="form-row cap"><span>Team</span><span>P</span><span>W</span><span>L</span><span>Last five</span></div>
    ${rows.map(r=>`<button class="form-row" data-club="${r.t}"><span>${badge(r.t)}<b>${r.t}</b></span>
      <span>${r.form.length}</span><b>${r.wins}</b><span>${r.losses}</span>
      <span class="form">${r.form.slice(0,5).reverse().map(s=>`<i class="${s}">${s}</i>`).join('')}</span></button>`).join('')}
  </section>`;
}

function matchRow(m) {
  return `<button class="match" data-match="${m.id}">
    <span class="when"><b>${esc(stage(m))}</b><small>${date(m.date)}</small></span>
    <span class="fixture">${scoreLines(m)}</span>
    <span class="margin"><b>${esc(m.result)}</b><small>${esc(venue(m))}</small></span>${arrow}</button>`;
}
function overview() {
  page.innerHTML=`<div class="grid">${highlight()}${leaders()}
    <div class="stack">${chartPanel(featured)}
    <section class="panel"><div class="panel-title"><h2>Recent results</h2>${link('matches','All matches')}</div>${games.slice(1,4).map(m=>matchRow(m)).join('')}</section></div>
    ${formTable()}</div>`;
}


// A partial last over gets its own slot and an exact legal-ball label in the readout.
function chartPanel(m,scope='page') {
  const list=regular(m);
  const count=Math.max(...list.map(i=>i.ends.length),1);
  const ceiling=Math.max(4,Math.ceil(Math.max(...list.map(i=>i.runs))/40)*10)*4;
  const inks=['#1673bd','#e16a28'];
  const px=n=>36+538*n/count, py=v=>168-152*v/ceiling;
  const tick=(x,y,v,anchor='middle')=>`<text x="${x}" y="${y}" text-anchor="${anchor}">${v}</text>`;
  const grid=Array.from({length:5},(_,j)=>{
    const val=ceiling*j/4;
    return `<path class="guide" d="M36 ${py(val)}H574"/>${tick(26,py(val)+4,val,'end')}`;
  }).join('');
  const step=Math.max(1,Math.ceil(count/10));
  const axis=Array.from({length:count+1},(_,n)=>n===count || n%step===0 && count-n>=step ? tick(px(n),190,n):'').join('');
  const curves=list.map((i,j)=>{
    const points=i.ends.map(([v],k)=>px(k+1)+' '+py(v)).join(' L');
    if(!points) return '';
    const line='M36 168 L'+points;
    return `<path d="${line}V168 H36Z" fill="url(#wash${scope}-${j})"/><path d="${line}" stroke="${inks[j]}" stroke-width="3" stroke-linejoin="round" fill="none"/>
      ${i.ends.map(([v,w],k)=>w>(i.ends[k-1]?.[1]||0)?`<circle cx="${px(k+1)}" cy="${py(v)}" r="4" stroke="${inks[j]}" fill="white" stroke-width="2.4"/>`:'').join('')}`;
  }).join('');
  return `<section class="panel chart" data-game="${m.id}">
    <div class="panel-title"><h2>Run progression</h2>
    <div class="legend">${list.map((i,j)=>`<b style="--ink:${inks[j]}">${i.team}</b>`).join('')}</div></div>
    <div class="muted">${esc(stage(m))} · ${m.teams.join(' vs ')} · Cumulative runs by over</div>
    <div class="plot">
      <svg viewBox="0 0 600 200" role="img" aria-label="Cumulative runs. Use the slider below to check individual overs.">
        <defs>${inks.map((ink,j)=>`<linearGradient id="wash${scope}-${j}" x2="0" y2="1"><stop stop-color="${ink}" stop-opacity=".14"/><stop offset="1" stop-color="${ink}" stop-opacity=".01"/></linearGradient>`).join('')}</defs>
        ${grid}${axis}${curves}
        <path class="cursor" d="M574 8V169"/>
      </svg>
      <input data-over type="range" min="1" max="${count}" value="${count}" aria-label="Inspect over">
    </div>
    <div class="chart-foot"><output>${overText(m,count)}</output><span>○ Wicket over</span></div>
  </section>`;
}
function overText(m,n) {
  const lines=regular(m).map(i=>{
    const end=i.ends[Math.min(n,i.ends.length)-1];
    return i.team+' '+(end ? end.join('/') : '—')+(n>=i.ends.length?' ('+overs(i.balls)+')':'');
  });
  return 'Over '+n+'   ·   '+lines.join('   ·   ');
}
function filters() {
  return `<div class="controls"><label class="find">${magnify}<input id="filter" type="search" placeholder="${tab==='players'?'Find a player':'Find a venue, team or match'}" aria-label="Filter results" value="${esc(keyword)}"></label>
    <select id="team" aria-label="Filter by team"><option value="">All teams</option>${teamOptions(team)}</select>
    ${tab==='players'?switcher():`<label class="check"><input id="league" type="checkbox" ${leagueOnly?'checked':''}> League only</label>`}
    <button data-export class="link">${icon('M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4')} CSV</button>
  </div>`;
}
function matchPage() {
  page.innerHTML=`<section class="panel">${filters()}<div id="results"></div></section>`;
  drawRows();
}
function playerPage() { matchPage(); }
function filtered() {
  if(tab==='matches') return games.filter(m=>(!team || m.teams.includes(team)) && (!leagueOnly || !m.stage) && has(gameText(m),keyword));
  return ranked(team).filter(p=>has(names[p.id]+' '+p.club,keyword));
}
function playerColumns() {
  return metric==='runs' ? ['Inns','Runs','Balls','4s','6s','SR'] : ['Inns','Wkts','Overs','Runs','Econ'];
}
function numbers(p) {
  return metric==='runs' ? [p.bat,p.runs,p.balls,p.fours,p.sixes,ratio(p.runs*100,p.balls)] :
    [p.bowl,p.wickets,overs(p.bowled),p.conceded,ratio(p.conceded*6,p.bowled)];
}
function drawRows() {
  const rows=filtered();
  const count=`<p class="muted">${rows.length} ${tab==='matches'?'matches':'players'} · ${year}</p>`;
  $('#results').innerHTML=count+(!rows.length ? empty('No results. Try another name or clear the team filter.') :
    tab==='matches'? rows.map(m=>matchRow(m)).join('') :
    `<div class="scroll"><table><thead><tr><th>Player</th>${playerColumns().map(x=>`<th>${x}</th>`).join('')}</tr></thead>
      <tbody>${rows.map((p,j)=>`<tr><td><button data-player="${p.id}"><span class="rank">${j+1}</span>${badge(p.club)}${name(p.id)}</button></td>${numbers(p).map((n,i)=>`<td>${i===1?'<b>'+n+'</b>':n}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`);
}
function exportFile() {
  const rows=filtered();
  const data=tab==='matches' ?
    [['Date','Stage','Team 1','Score 1','Team 2','Score 2','Result','Venue','Player of match'],
      ...rows.map(m=>[m.date,stage(m),m.innings[0].team,score(m.innings[0]),opponent(m,m.innings[0].team),score(m.innings[1]),m.result,venue(m),m.award])] :
    [['Player','Team',...playerColumns()],...rows.map(p=>[names[p.id],p.club,...numbers(p)])];
  const quote=x=>'"'+String(x).replace(/^[=+@-]/,"'$&").replaceAll('"','""')+'"';
  const csv=data.map(row=>row.map(quote).join(',')).join('\r\n');
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'}));
  a.download=`ipl-${year}-${tab}${tab==='players'?'-'+metric:''}.csv`;
  a.click();
  setTimeout(()=>URL.revokeObjectURL(a.href),1000);
}

// Follow renamed franchises when crossing seasons. Deccan and Delhi stay distinct.
const franchise = t => ({DD:'DC',KXIP:'PBKS'})[t] || t;
function comparePage() {
  const [a,b]=pair;
  const list=(across?matches:games).filter(m=>pair.every(t=>m.teams.map(franchise).includes(franchise(t))));
  const wins=t=>list.filter(m=>franchise(m.winner)===franchise(t)).length;
  const left=wins(a), right=wins(b);
  const captain=(t,k)=>`<div>${badge(t)}<select aria-label="Team ${k+1}" data-pair="${k}">${teamOptions(t)}</select></div>`;
  page.innerHTML=`<section class="panel">
    <div class="duel">${captain(a,0)}<span>vs</span>${captain(b,1)}</div>
    <div class="center"><div class="switch"><button data-scope="one" aria-pressed="${!across}">${year}</button><button data-scope="all" aria-pressed="${across}">All seasons</button></div></div>
    <div class="tally"><b>${left} wins</b><span>${list.length} matches · ${list.length-left-right} no result</span><b>${right} wins</b></div>
    <div class="split"><i style="background:${colors[a]};flex:${left}"></i><i style="flex:${list.length-left-right}"></i><i style="background:${colors[b]};flex:${right}"></i></div>
    ${list.length?list.map(m=>matchRow(m)).join(''):empty('No meetings in this selection. Try all seasons.')}
  </section>`;
}
function openPanel(title,html) {
  $('#dialog-title').textContent=title;
  detail.innerHTML=html;
  if(!modal.open) modal.showModal();
  modal.scrollTop=0;
  $('[data-close]').focus({preventScroll:true});
}
function matchDetail(m,index=0) {
  const i=m.innings[index];
  const table=(cols,lines)=>`<div class="scroll"><table><thead><tr>${cols.map(t=>`<th>${t}</th>`).join('')}</tr></thead><tbody>${lines.map(row=>`<tr>${row.map(x=>`<td>${x}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
  const extra=i.runs-i.bat.reduce((total,p)=>total+p[1],0);
  const yearOfMatch=m.date.slice(0,4);
  const player=id=>`<button class="link" data-player="${id}" data-season="${yearOfMatch}">${name(id)}</button>`;
  openPanel(m.teams.join(' vs ')+' · '+stage(m),`<p class="muted">${date(m.date)} · ${esc(venue(m))}</p>
    <div class="detail-score">${scoreLines(m)}<b>${esc(m.result)}</b></div>
    <p>${m.toss[0]} chose to ${m.toss[1]} first. ${m.award?'Player of the match · <b>'+esc(m.award)+'</b>':''}</p>
    ${m.target?`<p class="muted">Target · ${m.target.runs} runs in ${m.target.overs} overs</p>`:''}
    <div class="switch innings">${m.innings.map((x,j)=>`<button data-inning="${j}" data-id="${m.id}" aria-pressed="${j===index}">${x.team} ${j>1?'SO '+Math.floor(j/2):''} · ${score(x)}</button>`).join('')}</div>
    ${table(['Batting','R','B','4s','6s','SR'],i.bat.map(([id,r,b,f,s,out])=>[player(id)+'<small>'+esc(out||'not out')+'</small>','<b>'+r+'</b>',b,f,s,ratio(r*100,b)]))}
    <p class="summary">Extras ${extra} · ${score(i)} in ${overs(i.balls)} overs</p>
    ${table(['Bowling','Overs','R','W','Econ'],i.bowl.map(([id,b,r,w])=>[player(id),overs(b),r,'<b>'+w+'</b>',ratio(r*6,b)]))}
    ${chartPanel(m,'dialog')}`);
}
function playerDetail(id,y=year) {
  const list=matches.filter(m=>m.date.startsWith(y) && regular(m).some(i=>[...i.bat,...i.bowl].some(row=>row[0]===id)));
  const p=seasonStats(list).find(x=>x.id===id);
  if(!p) return openPanel(names[id],empty('No regulation innings recorded this season.'));
  openPanel(names[id]+' · '+y,`<div class="bio">${badge(p.club)} ${esc(teams[y][p.club])}</div>
    <div class="figures">${[['Runs',p.runs],['Strike rate',ratio(p.runs*100,p.balls)],['Sixes',p.sixes],['Wickets',p.wickets],['Economy',ratio(p.conceded*6,p.bowled)]].map(([k,v])=>`<div><small>${k}</small><b>${v}</b></div>`).join('')}</div>
    <h3>Innings log</h3><p class="muted">Batting · Bowling · Open a match for the full scorecard</p>
    ${list.map(m=>{
      const bat=regular(m).flatMap(i=>i.bat).find(r=>r[0]===id);
      const bowl=regular(m).flatMap(i=>i.bowl).find(r=>r[0]===id);
      return `<button class="log" data-match="${m.id}"><span>${m.teams.join(' vs ')}<small>${date(m.date)}</small></span>
        <b>${bat?bat[1]+(!bat[5]?'*':'')+' ('+bat[2]+')':'—'}</b><b>${bowl?bowl[3]+'/'+bowl[2]:'—'}</b>${arrow}</button>`;
    }).join('')}`);
}


function searchResults(q) {
  const players=roster.filter(p=>has(names[p.id],q)).slice(0,6);
  const results=games.filter(m=>has(gameText(m),q)).slice(0,5);
  const list=clubs.filter(t=>has(teams[year][t]+' '+t,q));
  $('#suggest').innerHTML=!q.trim()?empty('Search within the '+year+' season.'):
    (list.map(t=>`<button data-club="${t}">${badge(t)} ${esc(teams[year][t])}</button>`).join('')+
    players.map(p=>`<button data-player="${p.id}">${badge(p.club)} ${name(p.id)}</button>`).join('')+
    results.map(m=>`<button data-match="${m.id}">${m.teams.join(' vs ')} · ${esc(stage(m))} <small>${date(m.date)} · ${esc(venue(m))}</small></button>`).join('') || empty('No matches found. Try a surname or team code.'));
}
function navigate(hash,club='') {
  team=club; keyword=''; leagueOnly=false;
  if(modal.open) modal.close();
  if(location.hash==='#'+hash) showPage();
  else location.hash=hash;
  window.scrollTo(0,0);
}
function inspect(chart,n) {
  const game=matches.find(m=>m.id===chart.dataset.game);
  const max=Number(chart.querySelector('input').max);
  const text=overText(game,n);
  chart.querySelector('input').value=n;
  chart.querySelector('input').setAttribute('aria-valuetext',text);
  chart.querySelector('output').textContent=text;
  chart.querySelector('.cursor').setAttribute('d',`M${36+538*n/max} 8V169`);
}
document.addEventListener('pointermove',e=>{
  const plot=e.target.closest('.plot');
  if(!plot || e.pointerType==='touch' && !e.buttons) return;
  const rect=plot.getBoundingClientRect(), max=Number(plot.querySelector('input').max);
  const fraction=((e.clientX-rect.left)/rect.width*600-36)/538;
  inspect(plot.closest('.chart'),Math.max(1,Math.min(max,Math.round(fraction*max))));
});
document.addEventListener('input',({target:t})=>{
  if(t.id==='filter') { keyword=t.value; drawRows(); }
  if(t.id==='query') searchResults(t.value);
  if(t.matches('[data-over]')) inspect(t.closest('.chart'),Number(t.value));
});
document.addEventListener('change',({target:t})=>{
  if(t.id==='year') { changeYear(t.value); showPage(); }
  if(t.id==='team') { team=t.value; drawRows(); }
  if(t.id==='league') { leagueOnly=t.checked; drawRows(); }
  if(t.matches('[data-pair]')) {
    const k=Number(t.dataset.pair);
    if(t.value===pair[1-k]) pair.reverse();
    else pair[k]=t.value;
    comparePage();
    $('[data-pair="'+k+'"]').focus();
  }
});
document.addEventListener('click',e=>{
  const a=e.target.closest('a[href^="#"]');
  if(a && a.hash!=='#content' && !e.ctrlKey && !e.metaKey) {
    e.preventDefault(); navigate(a.hash.slice(1)); return;
  }
  if(e.target===modal) {
    const r=modal.getBoundingClientRect();
    if(e.clientX<r.left || e.clientX>r.right || e.clientY<r.top || e.clientY>r.bottom) modal.close();
  }
  const btn=e.target.closest('button');
  if(!btn) return;
  const d=btn.dataset;
  if(btn.id==='search') {
    openPanel('Search · '+year,`<label class="find">${magnify}<input id="query" aria-label="Search archive" placeholder="Player surname, team or venue" type="search"></label><div id="suggest"></div>`);
    searchResults(''); $('#query').focus();
  }
  if('close' in d) modal.close();
  if('move' in d) {
    featured=games[(games.indexOf(featured)+Number(d.move)+games.length)%games.length];
    $('.feature').outerHTML=highlight();
    $('.stack .chart').outerHTML=chartPanel(featured);
    $('[data-move="'+d.move+'"]').focus({preventScroll:true});
  }
  if(d.match) matchDetail(matches.find(m=>m.id===d.match));
  if(d.player) playerDetail(d.player,d.season||year);
  if(d.club) navigate('matches',d.club);
  if(d.inning) matchDetail(matches.find(m=>m.id===d.id),Number(d.inning));
  if(d.metric) {
    metric=d.metric;
    if(tab==='overview') $('.leaders').outerHTML=leaders();
    else playerPage();
    $('[data-metric="'+metric+'"]').focus({preventScroll:true});
  }
  if(d.scope) { across=d.scope==='all'; comparePage(); }
  if('export' in d) exportFile();
  if('about' in d) openPanel('About the numbers',`<div class="notes">
    <p>These ${matches.length.toLocaleString('en-IN')} scorecards cover ${years.at(-1)}–${years[0]}. The archive uses <a href="https://cricsheet.org/downloads/">Cricsheet</a> match data under the <a href="https://opendatacommons.org/licenses/by/1-0/">Open Data Commons Attribution License</a>.</p>
    <h3>League form</h3><p>Only recorded league games count. P means played, W won, L lost and N no result. Read the last five from left to right, newest on the right. Teams sort by wins, then fewer losses and team code. Official standings can differ because abandoned fixtures, points adjustments and net run rate are outside this calculation.</p>
    <h3>Scores and player figures</h3><p>18.4 overs means 18 overs and four legal deliveries. The graph shows the score at the end of each over, including a partial last over. Each ring marks an over with one or more wickets. Super Overs are separate in scorecards and excluded from leaderboards. Ties on runs or wickets sort by name.</p>
    <h3>Head to head</h3><p>All seasons combines Delhi Daredevils with Delhi Capitals and Kings XI Punjab with Punjab Kings. Bangalore and Bengaluru share RCB. The editable MySQL copy is loaded from the same source. Edits stay in MySQL.</p></div>`);
  if('setup' in d) openPanel('Database tools','<p>The editable Flask and MySQL dashboard runs locally. Follow the database setup in README.md, then run <code>python app.py</code> and open <a href="http://127.0.0.1:5000/database">the local dashboard</a>.</p><p>Editing database records has no effect on this match archive.</p>');
});
window.addEventListener('keydown',e=>{
  if(e.key==='/' && !modal.open && !e.target.matches('input,select,textarea') && !e.ctrlKey && !e.metaKey) {
    e.preventDefault(); $('#search').click();
  }
  if(e.key==='Enter' && e.target.id==='query') { e.preventDefault(); $('#suggest button')?.click(); }
});
window.addEventListener('hashchange',showPage);
if(location.protocol==='file:') $('#db').outerHTML='<button data-setup>Database tools ↗</button>';
$('#year').innerHTML=selectOptions(years.map(y=>[y,'Season '+y]),year);
changeYear(year);
showPage();
