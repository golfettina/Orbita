const guides={
 clean:['Pulizia profonda','Cerca cache, registri e dati temporanei anche nelle cartelle degli strumenti di sviluppo.','La pulizia riguarda tutti i gruppi idonei. Per scegliere singoli elementi usa la scansione rapida.'],
 purge:['Progetti','Individua file di compilazione e cache generati dagli strumenti di sviluppo.','La prossima compilazione può richiedere più tempo. Verifica che le cartelle non contengano file da conservare.'],
 slim:['App universali','Su Apple Silicon puoi rimuovere la parte Intel dalle app compatibili.','Mole conserva la versione per Apple Silicon e sposta l’originale nel Cestino. Un aggiornamento può ripristinare il codice Intel.'],
 optimize:['Ottimizza','Verifica le impostazioni del Mac, gli indici di ricerca e i database delle app.','Mole applica le modifiche disponibili con il tuo account. Le attività che richiedono privilegi amministrativi vengono saltate.']
}
const checks={
 cache_refresh:'Anteprime del Finder',saved_state_cleanup:'Stati delle app salvati da oltre 30 giorni',fix_broken_configs:'Riparazione delle preferenze danneggiate',
 network_optimization:'Cache DNS',sqlite_vacuum:'Compattazione dei database delle app chiuse',prevent_network_dsstore:'Preferenze del Finder per dischi esterni e di rete',
 legacy_overrides_audit:'Impostazioni obsolete',network_stack_optimize:'Tabelle di rete',disk_permissions_repair:'Permessi della cartella utente',
 spotlight_index_optimize:'Indice di Spotlight',spotlight_orphan_rules_cleanup:'Regole di ricerca di app disinstallate',periodic_maintenance:'Manutenzione periodica di macOS',
 shared_file_list_repair:'Preferiti e documenti recenti del Finder',disk_verify:'Integrità del disco',login_items_audit:'Elementi di login',quarantine_cleanup:'Cronologia dei download di Gatekeeper',launch_agents_cleanup:'Servizi di avvio senza applicazione',notification_cleanup:'Vecchie notifiche',coreduet_cleanup:'Dati di utilizzo meno recenti'
}
const sizeIT=s=>s?.replace(/(\d)\.(\d)/g,'$1,$2').replace(/(\d)([KMGT]?B)/i,'$1 $2')||''
function reportRow(symbol,title,caption,value='',extra=''){
 return `<div class="reportRow"><i>${icon(symbol)}</i><div><b>${esc(title)}</b>${caption?'<small>'+esc(caption)+'</small>':''}</div><strong>${esc(value)}</strong>${extra}</div>`
}
function reportShell(k,number,label,body,actions,done=false){
 const [title,subtitle,note]=guides[k]
 document.body.classList.remove('review')
 main.className='reportPage'
 main.innerHTML=`<section class="guide"><div class="reportGlyph" aria-hidden="true">${icon(k==='purge'?'folder':k==='slim'?'apps':k==='optimize'?'shield':'scan')}</div><h1>${title}</h1><p>${subtitle}</p>
 <div class="metric"><b>${esc(number)}</b><small>${esc(label)}</small></div>
 <p class="guideNote">${done?'Consulta il rapporto tecnico per i dettagli dell’esecuzione.':note}</p></section>
 <section class="reportSide">${body}<footer>${btn(icon('back')+(done?'Fine':'Indietro'),"page(current)",'secondary')}${actions}</footer></section>`
 transition()
}
function projectStart(){
 view='projectStart'
 const choice=(type,title,caption,op)=>`<button class="scope" onclick="mac('${op}')">${icon(type)}<span>${title}<small>${caption}</small></span>${icon('arrow')}</button>`
 reportShell('purge','Solo analisi','Prima di eliminare file vedrai un riepilogo.',`<div class="scopeBody"><h2>Dove vuoi cercare?</h2>
 <p>Scegli una cartella che contiene codice sorgente, ad esempio un progetto Xcode o un sito web.</p>
 ${choice('folder','Scegli una cartella…','Cerca nel progetto scelto e nelle sue sottocartelle.','chooseProject')}
 ${choice('find','Usa i percorsi di Mole','Cerca nelle cartelle configurate o rilevate da Mole.','defaultProject')}</div>`,'')
}
function cleanGroups(output){
 const groups=[['Browser','Dati temporanei di navigazione',/browser|chrome|safari|firefox|arc |edge |brave|webkit/i],['Sviluppo','Dipendenze e cache degli strumenti di sviluppo',/developer|xcode|docker|homebrew|node_modules|npm|swift|python|gradle|yarn/i],['Sistema','File temporanei di macOS',/system|macos|temporary|apple/i],['Cache e registri','Dati temporanei delle applicazioni',/cache|logs?/i],['Altri dati','Altri elementi individuati da Mole',/./]]
 const buckets=groups.map(()=>[])
 for(const line of output.split(/[\r\n]+/)){
  const size=line.match(/[\d.]+\s*[KMGT]?B\b/i)?.[0]
  if(!size||!/(\bdry\b|would clean|would remove)/i.test(line)||/potential space|^#|\bfree:/i.test(line))continue
  const name=line.replace(/^[^a-zA-Z0-9~/À-ž]+/,'').replace(/^\s*DRY RUN\]\s*/i,'').split(/ · |, would |,\s*[\d.]+\s*[KMGT]?B/i)[0].replace(/\s+dry$/i,'').trim()
  const i=groups.findIndex(g=>g[2].test(line))
  if(name)buckets[i].push(reportRow('folder',name,'',sizeIT(size)))
 }
 return buckets.map((rows,i)=>rows.length?`<details class="topic"><summary>${reportRow(['network','box','disk','apps','folder'][i],groups[i][0],groups[i][1],rows.length===1?'1 voce':rows.length+' voci',icon('arrow'))}</summary>${rows.join('')}</details>`:'').join('')
}
function updateSlim(){
 const picked=[...document.querySelectorAll('.slimChoice:checked')]
 $('.reportSide footer .primary').disabled=!picked.length
 $('.metric b').textContent=fmt(picked.reduce((n,x)=>n+cache.slim.apps[+x.value].bytes,0))
 $('.metric small').textContent=picked.length?picked.length+(picked.length===1?' app selezionata':' app selezionate'):'Seleziona le app da ridurre'
}
function reportScreen(k,v,done=false){
 const {output='',code,apps=[]}=v
 let number='',label='',rows='',cta='',heading='',tools='',description=''
 const data=output.replace(/^ORBITA_RESULT .*$/gm,'').trim()
 if(k==='optimize'){
  const results=[...output.matchAll(/^ORBITA_RESULT (\w+) (\w+)/gm)]
  const names={applied:done?'Applicato':'Previsto',unchanged:'A posto',skipped:'Saltato',unavailable:'Non disponibile',attention:'Da verificare',failed:'Errore'}
  const priority=['failed','attention','applied','skipped','unavailable','unchanged']
  results.sort((a,b)=>priority.indexOf(a[2])-priority.indexOf(b[2]))
  const count=results.filter(x=>x[2]==='applied').length
  number=results.length?String(count):'—'
  label=done?'Ottimizzazioni applicate':count===1?'Intervento previsto':'Interventi previsti'
  heading=done?'Esito della manutenzione':'Controlli del Mac'
  rows=results.map(([,id,state])=>reportRow(state==='unchanged'?'shield':'cpu',checks[id]||id,'',names[state]||state)).join('')
  if(count)cta='Applica ottimizzazioni'
 }else if(!done&&k==='purge'){
  const matches=[...output.matchAll(/\[DRY RUN\]\s+(.+?),\s*([\d.]+\s*[KMGT]?B)\b/g)]
  number=sizeIT(output.match(/Would free approximately:\s*([\d.]+\s*[KMGT]?B)/i)?.[1])||(matches.length?'—':'0 B')
  label='Spazio recuperabile stimato'
  heading='File generati'
  description=projectPath?shortPath(projectPath):'Percorsi rilevati da Mole'
  tools=btn('Cambia cartella','projectStart()','secondary')
  rows=matches.map(([,path,size])=>reportRow('folder',path.split('/').slice(-2).join(' / '),shortPath(path),sizeIT(size))).join('')
  if(matches.length)cta='Pulisci file generati'
 }else if(!done&&k==='slim'){
  number='0 B';label='Seleziona le app da ridurre'
  heading=apps.length+' app compatibili'
  description='Lo spazio indicato corrisponde al codice Intel rimovibile.'
  rows=apps.map((app,i)=>`<label class="reportRow slimApp"><input type="checkbox" class="slimChoice" value="${i}" onchange="updateSlim()">${app.icon?'<img src="data:image/png;base64,'+app.icon+'">':icon('apps')}<div><b>${esc(app.path.split('/').pop().replace(/\.app$/i,''))}</b><small>${esc(shortPath(app.path))}</small></div><strong>${fmt(app.bytes)}</strong></label>`).join('')
  if(apps.length)cta='Rimuovi codice Intel'
 }else if(!done){
  const found=output.match(/Potential space:\s*([\d.]+\s*[KMGT]?B\+?)(?:\s*·\s*(\d+))?/i)
  number=sizeIT(found?.[1])||'—';label='Spazio recuperabile stimato'
  heading=found?.[2]?Number(found[2]).toLocaleString('it-IT')+' elementi individuati':'Risultati della scansione'
  description='Apri un gruppo per esaminare le voci rilevate.'
  rows=cleanGroups(output)
  if(parseFloat(found?.[1])>0||Number(found?.[2])>0)cta='Avvia pulizia profonda'
 }
 if(done&&k!=='optimize'){number=code?'Verifica':'Fine';label='Esecuzione conclusa';heading=code?'Operazione incompleta':'Operazione terminata'}
 if(code){number='Verifica';label='Operazione incompleta';description=(k==='purge'?'Prova a scegliere una cartella specifica. ':'')+'Controlla il rapporto tecnico per i dettagli.'}
 const raw=`<details class="technical"><summary>${icon('info')}Rapporto tecnico di Mole${icon('arrow')}</summary><pre>${esc(data||'Nessun dettaglio disponibile.')}</pre></details>`
 const empty=done?'Consulta i dettagli nel rapporto.':code?'La verifica non è riuscita.':k==='optimize'||number==='—'?'Dettagli disponibili nel rapporto tecnico.':'Nessun elemento da rimuovere.'
 const body=`<div class="reportTop"><div><h2>${esc(heading)}</h2>${description?'<p>'+esc(description)+'</p>':''}</div>${tools}${done?'':round('refresh','Ripeti la verifica','preview(view,true)')}</div>
 <div class="reportScroll">${rows||'<p class="zero">'+empty+'</p>'}${raw}</div>`
 reportShell(k,number,label,body,done?'':code?btn('Riprova','preview(view,true)'):cta?btn(cta,'applyTool(view)'):'',done)
 if(!done&&k==='slim'&&cta&&!code)updateSlim()
}
function reviewTrash(v){
 const items=v.items
 const warning=v.category==='apps'?'I dati associati possono includere documenti e preferenze.':v.category==='disk'?'Sposterai anche tutte le sottocartelle. I dati delle app potrebbero essere necessari al prossimo avvio.':'Sono incluse le sottocartelle. Le esclusioni di Mole non valgono per la scansione rapida.'
 dialog.innerHTML=`<div class="trashReview"><div class="trashGlyph">${icon('trash')}</div><h2>Spostare nel Cestino?</h2>
 <p>${items.length===1?'1 elemento':items.length+' elementi'} · ${fmt(total(items))} · Lo spazio si libera quando svuoti il Cestino.</p>
 <div class="reviewList">${items.map(r=>reportRow('folder',r.path.split('/').pop(),shortPath(r.path),fmt(r.bytes))).join('')}</div>
 <p>${warning}</p><div class="actions">${btn('Annulla','dialog.close()','secondary')}${btn('Sposta nel Cestino',"dialog.close();mac('confirmTrash','"+v.token+"')",'removeAction')}</div></div>`
 dialog.showModal()
}
