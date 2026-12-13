// The panel stays outside main so opening it never replaces the current task.
const drawer=document.getElementById('activity')
let activityTab='history',journal=null,bin=null,activityFilter='all',activityQuery=''
const activityNames={disk:'Rimozione da Analizza',quick:'Pulizia del Mac',apps:'Disinstallazione',restore:'Ripristino',...tasks}
const when=t=>new Date(t*1000)
const localTime=t=>when(t).toLocaleTimeString('it-IT',{hour:'2-digit',minute:'2-digit'})
function dayName(t){
 if(!t)return 'Data non disponibile'
 const date=when(t),today=new Date(),yesterday=new Date()
 yesterday.setDate(today.getDate()-1)
 if(date.toDateString()===today.toDateString())return 'Oggi'
 if(date.toDateString()===yesterday.toDateString())return 'Ieri'
 return date.toLocaleDateString('it-IT',{day:'numeric',month:'long',year:'numeric'})
}
function activityPanel(tab){
 activityTab=tab;activityQuery='';activityFilter='all'
 drawer.innerHTML=`<div class="drawerHead"><div class="switches">${btn('Cronologia',"activityPanel('history')",tab==='history'?'active':'')}${btn('Cestino',"activityPanel('trash')",tab==='trash'?'active':'')}</div>${round('refresh','Aggiorna','reloadActivity()')}${round('close','Chiudi','drawer.close()')}</div>
 <div class="drawerSearch">${icon('find')}<input type="search" aria-label="Cerca nel pannello" placeholder="${tab==='history'?'Cerca attività o percorso':'Cerca nel Cestino'}" oninput="activityQuery=this.value.trim().toLowerCase();renderActivity()"></div>
 <div class="drawerFilters"></div><div class="drawerMessage" role="status"></div><div class="drawerList"></div><div class="drawerFoot"></div>`
 if(!drawer.open)drawer.showModal()
 reloadActivity()
}
function reloadActivity(){
 if(activityTab==='history')journal=null;else bin=null
 renderActivity();mac('activity',activityTab)
}
drawer.addEventListener('close',()=>{if(!drawer.open){drawer.replaceChildren();journal=null;bin=null}})
drawer.addEventListener('click',e=>{if(e.target===drawer&&e.clientX<drawer.getBoundingClientRect().left)drawer.close()})
drawer.addEventListener('keydown',e=>{if(e.metaKey&&e.key==='f'){e.preventDefault();drawer.querySelector('input').select()}})
function showActivityFilter(f){activityFilter=f;renderActivity()}
function drawerEmpty(symbol,title,caption){
 return `<div class="drawerEmpty"><div>${icon(symbol)}</div><h2>${title}</h2><p>${caption}</p></div>`
}
function byDay(rows,render){
 let day=''
 return rows.map(row=>{
  const next=dayName(row.time),label=next===day?'':'<h3>'+next+'</h3>'
  day=next;return label+render(row)
 }).join('')
}
function activityRows(){
 const parse=t=>Date.parse((t||'').replace(' ','T'))/1000||0
 const local=journal.local.map(e=>({...e,origin:'Orbita'}))
 const sessions=journal.sessions.map(s=>({kind:s.command.replace(/-dry-run$/,''),preview:s.command.endsWith('-dry-run'),time:parse(s.ended_at||s.started_at),origin:'Mole',failed:s.failed_tasks>0||s.actions?.failed>0,summary:s}))
 const files=journal.deletions.map(d=>({kind:'file',time:parse(d.timestamp),origin:'Mole',failed:/fail|error/i.test(d.status),note:d.path,mode:d.mode,status:d.status,bytes:d.size_kb==null?null:d.size_kb*1024}))
 return [...local,...sessions,...files].sort((a,b)=>b.time-a.time)
}
function historyLine(e){
 const s=e.summary,items=e.items||[],size=total(items)
 const title=activityNames[e.kind]||(e.kind==='file'?(e.note||'File').split('/').pop():e.kind)
 const symbol=({apps:'apps',restore:'history',file:'folder',quick:'trash',optimize:'cpu',purge:'folder',clean:'scan',slim:'apps',uninstall:'apps'})[e.kind]||'history'
 const sizeText=s?.size?.replace(/(\d)\.(\d)/,'$1,$2').replace(/(\d)([KMGT]?B)$/,'$1 $2')
 const meta=s?[e.preview?'Anteprima':'',s.items!=null?s.items+(s.items===1?' elemento':' elementi'):'',parseFloat(s.size)>0?sizeText:''].filter(Boolean).join(' · '):e.kind==='file'?[e.mode,e.status,e.bytes!=null?fmt(e.bytes):''].filter(Boolean).join(' · '):items.length?items.length+' nel Cestino'+(size?' · '+fmt(size):''):e.failed?'Operazione incompleta':'Completato'
 let detail=e.note?'<p>'+esc(shortPath(e.note))+'</p>':''
 if(e.preview)detail+='<p>Simulazione di Mole. Nessuna modifica applicata.</p>'
 if(s&&!e.preview)detail+='<p>'+[['Rimossi',s.actions?.removed],['Nel Cestino',s.actions?.trashed],['Saltati',s.actions?.skipped],['Errori',s.actions?.failed],['Operazioni',s.operation_count]].filter(x=>x[1]).map(x=>x[0]+' '+esc(x[1])).join(' · ')+'</p>'
 detail+=items.map(i=>'<div class="journalFile"><span>'+esc(shortPath(i.path))+'</span><b>'+fmt(i.bytes)+'</b></div>').join('')
 if(items.length)detail+=btn('Vai al Cestino',"activityPanel('trash')",'text')
 const row=`<div class="drawerRow"><i>${icon(symbol)}</i><div><b>${esc(title)}</b><small>${e.origin} · ${esc(meta)}</small></div>${e.failed?'<em>Verifica</em>':''}<time>${e.time?localTime(e.time):''}</time>${detail?icon('arrow'):''}</div>`
 return detail?'<details><summary>'+row+'</summary><div class="journalDetail">'+detail+'</div></details>':row
}
function binLine(r){
 const location=r.source?shortPath(r.source):'Cestino del Mac'
 return `<div class="drawerRow"><i>${icon(r.dir?'folder':'copy')}</i><div><b title="${esc(r.name)}">${esc(r.name)}</b><small title="${esc(location)}">${esc(location)}</small></div><time>${r.bytes==null?'':fmt(r.bytes)}</time>${r.source?btn('Ripristina',"mac('restore','bin',["+r.i+"])","secondary"):''}${round('folder','Mostra nel Finder',"mac('reveal','bin',["+r.i+"])")}</div>`
}
function renderActivity(){
 if(!drawer.open)return
 const trash=activityTab==='trash',panel=$('.drawerList'),foot=$('.drawerFoot'),filters=$('.drawerFilters')
 panel.scrollTop=0;$('.drawerMessage').textContent=''
 filters.innerHTML='';foot.innerHTML=''
 if(!(trash?bin:journal)){panel.innerHTML='<div class="drawerEmpty">Caricamento…</div>';return}
 const options=trash?{all:'Tutti',recover:'Ripristinabili'}:{all:'Tutto',local:'Orbita',mole:'Mole',files:'File'}
 filters.innerHTML=Object.entries(options).map(([id,t])=>btn(t,"showActivityFilter('"+id+"')",id===activityFilter?'on':'')).join('')
 if(trash){
  foot.innerHTML='<span>Cestino del disco interno</span>'+btn('Apri nel Finder ↗',"mac('openBin')",'secondary')
  if(bin.permission||bin.error){
   filters.innerHTML=''
   panel.innerHTML=drawerEmpty('lock',bin.permission?'Accesso al disco richiesto':'Cestino non disponibile',bin.permission?'Abilita Orbita per vedere gli elementi qui. Puoi anche aprire il Cestino nel Finder.':'Controlla i permessi o apri il Finder.')
   if(bin.permission)panel.querySelector('.drawerEmpty').insertAdjacentHTML('beforeend',btn('Apri Impostazioni',"mac('diskPermission')"))
   return
  }
  const rows=indexed(bin.rows).filter(r=>(activityFilter==='all'||r.source)&&(r.name+' '+(r.source||'')).toLowerCase().includes(activityQuery))
  foot.firstChild.textContent=rows.length+' '+(rows.length===1?'elemento':'elementi')+' · Disco interno'
  panel.innerHTML=byDay(rows,binLine)||drawerEmpty('trash',activityQuery?'Nessun risultato':activityFilter==='recover'?'Nessun elemento ripristinabile':'Il Cestino è vuoto',activityFilter==='recover'?'Orbita può ripristinare i file di cui conosce la posizione originale.':'')
 }else{
  const rows=activityRows().filter(e=>(activityFilter==='local'?e.origin==='Orbita':activityFilter==='files'?e.kind==='file'||e.items?.length||e.kind==='restore':activityFilter==='mole'?e.origin==='Mole'&&e.kind!=='file':e.kind!=='file')&&[activityNames[e.kind],e.kind,e.origin,e.preview?'anteprima':'',e.note,...(e.items||[]).map(i=>i.path)].join(' ').toLowerCase().includes(activityQuery))
  panel.innerHTML=byDay(rows,historyLine)||drawerEmpty('history',activityQuery?'Nessun risultato':'Nessuna attività','Le operazioni registrate compariranno qui.')
  foot.textContent=journal.error?'Registro di Mole non disponibile. Sono visibili le attività locali.':'Ultime attività salvate sul Mac · '+rows.length+' voci'
 }
}
function activityMessage(k,v){
 if(k==='journal'){journal=v;if(activityTab==='history')renderActivity()}
 if(k==='bin'){bin=v;if(activityTab==='trash')renderActivity()}
 if(k==='binError'&&drawer.open)$('.drawerMessage').textContent=v
 if(k==='restored'){
  delete positions.clean;delete positions.apps
  for(const name of ['disk','quick','apps'])delete cache[name]
  for(const set of [appsChosen,opened,appFiles,extras,residueSet,cleanChosen,aiChosen,installerChosen,diskPicked])set.clear()
  if(['apps','disk','quick'].includes(view))page(current)
  drawer.close();notify('Ripristino completato · '+v)
 }
}
