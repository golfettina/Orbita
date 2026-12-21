const appFiles=new Map(),extras=new Set(),opened=new Set(),residueSet=new Set()
const protectedPaths=new Set(JSON.parse(localStorage.getItem('protectedPaths')||'[]'))
const categories=[
 ['Cache e log delle app','Dati temporanei di app, browser e servizi cloud. Chiudi le app prima di procedere.'],
 ['Strumenti per sviluppatori','Cache di Xcode, Swift e altri strumenti. La prossima compilazione potrebbe richiedere più tempo.'],
 ['Strumenti IA','Cache locali di assistenti e strumenti di intelligenza artificiale.'],
 ['Possibili residui di app','Cache e log senza un’app associata. Verifica i percorsi prima di selezionarli.'],
 ['Dati di sistema','Cache e registri dei servizi Apple nella Libreria utente.'],
 ['Installer','Pacchetti e immagini disco nella cartella Download.']
]
function groupOf(r){
 if(r.group==='Installer')return 5
 if(/codex|openai|chatgpt|ollama|claude|anthropic/i.test(r.name))return 2
 if(/xcode|swift|homebrew|git|npm|yarn|vscode|jetbrains|pip|gradle|cocoapods|docker/i.test(r.name))return 1
 if(r.unmatched)return 3
 if(/^com\.apple|^apple/i.test(r.name))return 4
 return 0
}
function locked(r){return r.running||protectedPaths.has(r.path)}
function include(r){return !locked(r)&&[0,1,2].includes(groupOf(r))}
function indexed(rows){return rows.map((r,i)=>({...r,i}))}
function amount(rows,set){return total(rows.filter((r,i)=>set.has(i)))}
function cleanup(){
 document.body.classList.add('review')
 main.innerHTML=`<div class="title"><div><h1>${installerOnly?'Installer':aiOnly?'Strumenti IA':'Pronto per la pulizia'}</h1><p id="estimate"></p></div>
 <div class="actions">${aiOnly||installerOnly?btn('Tutte le categorie',"lastAIScope=false;page('clean');list('quick')",'text'):''}${searchBox('cleanRows()')}${round('copy','Copia percorsi selezionati',"mac('summary','quick',[...cleanSet()])")}${round('refresh','Ripeti la scansione',"list('quick',true)")}${round('close','Chiudi i risultati',"hero('clean')")}</div></div><section class="results"></section><div id="bottom"></div>`
 cleanRows()
}
function cleanRows(){
 const panel=$('.results'),y=panel.scrollTop
 visible=indexed(cache.quick).filter(r=>installerOnly?groupOf(r)===5:!aiOnly||groupOf(r)===2).filter(r=>[friendly(r),r.path,categories[groupOf(r)][0]].join(' ').toLowerCase().includes(query))
 groups=categories.map((_,g)=>visible.filter(r=>groupOf(r)===g))
 panel.innerHTML=groups.map((rows,g)=>{
  if(!rows.length)return ''
  const [name,desc]=categories[g],open=expanded.has(g)||!!query,selectable=rows.filter(r=>!locked(r)),chosen=rows.filter(r=>cleanSet().has(r.i))
  return `<section class="group" data-group="${g}"><div class="summary">${check(g,name,chosen.length>0&&chosen.length===selectable.length,'selectGroup',!selectable.length)}<button onclick="toggleGroup(${g})" aria-expanded="${open}"><span class="copy">${name}<small>${desc}</small></span><span class="groupSize">${fmt(total(chosen))} / ${fmt(total(rows))}</span>${icon('arrow')}</button></div>${open?rows.map(cleanRow).join(''):''}</section>`
 }).join('')||'<div class="empty">Nessun elemento trovato</div>'
 if(!query&&!aiOnly&&!installerOnly)panel.insertAdjacentHTML('beforeend',`<section class="group"><div class="summary">${icon('info')}<button onclick="mac('settings','storage')"><span class="copy">Da gestire separatamente<small>Gestisci documenti, backup e spazio iCloud nelle Impostazioni di Sistema.</small></span>↗</button></div></section>`)
 document.querySelectorAll('[data-group]').forEach(el=>{
  const rows=groups[el.dataset.group].filter(r=>!locked(r))
  el.querySelector('input').indeterminate=rows.some(r=>cleanSet().has(r.i))&&rows.some(r=>!cleanSet().has(r.i))
 })
 panel.scrollTop=y;cleanBottom()
}
function cleanRow(r){
 const name=friendly(r),safe=protectedPaths.has(r.path),set=current==='apps'?residueSet:cleanSet()
 return `<div class="item ${set.has(r.i)?'picked':''}"><label>${r.running?icon('lock'):check(r.i,name,set.has(r.i),'selectRow',safe)}<span title="${esc(r.path)}">${esc(name)} <em>${r.running?'In uso':safe?'Protetto':''}</em><small>${esc(shortPath(r.path))}</small></span><b>${fmt(r.bytes)}</b></label>${round('shield',safe?'Rimuovi protezione':'Proteggi dalla selezione','protect('+r.i+')')}${round('folder','Mostra nel Finder',"mac('reveal','quick',["+r.i+"])")}</div>`
}
function protect(i){
 const path=cache.quick[i].path
 protectedPaths.has(path)?protectedPaths.delete(path):protectedPaths.add(path)
 localStorage.setItem('protectedPaths',JSON.stringify([...protectedPaths]))
 cleanChosen.delete(i);aiChosen.delete(i);installerChosen.delete(i);residueSet.delete(i)
 current==='apps'?appRows():cleanRows()
}
function selectRow(i,on){
 const set=current==='apps'?residueSet:cleanSet()
 if(on&&!locked(cache.quick[i]))set.add(i);else set.delete(i)
 if(current==='apps')appRows();else cleanRows()
}
function selectGroup(g,on){for(const r of groups[g])if(!locked(r))on?cleanSet().add(r.i):cleanSet().delete(r.i);cleanRows()}
function toggleGroup(g){
 const before=$('[data-group="'+g+'"]'),h=before.offsetHeight
 if(query){query='';$('input[type=search]').value='';expanded.delete(g)}
 else expanded.has(g)?expanded.delete(g):expanded.add(g)
 cleanRows()
 const after=$('[data-group="'+g+'"]')
 if(after&&!matchMedia('(prefers-reduced-motion: reduce)').matches)after.animate([{height:h+'px'},{height:after.offsetHeight+'px'}],{duration:190,easing:'ease-out'})
}
function bulk(mode){
 const set=current==='apps'?residueSet:cleanSet()
 if(mode==='none'||mode==='safe')set.clear()
 if(mode!=='none')for(const r of visible)if(!locked(r)&&(mode!=='safe'||include(r)))set.add(r.i)
 current==='apps'?appRows():cleanRows()
}
function cleanBottom(){
 const residue=current==='apps',set=residue?residueSet:cleanSet(),bytes=amount(cache.quick,set)
 if(!residue)$('#estimate').textContent=fmt(total(aiOnly||installerOnly?visible:cache.quick))+' esaminati · '+fmt(bytes)+' selezionati'+(stats.free?' · '+fmt(stats.free)+' liberi sul disco':'')
 $('#bottom').innerHTML=`<div>${set.size} selezionati ${btn(query?'Risultati':'Tutti',"bulk('all')",'text')}${btn('Nessuno',"bulk('none')",'text')}${residue||installerOnly?'':btn('Consigliati',"bulk('safe')",'text')}</div><button class="primary" ${set.size?'':'disabled'} onclick="mac('trash','quick',[...${residue?'residueSet':'cleanSet()'}])">Sposta ${fmt(bytes)} nel Cestino</button>`
}

function lastUse(time){
 const days=Math.max(0,Math.floor((Date.now()/1000-time)/86400))
 if(!days)return 'oggi'
 const [n,unit]=days>=365?[Math.floor(days/365),'anno']:days>=30?[Math.floor(days/30),'mese']:[days,'giorno']
 return new Intl.RelativeTimeFormat('it').format(-n,{'anno':'year','mese':'month','giorno':'day'}[unit])
}
let ascending=true
function appSwitch(tab){
 transition()
 query='';appTab=tab
 if(tab==='residue'){residueSet.clear();list('quick');return}
 if(tab==='login')mac('login')
 if(!cache.apps){list('apps');return}
 applications(tab)
}
function applications(tab=appTab){
 appTab=tab;view=tab==='residue'?'quick':'apps';main.className='apps'
 const tabs=Object.entries({all:'Disinstalla',updates:'Aggiornamenti',login:'Avvio',residue:'Residui'}).map(([id,t])=>btn(t,"appSwitch('"+id+"')",tab===id?'active':'')).join('')
 const sorts=Object.entries({name:'Nome',bytes:'Dimensione app',used:'Ultimo uso',added:'Aggiunta'}).map(([id,t])=>btn(t+(order===id?(ascending?' ↑':' ↓'):''),"sortApps('"+id+"')",order===id?'current':'')).join('')
 main.innerHTML=`<div class="appbar"><div class="switches">${tabs}</div>${round('refresh','Aggiorna',"reloadApps()")}<div class="sorts">${tab==='all'?sorts:''}</div>${searchBox('appRows()')}</div><div class="subline"></div><section class="results"></section><div id="bottom"></div>`
 appRows()
}
function reloadApps(){if(appTab==='login'){mac('login');return}if(appTab==='residue')residueSet.clear();list(view,true)}
function sortApps(k){ascending=k===order?!ascending:k==='name';order=k;applications()}
function appRows(){
 const panel=$('.results'),y=panel.scrollTop,tab=appTab,sub=$('.subline'),bar=$('#bottom')
 const matches=r=>(r.name+' '+r.path).toLowerCase().includes(query)
 if(tab==='residue'){
  visible=indexed(cache.quick).filter(r=>r.group!=='Installer'&&r.unmatched&&matches(r))
  sub.textContent='Possibili residui · Verifica i percorsi prima di rimuoverli.'
  panel.innerHTML=visible.map(cleanRow).join('');cleanBottom()
 }else if(tab==='login'){
  sub.textContent='Agenti di avvio locali · La presenza del file non indica se il servizio è attivo.'
  panel.innerHTML=indexed(cache.login||[]).filter(matches).map(r=>`<div class="item"><span class="copy">${esc(r.name)}<small>${esc(shortPath(r.path))}</small></span>${round('folder','Finder',"mac('reveal','login',["+r.i+"])")}</div>`).join('')
  bar.innerHTML='<small>Controlla tutti gli elementi di login e i servizi in background.</small>'+btn('Gestisci avvio ↗',"mac('settings','startup')")
 }else{
  const rows=indexed(cache.apps).filter(matches).filter(r=>tab!=='updates'||r.store)
  rows.sort((a,b)=>{if(order==='used'&&(!a.used||!b.used))return a.used?-1:b.used?1:a.name.localeCompare(b.name);return (ascending?1:-1)*(order==='name'?a.name.localeCompare(b.name):a[order]-b[order])})
  sub.innerHTML='<span>'+(tab==='updates'?'App del Mac App Store':'App installate')+'　'+rows.length+'</span><span>'+fmt(total(rows))+'</span>'
  panel.innerHTML=rows.map(r=>appRow(r,tab==='updates')).join('')
  if(tab==='updates')bar.innerHTML='<small>Versioni installate. Verifica gli aggiornamenti nel Mac App Store.</small>'+btn('Verifica aggiornamenti ↗',"mac('store')")
  else appBottom()
 }
 if(!panel.innerHTML)panel.innerHTML='<div class="empty">Nessun elemento trovato</div>'
 panel.scrollTop=y
}
function chosenExtras(i){return (appFiles.get(i)||[]).filter((_,j)=>extras.has(i+':'+j))}
function appRow(r,readonly){
 const i=r.i,selected=appsChosen.has(i),open=opened.has(i),size=total(chosenExtras(i))
 const details=[r.version,fmt(r.bytes),r.running?'In uso':r.used?'Attività '+lastUse(r.used):'Uso non rilevato',order==='added'&&r.added?'Aggiunta '+new Date(r.added*1000).toLocaleDateString('it-IT'):''].filter(Boolean).join('  ·  ')
 return `<section id="app-${i}" class="application ${selected?'picked':''}"><div class="appRow"><button class="appName" onclick="${readonly?"mac('reveal','apps',["+i+"])":"toggleApp("+i+")"}"><img src="data:image/png;base64,${r.icon}"><span class="copy">${esc(r.name.slice(0,-4))}<small>${esc(details)}</small></span></button>${selected&&!readonly?btn('Rimuovi '+fmt(r.bytes)+(size?' · +'+fmt(size):''),'appDetails('+i+')','detailSize'):''}${readonly?'':round('arrow',open?'Chiudi dettagli':'File associati','appDetails('+i+')')+check(i,r.name,selected,'chooseApp',r.running)}</div>${open&&!readonly?fileList(r):''}</section>`
}
function toggleApp(i){if(cache.apps[i].running)appDetails(i);else chooseApp(i,!appsChosen.has(i))}
function chooseApp(i,on){
 if(on){appsChosen.add(i);opened.add(i);if(!appFiles.has(i))mac('related','apps',[i])}
 else{appsChosen.delete(i);opened.delete(i);for(const token of extras)if(token.startsWith(i+':'))extras.delete(token)}
 appRows()
}
function appDetails(i){
 const el=$('#app-'+i),h=el.offsetHeight
 if(opened.has(i))opened.delete(i);else{opened.add(i);if(!appFiles.has(i))mac('related','apps',[i])}
 appRows()
 const row=$('#app-'+i)
 if(!matchMedia('(prefers-reduced-motion: reduce)').matches)row.animate([{height:h+'px',overflow:'hidden'},{height:row.offsetHeight+'px',overflow:'hidden'}],{duration:180,easing:'ease-out'})
}
function fileList(r){
 const i=r.i,items=appFiles.get(i)
 const part=(name,path,bytes,box,fn)=>`<div class="part">${box}<b>${esc(name)}</b><code title="${esc(path)}">${esc(shortPath(path))}</code><span>${bytes}</span>${round('folder','Finder',fn)}</div>`
 let html='<div class="parts"><b>'+(r.running?'Chiudi l’app e aggiorna per disinstallarla':'Da rimuovere')+'</b>'+part('Pacchetto',r.path,fmt(r.bytes),check(i,r.name,appsChosen.has(i),'chooseApp',r.running),"mac('reveal','apps',["+i+"])")
 if(accessInfo.allowed===false)return html+'<small>Per vedere i dati associati, abilita Accesso completo al disco.</small>'+btn('Gestisci accesso','diskIntro()','text')+'</div>'
 if(!items)return html+'<small>Ricerca dei file associati…</small></div>'
 for(const sensitive of [false,true]){
  const files=items.map((v,j)=>({...v,j})).filter(v=>v.sensitive===sensitive)
  if(!files.length)continue
  const eligible=files.filter(f=>f.accessible&&!r.running)
  const all=eligible.every(f=>extras.has(i+':'+f.j))
  html+='<div class="fileHeader">'+(sensitive?'Da verificare · possibili dati personali':'Cache e log opzionali')+'<span>'+fmt(total(eligible))+'</span>'+(eligible.length?btn(all?'Deseleziona tutto':'Seleziona tutto','selectFiles('+i+','+sensitive+','+!all+')','text'):'')+'</div>'
  for(const f of files)html+=part(f.label,f.path,f.accessible?fmt(f.bytes):'Accesso limitato',check(f.j,f.label,extras.has(i+':'+f.j),'extraChoice.bind(null,'+i+')',!f.accessible||r.running),"mac('reveal','extra-"+i+"',["+f.j+"])")
 }
 return html+(items.length?'':'<small>Nessun altro percorso associato rilevato.</small>')+'</div>'
}
function selectFiles(i,sensitive,on){
 if(cache.apps[i].running)return
 if(on)appsChosen.add(i)
 appFiles.get(i).forEach((f,j)=>{
  if(f.accessible&&f.sensitive===sensitive)on?extras.add(i+':'+j):extras.delete(i+':'+j)
 })
 appRows()
}
function extraChoice(i,j,on){const token=i+':'+j;if(on){appsChosen.add(i);extras.add(token)}else extras.delete(token);appRows()}
function appBottom(){
 const ids=[...appsChosen],sum=ids.reduce((n,i)=>n+cache.apps[i].bytes+total(chosenExtras(i)),0)
 const first=cache.apps[ids[0]]
 $('#bottom').innerHTML=first?`<div><img width="28" src="data:image/png;base64,${first.icon}">${ids.length===1?esc(first.name.slice(0,-4)):ids.length+' app'} · ${fmt(sum)}</div><div>${btn('Annulla selezione','clearApps()','text')}${btn('Disinstalla '+ids.length,'removeApps()')}</div>`:''

}
function clearApps(){appsChosen.clear();extras.clear();opened.clear();appRows()}
function removeApps(){window.webkit.messageHandlers.mac.postMessage({op:'trash',key:'apps',ids:[...appsChosen],extras:[...extras].map(t=>t.split(':').map(Number))})}

const tips={'Library':'Impostazioni, cache e dati delle app','Application Support':'Dati delle app e contenuti personali','Applications':'Applicazioni installate','Downloads':'File scaricati','Caches':'Dati temporanei delle app','Containers':'Dati isolati delle app','Pictures':'Foto e librerie multimediali','Developer':'Strumenti e dati di sviluppo','Documents':'Documenti personali'}
let diskPicked=new Set(),selecting=false,diskAnchor=null,diskVisible=[]
let diskTooltip=null,diskTooltipItem=null,diskTooltipFrame=0,diskTooltipPoint=null,diskLinked=null
function diskView(){
 clearDiskHover()
 query=''
 diskPicked.clear();selecting=false;diskAnchor=null
 const path=['Mac',...locationParts].map((p,i)=>btn(esc(p),'goDisk('+(-10-i)+')','crumb')).join(icon('arrow'))
 main.innerHTML=`<section class="sidebar"><div class="inspectorGlyph" aria-hidden="true">${icon('disk')}</div><b id="diskCount"></b><div class="modes">${btn('Cartella',"diskMode='all';drawDisk()",'')}${btn('File grandi',"diskMode='files';drawDisk()",'')}</div><div class="legend" onpointermove="moveDiskTooltip(event)" onpointerleave="clearDiskHover()" onscroll="clearDiskHover()"></div><small>⇧ Intervallo · ⌘ Elementi singoli</small></section>
 <div class="map"><div class="mapHead"><div class="diskHistoryNav"><button id="diskBack" type="button" disabled title="Cartella precedente" aria-label="Cartella precedente" onclick="moveOrbitaHistory(-1)">${icon('back')}</button><button id="diskForward" type="button" disabled title="Cartella successiva" aria-label="Cartella successiva" onclick="moveOrbitaHistory(1)">${icon('arrow')}</button></div><div class="crumbs">${path}</div><span id="diskHint"></span><span id="diskPickCount" aria-live="polite" hidden></span><button id="binPick" hidden onclick="trashDiskSelection()">Sposta nel Cestino…</button><button id="pick" aria-pressed="false" onclick="pickMode()">Seleziona</button>${round('find','Cerca','diskSearch()')}${round('refresh','Aggiorna',"goDisk(-3)")}</div><div class="tree" onpointermove="moveDiskTooltip(event)" onpointerleave="clearDiskHover()"></div></div>`
 rememberOrbitaPage()
 drawDisk()
}
function diskSearch(){
 const modes=$('.modes')
 if($('.sidebar input')){$('.sidebar input').remove();query='';drawDisk();return}
 modes.insertAdjacentHTML('afterend',searchBox('drawDisk()'));$('.sidebar input').focus()
}
function diskPickUI(){
 const active=selecting||diskPicked.size>0
 main.classList.toggle('diskPicking',active)
 const count=$('#diskPickCount'),trash=$('#binPick'),pick=$('#pick')
 if(!count||!trash||!pick)return
 count.hidden=trash.hidden=diskPicked.size===0
 count.textContent=diskPicked.size===1?'1 selezionato':diskPicked.size?diskPicked.size+' selezionati':''
 pick.textContent=active?'Annulla':'Seleziona'
 pick.setAttribute('aria-pressed',String(active))
 for(const el of main.querySelectorAll('[data-file]')){
  const picked=diskPicked.has(Number(el.dataset.file))
  el.classList.toggle('picked',picked)
  if(active)el.setAttribute('aria-pressed',String(picked))
  else el.removeAttribute('aria-pressed')
 }
}
function clearDiskSelection(){
 selecting=false;diskAnchor=null;diskPicked.clear();diskPickUI()
}
function pickMode(){
 if(selecting||diskPicked.size){clearDiskSelection();return}
 selecting=true;diskPickUI()
}
function diskContextPick(i){
 if(pending.has('disk')||!cache.disk?.[i])return
 if(cache.disk[i].restriction)return notify(cache.disk[i].restriction)
 selecting=true;toggleDiskPick(i)
}
function toggleDiskPick(i,range=false,additive=false){
 const r=cache.disk?.[i]
 if(!r||pending.has('disk'))return
 if(r.restriction)return notify(r.restriction)
 if(range){
  const from=diskVisible.indexOf(diskAnchor),to=diskVisible.indexOf(i)
  if(from>=0&&to>=0){
   if(!additive)diskPicked.clear()
   for(const id of diskVisible.slice(Math.min(from,to),Math.max(from,to)+1))
    if(!cache.disk[id].restriction)diskPicked.add(id)
  }else{diskPicked.add(i);diskAnchor=i}
 }else{
  diskPicked.has(i)?diskPicked.delete(i):diskPicked.add(i)
  diskAnchor=i
 }
 diskPickUI()
}
function trashDiskSelection(){
 if(current!=='disk'||pending.has('disk')||!cache.disk)return
 const selected=[...diskPicked].filter(i=>cache.disk[i]&&!cache.disk[i].restriction)
 if(selected.length)mac('trash','disk',selected)
}
function goDisk(i){
 if(pending.has('disk'))return
 diskMode='all'
 clearDiskHover()
 if(i===-3||!cache.disk){list('disk',true,[i]);return}
 // The native index is ready; keep the chart visible until the next level arrives.
 closeMenu()
 pending.add('disk');syncDiskHistoryControls();mac('list','disk',[i])
}
function openDisk(i,e){
 const r=cache.disk?.[i]
 if(!r||pending.has('disk'))return
 if(selecting||e?.metaKey||e?.shiftKey){
  e?.preventDefault()
  toggleDiskPick(i,!!e?.shiftKey,!!e?.metaKey)
  return
 }
 diskAnchor=i
 if(r.dir)goDisk(i);else mac('reveal','disk',[i])
}
function diskHover(i){
 if(!cache.disk||diskLinked===i)return
 diskLinked=i
 main.querySelectorAll('.linked').forEach(el=>el.classList.remove('linked'))
 main.querySelectorAll('[data-file="'+i+'"]').forEach(el=>el.classList.add('linked'))
 const r=cache.disk[i]
 const hint=$('#diskHint')
 if(hint)hint.textContent=r?[r.name,tips[r.name]].filter(Boolean).join(' · '):''
}
function hideDiskTooltip(){
 if(diskTooltip)diskTooltip.hidden=true
 if(diskTooltipFrame)cancelAnimationFrame(diskTooltipFrame)
 diskTooltipFrame=0;diskTooltipPoint=null;diskTooltipItem=null
}
function clearDiskHover(){
 hideDiskTooltip()
 diskHover(null)
}
function placeDiskTooltip(){
 diskTooltipFrame=0
 if(!diskTooltipPoint||!diskTooltip||diskTooltip.hidden)return
 const {x,y}=diskTooltipPoint,w=diskTooltip.offsetWidth,h=diskTooltip.offsetHeight,pad=8,offset=14
 const left=Math.max(pad,Math.min(innerWidth-w-pad,x+offset+w+pad>innerWidth?x-w-offset:x+offset))
 const top=Math.max(pad,Math.min(innerHeight-h-pad,y+offset+h+pad>innerHeight?y-h-offset:y+offset))
 diskTooltip.style.transform='translate3d('+left+'px,'+top+'px,0)'
}
// Only show the pointer label when the item cannot display all its details.
function diskDetailsFit(tile){
 const map=tile.parentElement.classList.contains('tree')
 const name=tile.querySelector(map?':scope > strong':':scope > span')
 const size=tile.querySelector(map?':scope > span':':scope > span > small')
 if(!name||!size)return false
 const bounds=tile.getBoundingClientRect()
 return [name,size].every(label=>{
  const box=label.getBoundingClientRect()
  return box.width>0&&box.height>0&&label.scrollWidth<=label.clientWidth&&label.scrollHeight<=label.clientHeight&&
   box.left>=bounds.left-1&&box.right<=bounds.right+1&&box.top>=bounds.top-1&&box.bottom<=bounds.bottom+1
 })
}
function moveDiskTooltip(e){
 const tile=e.target.closest('button[data-file]'),i=tile?Number(tile.dataset.file):null
 const r=i===null?null:cache.disk?.[i]
 if(!r||pending.has('disk')||dialog.open||$('.popup')){clearDiskHover();return}
 const detailsFit=diskDetailsFit(tile)
 diskHover(i)
 if(detailsFit){hideDiskTooltip();return}
 if(!diskTooltip){
  diskTooltip=document.createElement('div')
  diskTooltip.className='diskTooltip';diskTooltip.hidden=true;diskTooltip.setAttribute('aria-hidden','true')
  diskTooltip.append(document.createElement('strong'),document.createElement('span'));document.body.append(diskTooltip)
 }
 if(diskTooltipItem!==i){
  diskTooltipItem=i
  diskTooltip.firstElementChild.textContent=r.name
  diskTooltip.lastElementChild.textContent=fmt(r.bytes)
 }
 diskTooltipPoint={x:e.clientX,y:e.clientY}
 if(diskTooltip.hidden){diskTooltip.hidden=false;placeDiskTooltip()}
 else if(!diskTooltipFrame)diskTooltipFrame=requestAnimationFrame(placeDiskTooltip)
}
function diskOptions(e,i){
 e.preventDefault()
 if(pending.has('disk'))return
 const r=cache.disk?.[i]
 if(!r)return
 hideDiskTooltip()
 const action=(glyph,text,op)=>btn(icon(glyph)+text,"mac('"+op+"','disk',["+i+"])",op==='trash'?'danger':'')
 const pickLabel=diskPicked.has(i)?'Deseleziona elemento':diskPicked.size?'Aggiungi alla selezione':'Seleziona elementi'
 const groupAction=diskPicked.has(i)&&diskPicked.size>1?
  btn(icon('trash')+'Sposta '+diskPicked.size+' elementi nel Cestino…','trashDiskSelection()','danger'):
  action('trash','Sposta nel Cestino…','trash')
 popup({getBoundingClientRect:()=>({left:e.clientX,right:e.clientX,bottom:e.clientY,top:e.clientY}),matches:()=>false},
  `<div class="contextName"><b>${esc(r.name)}</b><small>${fmt(r.bytes)} · ${r.dir?'Cartella':'File'}</small></div><hr>`+
  action('folder','Mostra nel Finder','reveal')+action('copy','Copia percorso','copy')+'<hr>'+
  (r.restriction?'<small class="restricted">'+esc(r.restriction)+'</small>':
   btn(icon('check')+pickLabel,'diskContextPick('+i+')','')+groupAction))
}
function attributes(r){return `data-file="${r.i}" class="${diskPicked.has(r.i)?'picked':''}" onmouseenter="diskHover(${r.i})" oncontextmenu="diskOptions(event,${r.i})" onclick="openDisk(${r.i},event)" aria-label="${esc(r.name)} · ${fmt(r.bytes)}"`}
function drawDisk(){
 if(!cache.disk)return
 const list=indexed(cache.disk).filter(r=>r.name.toLowerCase().includes(query)&&(diskMode!=='files'||(!r.dir&&r.bytes>=1e8)))
 const sum=total(list),legend=$('.legend'),y=legend.scrollTop
 clearDiskHover()
 diskVisible=list.map(r=>r.i)
 $('#diskCount').textContent=list.length+(list.length===1?' elemento · ':' elementi · ')+fmt(sum)
 document.querySelectorAll('.modes button').forEach((el,i)=>el.classList.toggle('on',i===(diskMode==='files'?1:0)))
 legend.innerHTML=list.map(r=>`<button ${attributes(r)}>${icon(r.dir?'folder':'box')}<span>${esc(r.name)}<small>${fmt(r.bytes)} · ${r.bytes<sum/100?'&lt;1':num(100*r.bytes/sum)}%</small></span>${r.dir?icon('arrow'):''}</button>`).join('')
 legend.scrollTop=y
 $('.tree').innerHTML=''
 if(!list.length){$('.tree').innerHTML='<div class="empty">'+(diskMode==='files'?'Nessun file da almeno 100 MB nel livello corrente.':'Nessun elemento accessibile.')+'</div>';diskPickUI();return}
 let split=list.findIndex((r,i)=>i>=10||i>=4&&r.bytes<sum*.012)
 if(split<0||split===list.length-1)split=list.length
 const tiles=list.slice(0,split)
 if(split<list.length)tiles.push({name:(list.length-split)+' elementi',bytes:total(list.slice(split)),rest:true})
 drawMap(tiles,0,0,0,100,100)
 diskPickUI()
}
function drawMap(rows,start,x,y,w,h){
 if(!rows.length)return
 if(rows.length===1){
  const r=rows[0],colors=['#956e5c','#ae793e','#b95f3c','#96583c','#8b6042','#77503a','#714636','#9b6b50','#906446','#76513a']
  const action=r.rest?'onclick="moreFiles()" title="Apri elenco"':attributes(r)
  $('.tree').insertAdjacentHTML('beforeend',`<button ${action} style="left:${x}%;top:${y}%;width:${w}%;height:${h}%;background:${r.rest?'#84756c':colors[start%10]}">${w>8&&h>8?'<strong>'+icon(r.rest?'more':r.dir?'folder':'box')+' '+esc(r.name)+'</strong><span>'+fmt(r.bytes)+'</span>':''}</button>`)
  return
 }
 const size=total(rows)
 let n=1
 while(n<rows.length-1&&total(rows.slice(0,n+1))<size*.58)n++
 const ratio=total(rows.slice(0,n))/size,a=rows.slice(0,n),b=rows.slice(n)
 if(w*1.35>h){drawMap(a,start,x,y,w*ratio,h);drawMap(b,start+n,x+w*ratio,y,w*(1-ratio),h)}
 else{drawMap(a,start,x,y,w,h*ratio);drawMap(b,start+n,x,y+h*ratio,w,h*(1-ratio))}
}
function moreFiles(){
 if(!$('.sidebar input'))diskSearch()
 $('.legend').scrollTo({top:$('.tree').children.length*52-52,behavior:'smooth'})
}
