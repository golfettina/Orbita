const menuEnglish=window.orbitaLang==='en'
const ml=(it,en)=>menuEnglish?en:it
const menuGlyphs={
 camera:'M3 7h4l2-3h6l2 3h4v13H3zM12 9a4 4 0 1 0 0 8 4 4 0 0 0 0-8z',
 mic:'M9 5a3 3 0 0 1 6 0v7a3 3 0 0 1-6 0zM5 11v1a7 7 0 0 0 14 0v-1M12 19v3M9 22h6',
 awake:'M4 10h13v6a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4zM17 11h3a2 2 0 0 1 0 4h-3M7 6l1-2m4 2 1-2M3 22h16'
}
const mg=n=>'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="'+menuGlyphs[n]+'"/></svg>'
let menuActive=false,menuSort='memory',menuState={}
function setupOrbitaMenu(){
 document.body.classList.add('orbitaMenu')
 document.body.dataset.page='status'
 const a=(id,fn,content)=>'<button type="button" class="menuButton" id="'+id+'" onclick="'+fn+'">'+content+'</button>'
 const navBtn=(target,content)=>a('menuGo_'+target,"mac('menuRoute','"+target+"')",content)
 main.className='menuStatus'
 main.innerHTML='<section id="tiles" aria-label="'+ml('Metriche in tempo reale','Live metrics')+'"></section>'+
 '<div class="menuMeta"><div id="menuChips"></div>'+a('menuLogin',"mac('menuLogin')",ml('Apri al login','Open at login'))+'</div>'+
 '<section class="menuProcesses"><div class="menuProcHead"><b>'+ml('Processi principali','Top processes')+'</b>'+
 a('menuByMem',"sortOrbitaMenu('memory')",ml('Memoria','Memory'))+a('menuByCPU',"sortOrbitaMenu('cpu')",'CPU')+'<span></span></div><div class="procBody"></div></section>'+
 '<section class="menuFooter"><div class="menuActions">'+a('menuCamera',"mac('menuPrivacy','camera')",mg('camera'))+
 a('menuMic',"mac('menuPrivacy','mic')",mg('mic'))+a('menuAwake',"mac('menuAwake')",mg('awake')+ml('Schermo acceso','Keep screen awake'))+
 navBtn('scan',icon('scan')+ml('Scansione','Scan'))+'</div>'+
 '<div class="menuTotals">'+[['bytes',ml('Spostato nel Cestino','Moved to Trash')],['apps',ml('App rimosse','Apps removed')],['optimize',ml('Manutenzioni','Maintenance runs')]].map(([k,t])=>'<div><strong id="menuTotal_'+k+'">—</strong><small>'+t+'</small></div>').join('')+'</div>'+
 '<div class="menuLinks">'+navBtn('status',ml('Apri Orbita','Open Orbita'))+navBtn('history',icon('history')+ml('Cronologia','History'))+
 navBtn('settings',icon('settings'))+a('menuExit',"mac('menuQuit')",icon('close'))+'</div><p id="menuError" role="status" hidden></p></section>'
 $('#menuGo_settings').title=ml('Impostazioni','Settings')
 $('#menuGo_settings').setAttribute('aria-label',$('#menuGo_settings').title)
 $('#menuExit').title=ml('Esci da Orbita','Quit Orbita')
 $('#menuExit').setAttribute('aria-label',$('#menuExit').title)
 dashboard()
 placeMenuMetadata()
 drawOrbitaMenuProcesses()
 updateOrbitaMenu()
 document.addEventListener('keydown',e=>{if(e.key==='Escape'&&$('.popup'))closeMenu()})
}
function placeMenuMetadata(){
 const meta=$('.menuMeta'),tiles=$('#tiles')
 if(!meta||!tiles)return
 if(meta.parentElement!==tiles)tiles.querySelector('.tile.health')?.after(meta)
 const chip=(live.hardware?.cpu_model||live.gpu?.[0]?.name||'').replace('Apple ','')
 const version=String(stats.os||'').match(/\b\d+\.\d+(?:\.\d+)?\b/)?.[0]
 const up=live.uptime_seconds??stats.uptime
 const time=Number.isFinite(up)?(up>=86400?Math.floor(up/86400)+ml(' g ',' d '):'')+Math.floor(up/3600)%24+' h':null
 const html=[chip,version?'macOS '+version:null,time?ml('Attivo ','Uptime ')+time:null].filter(Boolean).map(t=>'<span>'+esc(t)+'</span>').join('')
 if($('#menuChips').innerHTML!==html)$('#menuChips').innerHTML=html
}
function sortOrbitaMenu(curr){
 menuSort=curr
 drawOrbitaMenuProcesses()
}
function drawOrbitaMenuProcesses(){
 if(!$('.procBody'))return
 procList=(cache.ps??[]).slice().sort((a,b)=>(b[menuSort]??0)-(a[menuSort]??0)).slice(0,5)
 $('#menuByMem').setAttribute('aria-pressed',String(menuSort==='memory'))
 $('#menuByCPU').setAttribute('aria-pressed',String(menuSort==='cpu'))
 drawProcesses(true)
}
function updateOrbitaMenu(){
 if(!$('#menuLogin'))return
 const l=$('#menuLogin'),a=$('#menuAwake')
 l.disabled=menuState.login==='unavailable'
 l.setAttribute('aria-pressed',String(menuState.login==='enabled'))
 l.textContent=menuState.login==='approval'?ml('Approva login','Approve at login'):menuState.login==='enabled'?ml('Avvio attivo','Login enabled'):ml('Apri al login','Open at login')
 a.setAttribute('aria-pressed',String(!!menuState.awake))
 a.title=ml('Tiene acceso lo schermo fino a un’ora o finché non lo disattivi.','Keeps the display awake for up to an hour or until turned off.')
 for(const [id,k,label] of [['menuCamera','camera',ml('Fotocamera','Camera')],['menuMic','mic',ml('Microfono','Microphone')]]){
  const el=document.getElementById(id)
  const state=menuState[k]
  el.dataset.activity=state??'unknown'
  el.title=label+' · '+(state==='active'?ml('attività rilevata','activity detected'):state==='idle'?ml('nessuna attività rilevata','no activity detected'):ml('stato non disponibile','state unavailable'))+' · '+ml('Apri Privacy','Open Privacy Settings')
  el.setAttribute('aria-label',el.title)
 }
 $('#menuTotal_bytes').textContent=Number.isFinite(menuState.bytes)?fmt(menuState.bytes):'—'
 $('#menuTotal_apps').textContent=Number.isFinite(menuState.apps)?num(menuState.apps):'—'
 $('#menuTotal_optimize').textContent=Number.isFinite(menuState.optimize)?num(menuState.optimize):'—'
}
function receiveOrbitaMenu(key,value){
 if(key==='menuActive'){
  menuActive=value
  if(value){document.body.classList.toggle('light',localStorage.getItem('appearance')==='light');mac('ps','ps');mac('menuPoll')}
 }else if(key==='menuState'){
  menuState=value;updateOrbitaMenu()
 }else if(key==='menuError'||key==='notice'){
  const e=$('#menuError')
  if(e){e.hidden=false;e.textContent=String(value)}
 }else if(key==='live' && !value.error){
  sample(value);renderMenuDashboard()
 }else if(key==='stats'){
  stats=value;renderMenuDashboard()
 }else if(key==='ps'){
  cache.ps=value;drawOrbitaMenuProcesses()
 }else if(key==='icons')icons=value
}
function renderMenuDashboard(){
 // Keep the clickable metadata row outside the live tile reconciliation.
 const meta=$('.menuMeta'),tile=$('#tiles')
 if(meta?.parentElement===tile)tile.after(meta)
 dashboard()
 placeMenuMetadata()
}
if(window.orbitaSurface==='menu'){
 setupOrbitaMenu()
 setInterval(()=>{if(menuActive){mac('ps','ps');mac('menuPoll')}},4000)
}
