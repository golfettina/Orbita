const $=q=>document.querySelector(q),main=$('main'),dialog=$('dialog')
const paths={
trash:'M3 6h18M9 6V3h6v3M5 6l1 14q0 1 1 1h10q1 0 1-1l1-14M10 10v7m4-7v7',
apps:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
close:'M6 6l12 12M6 18L18 6',
check:'M5 12l4 4L19 6',
copy:'M3 9h12v12H3zM9 6V3h12v12h-3',
lock:'M5 10h14v11H5zM8 10V7a4 4 0 0 1 8 0v3',
shield:'M12 2l8 3v6q0 7-8 11-8-4-8-11V5z',
more:'M5 12h1m6 0h1m6 0h1',

sun:'M12 7a5 5 0 1 1 0 10 5 5 0 1 1 0-10M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1',

health:'M3 12h5l3-8 3 16 3-8h4',
cpu:'M5 5h14v14H5zM9 9h6v6H9zM9 2v3m6-3v3M9 19v3m6-3v3M2 9h3m-3 6h3m14-6h3m-3 6h3',
gpu:'M2 5h20v13H2zM6 18v3m5-3v3M7 9a2.5 2.5 0 1 0 .1 0m9 0a2.5 2.5 0 1 0 .1 0',
ram:'M2 6h20v12H2zM6 10v4m4-4v4m4-4v4m4-4v4M7 18v3m5-3v3m5-3v3',
power:'M2 6h17v12H2zM22 10v4M6 10v4m4-4v4m4-4v4',
network:'M2 12a10 10 0 1 0 20 0 10 10 0 1 0-20 0M2 12h20M12 2q-9 10 0 20 9-10 0-20',
temp:'M9 14V5a3 3 0 0 1 6 0v9a5 5 0 1 1-6 0M12 10v7m6-12h3m-3 4h2',
pause:'M8 5v14m8-14v14',play:'M6 4l13 8-13 8z',
theme:'M21 13A9 9 0 1 1 11 3a7 7 0 0 0 10 10',
find:'M10 3a7 7 0 1 1 0 14 7 7 0 1 1 0-14M15 15l6 6',

history:'M3 11a9 9 0 1 1 2 7M3 5v6h6M12 7v5l3 2',
info:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v5m0-9v.5',
scan:'M3 9V5q0-2 2-2h4m6 0h4q2 0 2 2v4m0 6v4q0 2-2 2h-4m-6 0H5q-2 0-2-2v-4M2 12h20',
arrow:'M9 5l7 7-7 7',back:'M15 5l-7 7 7 7',
box:'M3 7l9-5 9 5v10l-9 5-9-5zM3 7l9 5 9-5m-9 5v10M7.5 4.5l9 5',
code:'M7 6l-5 6 5 6m10-12 5 6-5 6M14 3l-4 18',
spark:'M10 3Q10 12 2 13Q10 14 10 22Q11 14 19 13Q11 12 10 3ZM19 2v6m-3-3h6',
folder:'M2 7V5q0-1 2-1h5l3 3h8q2 0 2 2v9q0 2-2 2H4q-2 0-2-2z',
settings:'M9.15 5.28L9.85 2.69L14.15 2.69L14.85 5.28L16.39 6.17L18.98 5.49L21.13 9.21L19.25 11.11L19.25 12.89L21.13 14.79L18.98 18.51L16.39 17.83L14.85 18.72L14.15 21.31L9.85 21.31L9.15 18.72L7.61 17.83L5.02 18.51L2.87 14.79L4.75 12.89L4.75 11.11L2.87 9.21L5.02 5.49L7.61 6.17zM15.05 12a3.05 3.05 0 1 1-6.1 0 3.05 3.05 0 1 1 6.1 0z',
refresh:'M20 10a8 8 0 1 0-1 7M20 4v6h-6',
disk:'M3 15l3-11h12l3 11v5H3zM3 15h18M7 17.5h1'
}
const icon=n=>'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[n]+'"/></svg>'
const esc=v=>String(v).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const mac=(op,key,ids)=>window.webkit.messageHandlers.mac.postMessage({op,key:key||'',ids:ids||[]})
const names={clean:'Pulizia',apps:'App',optimize:'Ottimizza',disk:'Analizza',status:'Stato'}
const tasks={clean:'Pulizia profonda',optimize:'Manutenzione',uninstall:'Disinstalla app',installer:'Installer',purge:'Progetti',slim:'App universali',history:'Cronologia'}
const fmt=n=>{let i=Math.max(0,Math.min(4,Math.floor(Math.log10(n||1)/3)));return (n/1000**i).toLocaleString('it-IT',{maximumFractionDigits:1})+' '+['B','KB','MB','GB','TB'][i]}
const round=(i,t,fn)=>'<button class="round" title="'+t+'" aria-label="'+t+'" onclick="'+fn+'">'+icon(i)+'</button>'
const btn=(t,fn,cl='primary')=>'<button class="'+cl+'" onclick="'+fn+'">'+t+'</button>'
let current='clean',view='clean',stats={},cache={},pending=new Set(),choice=new Set(),query=''

function transition(){
 if(matchMedia('(prefers-reduced-motion: reduce)').matches)return
 main.getAnimations().forEach(a=>a.cancel())
 main.animate([{opacity:.55,transform:'translateY(4px)'},{opacity:1,transform:'none'}],{duration:195,easing:'cubic-bezier(.2,.7,.2,1)'})
}
function alignNav(){
 const active=$('nav .active')
 if(!active)return
 const style=active.parentNode.style
 style.setProperty('--pos',active.offsetLeft+'px')
 style.setProperty('--size',active.offsetWidth+'px')
}
window.addEventListener('resize',alignNav)
const positions={}
function page(k){
 if(applying)return
 const changing=k!==current
 if($('.results')&&['apps','quick'].includes(view)){
  positions[current]={query,y:$('.results').scrollTop,appTab,installerOnly,aiOnly}
 }else if(current==='clean'&&!pending.has('quick'))delete positions.clean
 const resume=changing?positions[k]:null
 waitingForDisk=null
 installerOnly=false
 closeMenu();aiOnly=k==='clean'&&lastAIScope
 if(current==='disk'&&changing){clearDiskHover();window.orbitaPageSwipe?.('cancel',0)}
 transition()
 if(view==='status')mac('stop')
 if(k==='apps')appTab=cache.apps?(resume?.appTab||'all'):'all'
 document.body.classList.remove('review')
 current=k;view=k;query='';document.body.dataset.page=k;main.className=k
 if(changing)mac('diskSwipeScope',k==='disk'?'on':'off')
 if(k==='apps')choice=appsChosen;else choice=cleanChosen
 const nav=$('nav')
 if(!nav.children.length){
  nav.innerHTML=Object.entries(names).map(([id,t])=>btn(t,"page('"+id+"')",'')).join('')
  $('aside').innerHTML=round('theme','Cambia tema','theme()')+round('trash','Cestino',"activityPanel('trash')")+round('history','Cronologia',"activityPanel('history')")+round('settings',window.orbitaLang==='en'?'Settings':'Impostazioni','showPreferences()')+round('info','Guida alla schermata','showPageHelp()')
  syncTheme()
 }
 for(const [i,el] of [...nav.children].entries()){
  const active=Object.keys(names)[i]===k
  el.classList.toggle('active',active)
  el.setAttribute('aria-current',active?'page':'false')
 }
 alignNav()
 if(resume&&((k==='clean'&&cache.quick)||(k==='apps'&&cache.apps&&(appTab!=='residue'||cache.quick)))){
  query=resume.query
  if(k==='clean'){
   aiOnly=resume.aiOnly;installerOnly=resume.installerOnly;view='quick';main.className='quick';cleanup()
  }else applications(appTab)
  $('.results').scrollTop=resume.y;return
 }
 if(k==='apps'||k==='disk')list(k)
 else if(k==='status'){mac('stats');statusPage()}
 else if(k==='clean'&&pending.has('quick'))list('quick');else hero(k)
}
function hero(k,focusScope=false){
 if(k==='clean')delete positions.clean
 installerOnly=false
 document.body.classList.remove('review')
 view="home-"+k;main.className=k
 const clean=k==='clean',results=clean&&cache.quick
 const rows=results?(aiOnly?results.filter(r=>groupOf(r)===2):results):[]
 const selected=cleanSet().size
 const amountText=results?fmt(selected?amount(cache.quick,cleanSet()):total(rows.filter(include)))+(selected?' selezionati':' consigliati'):''
 const title=results?btn(fmt(total(rows))+' trovati',"list('quick')",'found'):aiOnly?'Strumenti IA':clean?'Pulizia del Mac':'Ottimizza il Mac'
 const hint=results?(aiOnly?'Cache e log degli strumenti IA':amountText)+' · '+btn('Scansiona di nuovo',"list('quick',true)",'text'):aiOnly?'Controlla cache e log degli assistenti IA sul Mac.':clean?'Cerca cache, log e installer. Scegli tu cosa rimuovere.':'Verifica i servizi e le cache prima di applicare le modifiche.'
 const controls=clean?'<div class="scopeTabs" role="group" aria-label="Tipo di scansione">'+
  '<button class="scopeMac" aria-pressed="'+(!aiOnly)+'" onclick="switchScope(false)">'+icon('disk')+'Pulizia del Mac</button>'+
  '<button class="scopeAI" aria-pressed="'+aiOnly+'" onclick="switchScope(true)">'+icon('spark')+'Strumenti IA</button></div>':''
 const primary=clean?btn(icon(results?'arrow':'scan')+(results?'Esamina i risultati':aiOnly?'Scansiona strumenti IA':'Scansiona il Mac'),results?"list('quick')":"list('quick',true)"):btn(icon('shield')+'Avvia verifica',"preview('optimize',true)")
 const labels=clean?(aiOnly?[['spark','Cache e log IA'],['shield','Verifica prima di rimuovere']]:[['folder','Cache delle app'],['disk','Registri'],['box','Installer']]):[['apps','Servizi e impostazioni'],['find','Indice di Spotlight'],['shield','Integrità del disco']]
 const panel=labels.map(([glyph,label],i)=>'<li style="--i:'+i+'"><i>'+icon(glyph)+'</i><span>'+label+'</span><b aria-hidden="true">0'+(i+1)+'</b></li>').join('')
 main.innerHTML=`<section class="workbench" aria-label="${esc(clean?'Pulizia':'Ottimizza')}">
 <div class="workbenchCopy"><div class="workbenchMark">${icon(clean?'scan':'shield')}</div>
 ${controls}<h1>${title}</h1><p>${hint}</p><div class="workbenchAction">${primary}</div></div>
 <div class="scopePanel"><div class="scopePanelHead"><span>${clean?'Cosa esamina':'Cosa controlla'}</span><b aria-hidden="true">${labels.length}</b></div>
 <ul>${panel}</ul></div></section>`
 if(focusScope)$(aiOnly?'.scopeAI':'.scopeMac')?.focus({preventScroll:true})
}
let aiOnly=false,lastAIScope=false,applying=false
const aiChosen=new Set(),cleanSet=()=>installerOnly?installerChosen:aiOnly?aiChosen:cleanChosen
function switchScope(toAI){
 if(aiOnly===toAI)return
 aiOnly=lastAIScope=toAI
 if(toAI)expanded.add(2)
 hero('clean',true)
}
function openAIGroup(){
 if(view==='home-clean')return switchScope(true)
 lastAIScope=true;expanded.add(2);page('clean')
}
function closeMenu(){$('.popup')?.remove()}
function popup(anchor,html){
 const rect=anchor.getBoundingClientRect(),brand=anchor.matches('.brand')
 const old=$('.popup')
 closeMenu()
 if(old?.anchor===anchor)return
 const panel=document.createElement('div')
 panel.className='popup';panel.anchor=anchor;panel.innerHTML=html
 document.body.append(panel)
 panel.style.left=Math.max(8,Math.min(innerWidth-panel.offsetWidth-8,brand?rect.left:rect.right-panel.offsetWidth))+'px'
 panel.style.top=(rect.bottom+panel.offsetHeight+12>innerHeight?rect.top-panel.offsetHeight-5:rect.bottom+5)+'px'
 panel.onclick=closeMenu
}
document.addEventListener('pointerdown',e=>{if(!e.target.closest('.popup,.brand,.proc button'))closeMenu()})
window.addEventListener('resize',()=>{closeMenu();hideDiskTooltip()})
window.addEventListener('blur',hideDiskTooltip)
function toolsMenu(anchor){
 popup(anchor,btn('Accesso completo al disco','diskIntro()','')+'<hr>'+btn('Pulizia strumenti IA','openAIGroup()','')+btn('Pulizia profonda',"tool('clean')",'')+
 ['installer','purge','slim','uninstall'].map(k=>btn(tasks[k],"tool('"+k+"')",'')).join('')+'<hr>'+btn('Informazioni su Orbita','info()',''))
}
function modal(title,body,action=''){
 dialog.innerHTML='<h2>'+title+'</h2><p>'+body+'</p><div class="actions">'+btn(action?'Annulla':'Chiudi','dialog.close()','secondary')+action+'</div>'
 dialog.showModal()
}
let accessInfo={},waitingForDisk=null
function accessPanel(intro=false){
 return `<div class="accessPanel"><div class="accessIcon">${icon('shield')}</div>
 <h2>Accesso completo al disco</h2>
 ${accessInfo.allowed?'<p>Accesso attivo per Orbita.</p>':`<p>Per analizzare il Mac senza richieste separate per Scrivania, Documenti e Download, abilita Orbita in Privacy e sicurezza. Questo permesso consente anche la lettura dei dati delle altre app.</p>
 <p>Se Orbita manca, premi <b>+</b> e seleziona l’app. Se macOS lo chiede, chiudi e riapri Orbita.</p>
 <button class="accessPath" onclick="mac('revealOrbita')" title="Mostra nel Finder">${icon('folder')}${esc(shortPath(accessInfo.path||'Orbita.app'))}</button>`}
 <div class="actions">${btn(accessInfo.allowed?'Chiudi':intro?'Più tardi':'Indietro','dismissAccess()','secondary')}${accessInfo.allowed?'':btn('Apri Impostazioni',"mac('diskPermission')")}</div></div>`
}
function dismissAccess(){
 if(dialog.open)return dialog.close()
 waitingForDisk=null;page(current==='disk'?'clean':current)
}
function diskIntro(){
 dialog.innerHTML=accessPanel(true)
 if(!dialog.open)dialog.showModal()
 dialog.querySelector('.actions .primary,.actions .secondary:last-child')?.focus()
}
function diskBlocked(k){
 pending.delete(k)
 accessInfo.allowed=false
 if(view!==k)return
 waitingForDisk=k
 main.className='accessView'
 main.innerHTML=accessPanel()
}
function updateAccess(v){
 const gained=v.allowed&&accessInfo.allowed===false
 accessInfo=v
 if(v.intro)return diskIntro()
 if(gained&&drawer.open&&activityTab==="trash")reloadActivity()
 if(!gained)return
 if(dialog.open&&dialog.querySelector('.accessPanel'))dialog.close()
 for(const [id,items] of appFiles)if(!items.length)appFiles.delete(id)
 if(view==='apps')for(const i of opened)if(!appFiles.has(i))mac('related','apps',[i])
 if(waitingForDisk&&view===waitingForDisk){
  const k=waitingForDisk;waitingForDisk=null
  if(k==='quick'||k==='disk')list(k,true)
  else preview(k,true)
 }
 notify('Accesso completo al disco attivo')
}
function info(){
 const en=window.orbitaLang==='en'
 const copy=en?'Independent macOS interface based on Mole CLI (GPLv3).':'Interfaccia indipendente per macOS basata su Mole CLI (GPLv3).'
 const label=en?'Developer on GitHub':'Sviluppatore su GitHub'
 modal('Orbita',copy+'<br><br><span class="aboutAuthor">'+label+': '+btn('golfettina ↗',"mac('openAuthorGithub')",'text')+'</span>')
}
function tool(k){
 if(k==='uninstall')return page('apps')
 lastAIScope=false
 page('clean')
 if(k==='installer'){
  installerOnly=true;expanded.add(5);list('quick')
 }else if(k==='purge')projectStart();else preview(k,true)
}
let projectPath="",installerOnly=false
const installerChosen=new Set()
function applyTool(k){
 if(applying||view!==k||cache[k]?.code!==0)return
 const ids=[...document.querySelectorAll('.slimChoice:checked')].map(el=>Number(el.value))
 if(k==='slim'&&!ids.length)return notify('Seleziona almeno un’app')
 if(k==='optimize')return startTool(k,[])
 const warning=k==='slim'?'Mole rimuoverà il codice Intel dalle app selezionate e sposterà gli originali nel Cestino.':k==='purge'?'Mole cercherà di nuovo le cartelle generate dalla compilazione e rimuoverà tutte quelle idonee nel percorso indicato.':'Mole ripeterà la scansione e pulirà le categorie idonee del tuo account.'
 modal(tasks[k],warning+' I risultati possono cambiare e alcune modifiche sono irreversibili.',btn('Procedi', "dialog.close();startTool('"+k+"',["+ids.join(',')+"])"))
}
function startTool(k,ids){
 if(applying||view!==k||cache[k]?.code!==0)return
 applying=true
 $('header').inert=true
 loading(k==='optimize'?'Ottimizzazione in corso…':tasks[k]+' in corso…')
 $('#progress').textContent='Attendi il completamento di Mole.'
 mac('apply',k,ids)
}
function finished(v){
 delete positions.clean;delete positions.apps
 applying=false;$('header').inert=false
 const k=view
 for(const key of ['apps','quick','disk','history','clean','optimize','slim','purge'])delete cache[key]
 for(const set of [appsChosen,opened,appFiles,extras,residueSet,cleanChosen,aiChosen,installerChosen,diskPicked])set.clear()
 reportScreen(k,v,true)
}
function loading(t){
 main.innerHTML=`<section class="center wait"><div class="scanVisual" aria-hidden="true"><div class="scanSlats"><i></i><i></i><i></i><i></i><i></i><i></i></div></div><h2>${esc(t)}</h2><p id="progress" role="status">${applying?'Attendi il completamento.':'Puoi cambiare sezione durante la scansione.'}</p></section>`
}
function list(k,refresh=false,ids=[]){
 if(k==='quick'){if(current==='apps')aiOnly=false;choice=cleanChosen;if(refresh){residueSet.clear();aiChosen.clear();installerChosen.clear()}}
 if(k==='apps')choice=appsChosen
 document.body.classList.remove('review')
 if(refresh&&k==='apps'){appFiles.clear();extras.clear();opened.clear()}
 main.className=k
 view=k;if(refresh&&k!=='disk')choice.clear();query=''
 if(refresh)delete cache[k]
 if(cache[k])return renderList()
 loading(k==='quick'?'Analisi in corso…':k==='apps'?'Lettura delle applicazioni…':'Analisi del disco…')
 if(!pending.has(k)){pending.add(k);mac('list',k,ids)}
}
const total=rows=>rows.reduce((a,b)=>a+b.bytes,0)
function preview(k,refresh=false){
 if(k==='history')return activityPanel('history')
 if(view==='status')mac('stop')
 document.body.classList.remove('review');main.className='preview'
 view=k
 if(refresh)delete cache[k]
 if(!cache[k]){
 loading(({clean:'Cerco cache e file temporanei',purge:'Cerco i file generati dai progetti',slim:'Misuro il codice Intel nelle app',optimize:'Verifico il Mac'})[k])
 if(!pending.has(k)){pending.add(k);mac('preview',k)}
 return
 }
 reportScreen(k,cache[k])
}
const appsChosen=new Set(),cleanChosen=new Set(),expanded=new Set()
let order='used',appTab='all',diskMode='all',locationParts=[],groups=[],visible=[],toastTimer
function notify(s){clearTimeout(toastTimer);$('#toast').textContent=s;toastTimer=setTimeout(()=>$('#toast').textContent='',4700)}
function syncTheme(){
 $('aside button').innerHTML=icon(document.body.classList.contains('light')?'theme':'sun')
 $('canvas')?.repaint?.()
}
function theme(){document.body.classList.toggle('light');syncTheme();localStorage.setItem('appearance',document.body.classList.contains('light')?'light':'dark')}
function friendly(r){
 if(r.display)return r.display;const id=r.name.toLowerCase(),app=cache.apps?.find(a=>a.bundle?.toLowerCase()===id)
 return app?app.name.slice(0,-4):({'com.spotify.client':'Spotify','com.apple.safari':'Safari','com.microsoft.vscode':'Visual Studio Code','com.openai.chat':'ChatGPT','com.apple.dt.xcode':'Xcode','com.tinyspeck.slackmacgap':'Slack','com.apple.mail':'Mail'})[id]||r.name
}
function renderList(){
 main.className=view
 if(view==='apps')return applications()
 if(view==='disk')return diskView()
 if(current==='apps')return applications('residue')
 cleanup()

}
function searchBox(fn){
 return '<input type="search" placeholder="Cerca…" aria-label="Cerca" value="'+esc(query)+'" oninput="query=this.value.trim().toLowerCase();'+fn+'">'
}
function shortPath(path){return path.replace(/^\/Users\/[^/]+/,'~')}
function check(id,label,on,fn,disabled=false){
 return `<input type="checkbox" data-index="${id}" aria-label="${esc(label)}" ${on?'checked':''} ${disabled?'disabled':''} onchange="${fn}(${id},this.checked)">`
}
function receive(k,v){
 if(k==='updateState'){receiveUpdateSettings(v);return}
 if(k==='menuBarEnabled'){setMenuBarOption(v);return}
 if(['journal','bin','binError','restored'].includes(k))return activityMessage(k,v)
 if(k==='reviewTrash')return reviewTrash(v)
 if(k==='recycling'){applying=true;$('header').inert=true;main.inert=true;notify('Spostamento nel Cestino…');return}
 if(k==='access')return updateAccess(v)
 if(k==='blocked'){if(v==='disk')orbitaHistory.reject();return diskBlocked(v)}
 if(k==="project"){projectPath=v;preview("purge",true);return}
 if(k==="finished")return finished(v)
 if(k==='progress'){
  if(view===v[0]&&$('#progress')){
   const lines=v[1].replace(/\x1b\[[0-9;?]*[a-zA-Z]/g,'').split(/[\r\n]+/).filter(a=>a.trim())
   if(['quick','disk','apps'].includes(view))$('#progress').textContent=lines.at(-1)?.trim().replace('Cache · Caches','Cache delle app').replace('Log · Logs','Registri delle app').slice(0,110)||'Analisi in corso…'
  }
  return
 }
 if(k==='related'){appFiles.set(v[0],v[1]);if(view==='apps'&&appTab==='all')appRows();return}
 if(k==='login'){cache.login=v;if(view==='apps'&&appTab==='login')appRows();return}
 if(k==='notice')return notify(v)
 if(k==='icons'){icons=v;return}
 if(k==='location'){locationParts=v;return}
 if(k==='diskRoute'){orbitaDiskRoute=v;return}
 if(k==='diskNavigationUnavailable'){
  pending.delete('disk');orbitaHistory.reject();
  if(view==='disk'&&cache.disk)diskView();return
 }
 if(k==='diskInvalidated'){
  orbitaHistory.reject();pending.delete('disk');delete cache.disk
  if(view==='disk') {
   main.innerHTML='<section class="center wait"><h2>'+esc(v)+'</h2>'+btn('Riprova',"list(\'disk\',true,[-3])")+'</section>'
  }
  return
 }
 if(k==='live'){if(view==='status'&&!frozen){sample(v);dashboard();if(guideIndex===0)scheduleGuide()}return}
 if(k==='stats'){stats=v;if(view==='status')dashboard();return}
 if(k==='removed'||k==='trashed'){
  applying=false;$('header').inert=false;main.inert=false
  const key=v.category||(k==='removed'?'apps':'quick')
  if(!v.count&&v.error)return notify(v.error)
  delete positions.clean;delete positions.apps
  if(key==='disk'){
   delete cache.quick;delete cache.apps;diskPicked.clear();extras.clear();opened.clear();appFiles.clear();appsChosen.clear()
  }
  ;(key==='apps'?appsChosen:cleanChosen).clear()
  residueSet.clear();aiChosen.clear();installerChosen.clear();delete cache.disk;delete cache[key];if(key==='apps'){delete cache.quick;cleanChosen.clear()}
  if(view===key){appTab='all';list(key,true)}
  notify(v.error||((v.count===1?'1 elemento spostato':v.count+' elementi spostati')+' nel Cestino'+(v.saved?'':' · Cronologia non salvata')))
  $('#toast').insertAdjacentHTML('beforeend',btn('Apri Cestino',"activityPanel('trash')",''))
  return
 }
 if(k==='ps'&&frozen)return
 pending.delete(k);cache[k]=v
 if(k==='ps'&&view==='status')processTable()
 else if(k===view){transition();Array.isArray(v)?renderList():preview(k)}
}
setInterval(()=>{if(view==='status'&&!frozen)mac('ps','ps')},3000)
document.addEventListener('keydown',e=>{
 if(dialog.open||drawer.open||$('#pageGuide')?.open||applying)return
 if(e.key==='Escape'&&$('.popup')){closeMenu();return}
 if(e.key==='Escape'&&view==='disk'&&(selecting||diskPicked.size)){clearDiskSelection();return}
 if(e.key==='Escape'&&document.body.classList.contains('review')&&cache.quick){hero('clean');return}
 if(e.metaKey&&e.key==='f'&&view==='disk'&&!$('.sidebar input')&&$('.tree'))diskSearch()
 if(e.metaKey&&e.key==='f'&&$('input[type=search]')){e.preventDefault();$('input[type=search]').select()}
 if(e.metaKey&&/^[1-5]$/.test(e.key)){e.preventDefault();page(Object.keys(names)[Number(e.key)-1])}
})
if(localStorage.getItem('appearance')==='light')document.body.classList.add('light')
if(window.orbitaSurface!=='menu')page('clean')
