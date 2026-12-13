let live={},series={},icons={},procSort='memory',direction=-1,filter='',frozen=false
const num=(x,d=0)=>Number.isFinite(x)?x.toLocaleString('it-IT',{maximumFractionDigits:d}):'—'
const unit=(v,u)=>v+' <em>'+u+'</em>'
function spark(key,val,limit=100){
 const pts=series[key]||[]
 if(!pts.length)return '<div class="noData">In attesa di dati</div>'
 const range=limit||Math.max(.001,...pts)
 const xy=pts.map((v,i)=>[i*240/Math.max(1,pts.length-1),32-29*Math.min(1,v/range)])
 const line=xy.map(pair=>pair.join(',')).join(' ')
 if(pts.length===1)return '<svg class="wave" viewBox="0 0 240 36"><circle cx="2" cy="'+xy[0][1]+'" r="2" fill="currentColor"/></svg>'
 return `<svg class="wave" viewBox="0 0 240 36" preserveAspectRatio="none"><defs><linearGradient id="${key}" x2="0" y2="1"><stop stop-color="currentColor" stop-opacity=".13"/><stop offset="1" stop-color="currentColor" stop-opacity="0"/></linearGradient></defs><polygon points="0,36 ${line} 240,36" fill="url(#${key})"/><polyline fill="none" stroke="currentColor" stroke-width="1.55" vector-effect="non-scaling-stroke" points="${line}"/><circle cx="${xy.at(-1)[0]}" cy="${xy.at(-1)[1]}" r="2" fill="currentColor"/></svg>`
}
let recentTemps=[]
function sample(v){
 if(v.error){notify(v.error);return}
 live=v
 const all=v.network||[]
 const route=all.find(n=>n.name===v.interface)
 const nets=route?[route]:all.slice(0,1)
 v.route=nets[0]?.name
 v.rx=nets.length?nets.reduce((a,x)=>a+x.rx_rate_mbs,0):null
 v.tx=nets.length?nets.reduce((a,x)=>a+x.tx_rate_mbs,0):null
 v.g=v.gpuLoad??v.gpu?.[0]?.usage
 v.temperature=v.sensors?.[0]||v.thermal?.cpu_temp||v.sensors?.[2]||v.thermal?.battery_temp
 const now=Date.now()
 recentTemps=recentTemps.filter(entry=>now-entry.time<300000)
 if(v.temperature)recentTemps.push({time:now,value:v.temperature})
 for(let [k,n] of Object.entries({gpu:v.g,ram:v.memory?.used_percent,net:v.rx,power:Math.abs(v.thermal?.system_power||v.thermal?.battery_power||0),temp:v.temperature})){
  if(Number.isFinite(n)&&n>=0){(series[k]??=[]).push(n);if(series[k].length>40)series[k].shift()}
 }
}
const meter=n=>'<div class="meter"><div style="width:'+Math.min(100,Math.max(0,n))+'%"></div></div>'
function memoryUnits(n){
 if(!Number.isFinite(n))return '—'
 return n>=2**30?num(n/2**30,1)+' GB':num(n/2**20,1)+' MB'
}
function diskBreakdown(){
 const d=live.disk||stats,available=d.available??d.free
 modal('Spazio disponibile',fmt(available)+' disponibili su '+fmt(d.total)+'<br><br>'+fmt(d.free)+' subito liberi<br>'+fmt(Math.max(0,available-d.free))+' recuperabili da macOS per file importanti<br><br>La stima dello spazio recuperabile può variare.')
}
function dashboard(){
 if(!$('#tiles'))return
 const {cpu:c={},gpu,hardware:h={},memory:m={},thermal:t={},disk:d=stats,batteries,health_score:score,uptime_seconds:up=stats.uptime}=live,b=batteries?.[0],g=live.g
 const card=(id,title,tag,value,graph,desc)=>`<article class="tile ${id}" ${id==='disk'?'role="button" tabindex="0" title="Spazio libero e recuperabile" onclick="diskBreakdown()" onkeydown="if(event.key===&quot;Enter&quot;||event.key===&quot; &quot;)diskBreakdown()"':''}><div class="cap">${icon(id)}${title}<span>${tag||''}</span></div><strong>${value}</strong>${graph}<small>${desc}</small></article>`
 const bars='<div class="cores">'+(c.per_core||[]).map((v,i)=>'<span title="Core '+(i+1)+' · '+num(v)+'%" style="height:'+Math.max(6,v)+'%"></span>').join('')+'</div>'
 const state=['Normale','Moderata','Elevata','Critica'][live.thermalState]||''
 const cpuT=live.sensors?.[0]||t.cpu_temp,gpuT=live.sensors?.[1]||t.gpu_temp,pmu=live.sensors?.[2]
 const temp=cpuT?unit(num(cpuT)+'°','CPU')+(gpuT?' '+unit(num(gpuT)+'°','GPU'):''):pmu?unit(num(pmu)+'°','PMU'):t.battery_temp?unit(num(t.battery_temp,1)+'°','Batteria'):'—'
 const activity=b?({charged:'Carica',charging:'In carica',discharging:'In uso'}[b.status]||esc(b.status)):''
 const netRate=n=>n==null?'—':n<1/1024?unit('&lt;1','KB/s'):n<1?unit(num(n*1024,1),'KB/s'):unit(num(n,1),'MB/s')
 const chip=esc((h.cpu_model||gpu?.[0]?.name||'').replace('Apple ',''))
 const available=d.available??d.free,used=d.total-available
 const content=card('health','Salute',chip,unit(score??'—',score==null?'':score>=90?'Eccellente':score>=75?'Buona':'Da verificare'),score==null?'':meter(score),'Attivo da '+Math.floor(up/3600)+' h '+Math.floor(up/60)%60+' min')+
 card('cpu','CPU',cpuT?num(cpuT)+'°C':(c.logical_cpu||stats.cores)+' core',unit(num(c.usage),'%'),bars,'Carico medio · '+num(c.load1,1))+
 card('gpu','GPU',gpuT?num(gpuT)+'°C':chip,g>=0?unit(num(g),'%'):'—',spark('gpu',g),gpu?.[0]?.core_count?gpu[0].core_count+' core grafici':g>=0?'Utilizzo GPU':'Lettura non disponibile')+
 card('ram','Memoria',({normal:'Normale',warn:'Attenzione',critical:'Critica'})[m.pressure],unit(num(m.used_percent),'%'),spark('ram'),m.total?num(m.used/2**30,2)+' GB · '+memoryUnits(m.swap_used)+' swap':'Memoria in uso')+
 card('power','Batteria',b?.capacity?b.capacity+'% salute':'',b?unit(num(b.percent),'%')+unit(' ',t.adapter_power?'ϟ '+num(t.adapter_power)+' W':''):'—',batteryDevices(b)+spark('power',0,0),b?activity+' · '+b.cycle_count+' cicli'+(t.system_power?' · '+num(t.system_power,1)+' W':''):'Batteria non rilevata')+
 card('disk','Disponibile',d.total?num(d.total/1e9)+' GB':'',d.total?unit(num(available/1e9),'GB'):'—',meter(100*used/d.total),d.total?fmt(used)+' usati · '+num(100*used/d.total)+'%':'')+
 card('network','Rete',esc(live.route||'Download'),netRate(live.rx),spark('net',0,0),'Upload · '+netRate(live.tx))+
 card('temp','Temperatura',state,temp,meter(live.temperature||0),cpuT?'Picco 5 min · '+num(Math.max(cpuT,...recentTemps.map(t=>t.value)))+'°C':pmu?'Sensore di alimentazione':'CPU e GPU non disponibili')
 // Keep the chart nodes mounted when only their values change.
 const tiles=$('#tiles')
 if(!tiles.children.length){tiles.innerHTML=content;return}
 const next=document.createElement('template')
 next.innerHTML=content
 patch(tiles,next.content)
}
function patch(container,next){
 if(container.childNodes.length!==next.childNodes.length){
  container.replaceChildren(...next.childNodes);return
 }
 Array.from(next.childNodes).forEach((fresh,i)=>{
  const node=container.childNodes[i]
  if(node.nodeName!==fresh.nodeName){node.replaceWith(fresh);return}
  if(node.nodeType===3){if(node.data!==fresh.data)node.data=fresh.data;return}
  for(const a of Array.from(fresh.attributes)){
   if(node.getAttribute(a.name)!==a.value)node.setAttribute(a.name,a.value)
  }
  patch(node,fresh)
 })
}
function statusPage(){
 main.innerHTML='<section id="tiles"></section><section id="processes"><div class="toolbar" data-title="Processi"><div id="count"></div><input type="search" placeholder="Cerca app o PID" aria-label="Cerca processo o PID" oninput="filter=this.value.toLowerCase();document.querySelector(&quot;.procBody&quot;).scrollTop=0;processTable()">'+round('pause','Pausa o riprendi', 'pauseLive()')+'</div><div class="procHead"></div><div class="procBody"></div></section>'
 filter='';frozen=false
 $('.procBody').onscroll=()=>{closeMenu();drawProcesses()}
 newProcessWindow=true
 dashboard();processTable();mac('watch');mac('ps','ps')
}
function pauseLive(){
 frozen=!frozen;$('.toolbar button').innerHTML=icon(frozen?'play':'pause')
 if(frozen)mac('stop');else{mac('watch');mac('ps','ps')}
 processTable()
}
function sortProc(k){$('.procBody').scrollTop=0;direction=procSort===k?-direction:k==='name'?1:-1;procSort=k;processTable()}
function processTable(){
 if(!$('.procBody'))return
 const list=(cache.ps||[]).filter(p=>(p.name+' '+p.pid).toLowerCase().includes(filter)).sort((a,b)=>Number(pinned.has(b.pid))-Number(pinned.has(a.pid))||direction*(procSort==='name'?a.name.localeCompare(b.name):a[procSort]-b[procSort]))
 $('#count').innerHTML='<span>'+list.length+(frozen?' · In pausa':'')+'</span>'
 $('.procHead').innerHTML=Object.entries({name:'Nome',memory:'Memoria',cpu:'CPU',power:'Energia',pid:'PID'}).map(([k,t])=>btn(t+(procSort===k?(direction<0?' ↓':' ↑'):''),"sortProc('"+k+"')",'')).join('')
 procList=list
 drawProcesses(true)
}
let procList=[],procStart=-1,newProcessWindow=true
function drawProcesses(force=false){
 const body=$('.procBody')
 if(!body)return
 const height=28,from=Math.max(0,Math.floor(body.scrollTop/height)-6)
 if(!force&&!newProcessWindow&&from===procStart)return
 newProcessWindow=false;procStart=from
 const visibleRows=procList.slice(from,from+Math.ceil(body.clientHeight/height)+13)
 const used=p=>Number(p.cpu)>0||Number(p.power)>0
 const load=p=>'<i class="processLoad '+(used(p)?'using':'idle')+'" aria-hidden="true" style="--load:'+Math.min(100,Math.max(used(p)?14:0,Number(p.cpu)||0))+'%"></i>'
 const html=visibleRows.map(p=>`<div class="proc"><span>${(icons[p.iconKey]||icons[p.pid])?'<img alt="" src="data:image/png;base64,'+(icons[p.iconKey]||icons[p.pid])+'">':icon('cpu')}<b>${pinned.has(p.pid)?"◆ ":""}${esc(p.name)}</b></span><span>${memoryUnits(p.memory)}</span><span class="procCPU" title="${used(p)?'Attività CPU o energia rilevata':'Nessuna attività CPU o energia rilevata'}">${load(p)}<b>${num(p.cpu,1)}%</b></span><span>${p.power<0?'—':num(p.power,1)}</span><span>${p.pid}<button title="Dettagli processo" onclick="inspectProc(this,${p.pid})">···</button></span></div>`).join('')||'<div class="empty">'+(cache.ps?'Nessun processo trovato':'Lettura processi…')+'</div>'
 body.innerHTML='<div style="height:'+from*height+'px"></div>'+html+'<div style="height:'+Math.max(0,procList.length-from-visibleRows.length)*height+'px"></div>'
}
window.addEventListener('resize',()=>drawProcesses(true))
const accessoryPaths={
 laptop:'M4 5h16v12H4zM2 19h20',
 buds:'M9 10a3 3 0 1 0-5-2v8a1.5 1.5 0 0 0 3 0v-4h2zM15 10a3 3 0 1 1 5-2v8a1.5 1.5 0 0 1-3 0v-4h-2z',
 headphones:'M4 14v-3a8 8 0 0 1 16 0v3M4 13h3v7H4zM17 13h3v7h-3z',
 phone:'M8 3h8v18H8zM11 18h2',
 tablet:'M5 3h14v18H5zM11 18h2',
 watch:'M8 7l1-4h6l1 4M8 17l1 4h6l1-4M7 7h10v10H7z',
 mouse:'M7 10a5 5 0 0 1 10 0v4a5 5 0 0 1-10 0zM12 5v5',
 keyboard:'M3 7h18v10H3zM6 10h1m3 0h1m3 0h1m3 0h1M8 14h8',
 trackpad:'M3 6h18v12H3zM4 15h16',
 bluetooth:'M6 7l12 10-6 4V3l6 4L6 17'
}
function accessoryGlyph(name,parts){
 const n=name.toLowerCase()
 if(/airpods max|beats|headphones/.test(n))return 'headphones'
 if(/airpods|earbuds/.test(n)||parts.some(p=>/^(left|right|case)$/i.test(p.label)))return 'buds'
 if(/iphone|ipod/.test(n))return 'phone'
 if(/ipad/.test(n))return 'tablet'
 if(/watch/.test(n))return 'watch'
 if(/mouse/.test(n))return 'mouse'
 if(/keyboard|tastiera/.test(n))return 'keyboard'
 if(/trackpad/.test(n))return 'trackpad'
 if(/macbook/.test(n))return 'laptop'
 return 'bluetooth'
}
function accessoryParts(battery){
 return Array.from(String(battery??'').matchAll(/(?:^|,)\s*([^%,\d]*?)\s*(\d{1,3})\s*%/g),([,label,value])=>({label:label.trim(),value:Number(value)})).filter(p=>p.value<=100)
}
function batteryDevices(b){
 const labels={main:'Batteria',left:'Sinistra',right:'Destra',case:'Custodia'}
 const ring=(name,glyph,n,detail)=>'<span class="device" title="'+esc(name+' · '+detail)+'" aria-label="'+esc(name+' · '+detail)+'" style="--pct:'+Math.max(0,Math.min(100,n))+'%"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="'+accessoryPaths[glyph]+'"/></svg></span>'
 const devices=(live.bluetooth||[]).filter(d=>d.connected).flatMap(d=>{
  const parts=accessoryParts(d.battery)
  if(!parts.length)return [ring(d.name,accessoryGlyph(d.name,parts),0,'Batteria non disponibile')]
  const primary=parts.find(p=>/^(main)?$/i.test(p.label))
  const ears=parts.filter(p=>/^(left|right)$/i.test(p.label))
  const level=primary?.value??Math.min(...(ears.length?ears:parts).map(p=>p.value))
  const detail=parts.map(p=>(p.label?(labels[p.label.toLowerCase()]??p.label)+' ':'')+num(p.value)+'%').join(' · ')
  return [ring(d.name,accessoryGlyph(d.name,parts),level,detail)]
 })
 return '<div class="devices" aria-label="Batterie">'+(b&&Number.isFinite(b.percent)?ring('Mac','laptop',b.percent,num(b.percent)+'%'):'')+devices.join('')+'</div>'
}
const pinned=new Set()
const processRoles={
 WindowServer:'Compone finestre, animazioni e contenuti visualizzati sullo schermo per tutte le app. È un servizio di macOS che resta attivo mentre usi la sessione grafica.',
 kernel_task:'Rappresenta attività del kernel, il cuore di macOS. Resta in esecuzione per gestire memoria, dispositivi e risorse del sistema.',
 launchd:'È il gestore dei servizi di macOS. Avvia e tiene disponibili i servizi di sistema e della sessione quando servono.',
 Finder:'Gestisce Scrivania e finestre dei file. Di solito rimane aperto durante la sessione, anche quando non vedi finestre del Finder.',
 Dock:'Gestisce il Dock e parte dell’interfaccia di macOS, tra cui Mission Control. Resta attivo durante la sessione.',
 bluetoothd:'Gestisce Bluetooth e le connessioni con gli accessori; può restare attivo anche senza un accessorio collegato.',
 coreaudiod:'Gestisce entrate, uscite e instradamento audio. Rimane disponibile anche quando non stai riproducendo audio.',
 mds:'Gestisce l’indice di Spotlight. Può usare più risorse mentre aggiorna l’indice dei file.',
 mds_stores:'Legge e aggiorna gli archivi dell’indice di Spotlight.',
 mdworker_shared:'Aiuta Spotlight a indicizzare il contenuto e i metadati dei file.'
}
function processExplanation(p,parent){
 const path=String(p.path??'')
 if((path.startsWith('/System/Library/')||path.startsWith('/usr/libexec/')||
     p.name==='kernel_task'&&p.pid===0||p.name==='launchd'&&p.pid===1)&&Object.hasOwn(processRoles,p.name))return processRoles[p.name]
 const match=path.match(/(?:^|\/)([^/]+)\.app(?:\/|$)/i)
 if(match){
  const app=match[1]
  return p.name===app
    ? 'È il processo principale di '+app+'. Può essere attivo anche se non ha una finestra aperta.'
    : 'Fa parte di '+app+'. È un processo separato dell’app; può servire per contenuti, grafica o altre attività in background. Il nome non basta per sapere quale operazione sta svolgendo ora.'
 }
 if(parent&&parent.pid!==1)return 'Risulta avviato da '+parent.name+'. macOS non mostra il motivo preciso per cui quel processo lo ha avviato.'
 if(parent?.pid===1)return 'Risulta gestito da launchd. Può essere un servizio di sistema o di un’app che parte in background; da questo dato non si può stabilire il motivo esatto.'
 return 'Non è possibile collegarlo con certezza a un’app o a un servizio noto. macOS non ha fornito un processo di origine identificabile in questo campione.'
}
let lastProcessMenu=null
function inspectProc(anchor,id){
 const p=procList.find(p=>p.pid===id)
 if(!p)return
 lastProcessMenu={row:{...p},parent:(cache.ps??[]).find(r=>r.pid===p.parent)}
 const action=(label,key)=>btn(label,"processAction("+id+",'"+key+"')",'')
 popup(anchor,action(pinned.has(id)?'Sblocca riga':'Fissa riga','pin')+action('Perché è in esecuzione?','info')+action('Mostra nel Finder','finder')+'<hr>'+action('Copia nome processo','name')+action('Copia PID','pid'))
}
function processAction(id,key){
 const rows=cache.ps??[]
 const current=rows.find(p=>p.pid===id)
 const snapshot=lastProcessMenu?.row.pid===id?lastProcessMenu:null
 closeMenu()
 if(key==='info'){
  const p=snapshot?.row??current
  if(!p)return notify('Processo non più presente')
  const parent=snapshot?snapshot.parent:rows.find(r=>r.pid===p.parent)
  const fields=[
   ['PID',String(p.pid)+' · identificativo del processo'],
   ['Avviato da',parent?parent.name+' (PID '+parent.pid+')':'Non disponibile'],
   ['Uso rilevato',memoryUnits(p.memory)+' RAM · CPU '+num(p.cpu,1)+'%'],
   ['Percorso',p.path||'Non disponibile']
  ]
  dialog.innerHTML='<h2>'+esc(p.name)+'</h2><section class="processAbout"><p>'+esc(processExplanation(p,parent))+'</p><dl>'+fields.map(([name,value])=>'<dt>'+name+'</dt><dd>'+esc(value)+'</dd>').join('')+'</dl></section><div class="actions">'+btn('Chiudi','dialog.close()','secondary')+'</div>'
  if(!dialog.open)dialog.showModal()
  return
 }
 if(!current||snapshot&&current.path!==snapshot.row.path)return notify('Processo non più presente')
 if(key==='pin'){
  if(pinned.has(id))pinned.delete(id)
  else{pinned.add(id);$('.procBody').scrollTop=0}
  processTable();return
 }
 mac('process',key,[id])
}
