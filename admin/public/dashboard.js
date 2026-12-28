import {esc, icon, icons, date, number, editLink, image, productName, exportCsv} from './shared.js';

const metrics = [
  ['activeUsers','Қолданушылар','users','blue'],
  ['opens','Қолданбаны ашу','smartphone','green'],
  ['views','Тауар қаралымы','eye','purple'],
  ['whatsapp','Өтінімдер','message-circle-more','orange'],
];
const eventNames={open:'Қолданба ашылды',view:'Тауар қаралды',designer:'Дизайн бөлімі ашылды',whatsapp:'WhatsApp ашылды'};
const eventIcons={open:'smartphone',view:'eye',designer:'pen-tool',whatsapp:'message-circle-more'};
const chartKeys = {activeUsers:'Белсенділер',opens:'Ашылу',views:'Қаралым',whatsapp:'Өтінім',designers:'Дизайн',newUsers:'Жаңа орнатулар'};

function sparkline(series, key) {
  const max=Math.max(...series,1);
  const points=series.map((n,i)=>[2+i*86/(series.length-1),31-n*27/max]);
  const path=points.map(([x,y],i)=>(i?'L':'M')+x+' '+y).join(' ');
  return `<svg class="spark" viewBox="0 0 92 36" aria-hidden="true">
    <defs><linearGradient id="s-${key}" x1="0" x2="0" y1="0" y2="1">
      <stop stop-color="currentColor" stop-opacity=".24"/><stop offset="1" stop-color="currentColor" stop-opacity="0"/>
    </linearGradient></defs>
    <path d="${path} V35 H2 Z" fill="url(#s-${key})"/>
    <path d="${path}" stroke="currentColor" stroke-width="2" fill="none" stroke-linejoin="round" stroke-linecap="round"/>
    <circle cx="88" cy="${points.at(-1)[1]}" r="3" fill="currentColor"/></svg>`;
}

function tiles({stats:s, days}) {
  const footers = [`+${number(s.newUsers)} жаңа орнату`,`${number(s.activeUsers)} белсенді құрылғы`,`${number(s.designers)} рет дизайн ашылды`,`${days} күнде WhatsApp арқылы`];
  return `<div class="kpis">${metrics.map(([key,title,ic,tone],i)=>`
    <a class="card kpi ${tone}" href="#${['users','analytics','analytics','inquiries'][i]}">
      <span class="kpi-label"><span class="tile-icon">${icon(ic,20)}</span>${title}</span>
      <span class="kpi-body"><strong>${number(i?s[key]:s.totalUsers)}</strong>${sparkline(s.daily.map(r=>r[key]),key)}</span>
      <span class="kpi-foot">${footers[i]}</span>
    </a>`).join('')}</div>`;
}

function chart(s,key) {
  const rows=s.daily;
  const step=Math.max(1,Math.ceil(Math.max(...rows.map(r=>r[key]))/4));
  const w=700,h=192,dx=w/rows.length;
  const coords=rows.map((r,i)=>[dx*(i+.5),h*(1-r[key]/(4*step))]);
  const line=coords.map(([x,y],i)=>(i?'L':'M')+x+' '+y).join(' ');
  const ticks=Array.from({length:7},(_,i)=>Math.round(i*(rows.length-1)/6));
  return `<div class="chart-readout"><strong>${number(s[key])}</strong><span>${chartKeys[key]} · ${rows.length} күн</span></div>
    <div class="plot">
      <div class="y-axis">${[4,3,2,1,0].map(n=>`<span>${number(n*step)}</span>`).join('')}</div>
      <div class="drawing">
        <svg width="100%" height="100%" viewBox="0 0 700 192" preserveAspectRatio="none" role="img" aria-label="${chartKeys[key]}, ${rows.length} күндегі өзгеріс">
          <defs><linearGradient id="curve" x1="0" y1="0" x2="0" y2="1">
            <stop stop-color="var(--accent)" stop-opacity=".2"/><stop offset="1" stop-color="var(--accent)" stop-opacity=".02"/>
          </linearGradient></defs>
          ${[0,1,2,3,4].map(n=>`<path d="M0 ${n*48} H700" stroke="var(--line)" stroke-dasharray="4 5"/>`).join('')}
          <path d="${line} V192 H${coords[0][0]} Z" fill="url(#curve)"/>
          <path d="${line}" stroke="var(--accent)" fill="none" stroke-width="2.5" stroke-linejoin="round" vector-effect="non-scaling-stroke"/>
        </svg>
        ${rows.map((r,i)=>{
          const [x,y]=coords[i];
          return `<span class="plot-col" style="left:${100*x/w}%;width:${100/rows.length}%;" tabindex="0" aria-label="${date(r.date)}, ${r[key]}">
            <i style="top:${100*y/h}%"></i><b class="tip" style="top:${100*y/h}%">${date(r.date)} · ${r[key]}</b>
            ${ticks.includes(i)?`<small class="${ticks.indexOf(i)%2?'minor':''}">${date(r.date)}</small>`:''}</span>`;
        }).join('')}
      </div>
    </div>`;
}

function showcase(config) {
  const products=config.products.filter(p=>p.visible);
  const data=[
    ['catalog','Ленталар мен жиынтықтар',products.filter(p=>p.category<4).length],
    ['accessories','Аксессуарлар',products.filter(p=>p.category>=4).length],
    ['promos','Акциялар',config.promos.filter(p=>p.visible).length]
  ];
  return `<section class="card showcase">
    <svg viewBox="0 0 280 210" class="ribbon-art" aria-hidden="true">${Array.from({length:25},(_,i)=>
    `<path d="M ${10+i*2} -30 Q ${300-i*3} ${60+i*3} 120 100 T ${310-i} ${130+i*2}" fill="none" stroke="white" stroke-width=".95"/>`).join('')}</svg>
    <div class="card-title"><h2>Каталог</h2><a class="arrow" aria-label="Каталогты ашу" href="#catalog">${icon('arrow-up-right',19)}</a></div>
    <strong>${products.length}</strong><span>Жарияланған тауар</span>
    <div class="showcase-links">${data.map(([url,label,count])=>`<a href="#${url}">${label}<b>${count}</b>${icon('chevron-right',16)}</a>`).join('')}</div>
  </section>`;
}

function popular({config,stats}) {
  const rows=stats.popular.filter(r=>r.views>0).slice(0,6);
  return `<section class="card"><div class="card-title"><h2>Танымал тауарлар</h2><a href="#catalog" class="arrow" aria-label="Барлық ленталар">${icon('arrow-up-right')}</a></div>
   ${rows.length?rows.map(r=>{
     const p=config.products.find(p=>p.id===r.itemId);
     const row=`<span class="thumb">${p?`<img src="${esc(image(p.image))}" alt="">`:icon('package')}</span>
        <div><b>${esc(productName(config.products,r.itemId))}</b>
        <small>${number(r.whatsapp)} өтінім</small></div>
        <span class="count">${icon('eye',15)} ${number(r.views)}</span>`;
     return p?`<a class="activity" href="${editLink(p)}">${row}</a>`:`<div class="activity">${row}</div>`;
   }).join(''):'<p class="empty">Тауар қаралған кезде осы жерде көрсетіледі.</p>'}
   </section>`;
}

function recent({config,stats}) {
  return `<section class="card"><div class="card-title"><h2>Соңғы әрекеттер</h2>
    <a class="arrow" href="#users" aria-label="Қолданушыларды ашу">${icon('arrow-up-right')}</a></div>
    ${stats.recent.slice(0,6).map(event=>`<div class="activity">
      <span class="tile-icon blue">${icon(eventIcons[event.type])}</span>
      <div><b>${eventNames[event.type]}</b><small>${esc(event.itemId?productName(config.products,event.itemId):'ID '+event.userId)}</small></div>
      <time>${date(event.at,true)}</time></div>`).join('')||'<p class="empty">Әзірге әрекет тіркелмеді.</p>'}
    </section>`;
}

function breakdown(stats) {
  const fields=['newUsers','activeUsers','opens','views','designers','whatsapp'];
  return `<section class="card"><div class="card-title"><h2>Күн бойынша есеп</h2></div>
    <div class="table-scroll"><table><thead><tr><th>Күні</th>${fields.map(k=>`<th>${chartKeys[k]}</th>`).join('')}</tr></thead>
    <tbody>${[...stats.daily].reverse().map(row=>`<tr><td>${date(row.date)}</td>${fields.map(k=>`<td>${number(row[k])}</td>`).join('')}</tr>`).join('')}</tbody></table></div></section>`;
}

export function mountDashboard(root,page,ui) {
  const {stats,config,download}=ui;
  const overview=page==='overview';
  const series=overview ? ['activeUsers','views','whatsapp'] : Object.keys(chartKeys);
  root.innerHTML = `${tiles(ui)}
    <div class="dash-row ${overview?'':'wide'}">
      <section class="card graph"><div class="card-title"><h2>Күнделікті белсенділік</h2>
      <div class="switch small">${series.map(k=>`<button data-series="${k}">${chartKeys[k]}</button>`).join('')}</div></div>
      <div id="chart"></div></section>${overview?showcase(config):''}
    </div>
    ${overview?`<div class="dash-row even">${recent(ui)}${popular(ui)}</div>`:breakdown(stats)}
    <div class="footnote">${icon('info',16)} Қолданушы саны бірегей орнатулар бойынша есептеледі. Өтінімдер WhatsApp ашылғанда тіркеледі.</div>`;
  function display(key){
    for(const b of root.querySelectorAll('[data-series]')) b.setAttribute('aria-pressed',String(b.dataset.series===key));
    root.querySelector('#chart').innerHTML=chart(stats,key);
  }
  root.querySelectorAll('[data-series]').forEach(b=>b.onclick=()=>display(b.dataset.series));
  display(series.includes(ui.series) ? ui.series : overview?'activeUsers':'opens');
  if(download) download.onclick=()=>exportCsv('GO-LENTA-'+ui.days,[
    ['Күні',...series.map(k=>chartKeys[k])],
    ...stats.daily.map(r=>[r.date,...series.map(k=>r[k])])
  ]);
  icons();
}
