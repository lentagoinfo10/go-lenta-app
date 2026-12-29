import {icon,icons,number,date} from './shared.js';

const measures = [
  ['opens','Ашылу','smartphone'],
  ['views','Қаралым','eye'],
  ['designers','Дизайн','pen-tool']
];
const repeat=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('');
const pct=(a,b)=>Math.round(100*a/Math.max(1,b));
const ticks=(n,value)=>repeat(n,i=>`<i class="${i<n*value/100?'lit':''}"></i>`);

function trend(rows,key){
  const top=Math.max(4,Math.ceil(Math.max(...rows.map(r=>r[key]))/4)*4);
  const step=600/(rows.length-1);
  const points=rows.map((r,i)=>[i*step,180*(1-r[key]/top)]);
  const path=points.map(([x,y],i)=>i?
    `C${x-step*.55} ${points[i-1][1]} ${x-step*.45} ${y} ${x} ${y}`:`M0 ${y}`).join(' ');
  return `<div class="pulse-axis">${repeat(5,i=>`<span>${top*(4-i)/4}</span>`)}</div>
    <div class="pulse-line">
      <svg viewBox="0 0 600 180" preserveAspectRatio="none" aria-hidden="true">
        <defs>
          <linearGradient id="mist" x2="0" y2="1"><stop stop-color="#9173ff" stop-opacity=".55"/><stop offset="1" stop-color="#9272ff" stop-opacity=".04"/></linearGradient>
          <pattern id="dots" width="17" height="16" patternUnits="userSpaceOnUse"><rect width="14" height="13" rx="3" fill="#8456ed" opacity=".10"/></pattern>
        </defs>
        ${repeat(5,i=>`<path d="M0 ${i*45}h600" stroke="currentColor" opacity=".08" stroke-dasharray="5 6"/>`)}
        <path d="${path} V180 H0 Z" fill="url(#mist)"/><path d="${path} V180 H0 Z" fill="url(#dots)"/>
        <path d="${path}" stroke="#8964ef" fill="none" stroke-width="3" vector-effect="non-scaling-stroke"/>
      </svg>
      ${points.map(([x,y],i)=>`<button class="point" aria-label="${date(rows[i].date)} · ${rows[i][key]}" style="left:${x/6}%;--y:${y/1.8}%;width:${95/rows.length}%">
        <b>${rows[i][key]}</b>${i%Math.ceil(rows.length/7)===0?`<small>${date(rows[i].date).split(' ')[0]}</small>`:''}
      </button>`).join('')}
    </div>`;
}

export function pulse(root,s,selected,fields){
  const peak=s.daily.reduce((a,b)=>a.opens>b.opens?a:b);
  const channels=[...measures.map(([key,label])=>[label,s[key]]),['Өтінім',s.whatsapp]];
  const total=channels.reduce((n,[,v])=>n+v,0);
  let offset=0;
  const comparison=s.views+s.designers;
  const ratio=pct(s.views,comparison);
  const names=fields;
  root.innerHTML=`<div class="pulse">
    ${measures.map(([key,label,ic])=>`<button class="pulse-box metric" data-series="${key}">
      <span>${icon(ic,17)} ${label} <i>${icon('arrow-up-right',15)}</i></span>
      <strong>${number(s[key])}</strong>
    </button>`).join('')}
    ${weekdayMap(s)}
    <section class="pulse-box trend"><div class="card-title"><h2></h2><select class="trend-select" aria-label="Көрсеткіш">${Object.entries(names).map(([key,name])=>`<option value="${key}">${name}</option>`).join("")}</select></div><div class="trend-plot"></div></section>
    <section class="pulse-box compare"><h2>Әрекеттер үлесі</h2>
      <div class="meters">${[ratio,comparison?100-ratio:0].map((v,i)=>`<div><strong>${v}%</strong><small>${i?'Дизайн':'Қаралым'}</small><div>${ticks(12,v)}</div></div>`).join('')}</div>
      <footer>${icon('info',16)} ${number(s.views)} қаралым · ${number(s.designers)} дизайн</footer></section>
    <section class="pulse-box insight"><h2>${icon('sparkles',17)} Ең жоғары көрсеткіш</h2><p>${s.opens?`${date(peak.date)} күні қолданба <b>${peak.opens}</b> рет ашылды`:"Осы кезеңде қолданба ашылған жоқ."}</p>
      <div>${ticks(10,pct(peak.opens,Math.ceil(peak.opens/100)*100))}</div></section>
    <section class="pulse-box mix"><h2>Әрекеттер</h2><div><div class="ring">
      <svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="40" fill="none" stroke="var(--line)" stroke-width="15"/>${channels.map(([,v],i)=>{
        if(!v) return "";
        const size=100*v/total;
        const arc=`<circle cx="50" cy="50" r="40" pathLength="100" fill="none" stroke="var(--c${i})" stroke-width="15" stroke-dasharray="${Math.max(size*.8,size-.65)} 100" stroke-dashoffset="-${offset}"/>`;
        offset+=size;return arc;
      }).join('')}</svg><b>${number(total)}</b></div>
      <div class="mix-list">${channels.map(([label,v],i)=>`<span style="--dot:var(--c${i})">${label}<i></i>${pct(v,total)}%</span>`).join('')}</div></div>
    </section>
    <section class="pulse-box gauge"><h2>Жаңа орнатулар</h2><div>
      <svg viewBox="0 0 220 116">${repeat(23,i=>`<rect x="105" y="4" width="10" height="33" rx="4" fill="${i<23*s.newUsers/Math.max(s.totalUsers,1)?'#9471fb':'#e8e5f0'}" transform="rotate(${-88+i*8} 110 110)"/>`)}</svg>
      <strong>${pct(s.newUsers,s.totalUsers)}%</strong></div><small>${number(s.newUsers)} / ${number(s.totalUsers)}</small></section>
    </div>`;
  const selector=root.querySelector('.trend-select');
  if(selector) selector.onchange=()=>show(selector.value);
  function show(key){
    if(selector) selector.value=key;
    root.querySelectorAll('[data-series]').forEach(b=>b.setAttribute('aria-pressed',String(key===b.dataset.series)));
    root.querySelector('.trend h2').textContent='Динамика'+' · '+s.daily.length+' күн';
    const plot=root.querySelector('.trend-plot');
    plot.innerHTML=trend(s.daily,key);
    const marks=plot.querySelectorAll('.point');
    const highlight=mark=>marks.forEach(b=>b.classList.toggle('peak',b===mark));
    marks.forEach(b=>b.onfocus=b.onpointerenter=b.onclick=()=>highlight(b));
    highlight(marks[Math.floor(marks.length/2)]);
  }
  root.querySelectorAll('[data-series]').forEach(b=>b.onclick=()=>show(b.dataset.series));
  show(Object.hasOwn(names,selected)?selected:'opens');
  icons();
}
function weekdayMap(s){
  const days=['Дс','Сс','Ср','Бс','Жм','Сб','Жс'];
  const fields={opens:'Ашылу',views:'Қаралым',designers:'Дизайн',whatsapp:'Өтінім',newUsers:'Орнату'};
  const cells=Object.entries(fields).map(([key,label])=>{
    const values=days.map(()=>0);
    for(const r of s.daily) values[(new Date(r.date).getUTCDay()+6)%7]+=r[key];
    const max=Math.max(1,...values);
    return `<span>${label}</span>${values.map((n,i)=>`<i title="${days[i]} · ${label} · ${n}" class="level${Math.ceil(4*n/max)}"></i>`).join('')}`;
  }).join('');
  return `<section class="pulse-box heat"><h2>Белсенділік картасы</h2>
    <div class="heat-key">Аз <i></i><i></i><i></i><i></i> Көп</div>
    <div class="heat-grid weekdays">${cells}<span></span>${days.map(d=>`<span>${d}</span>`).join('')}</div>
    <div class="time-key"><span><b>${number(s.activeUsers)}</b>Белсенділер</span><span><b>${number(s.whatsapp)}</b>Өтінімдер</span></div>
    <footer>${icon('calendar-days',16)} Әр жолда ең жоғары сан қою түспен белгіленген.</footer></section>`;
}
