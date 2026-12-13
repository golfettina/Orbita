const statusGuide=[
 ['.tile.health','Salute del Mac','Parte da 100. Mole toglie punti per carico, disco pieno o condizioni come surriscaldamento e batteria usurata. Non è una diagnosi.'],
 ['.tile.cpu','CPU','La percentuale indica quanto stanno lavorando tutti i core. Le barre li mostrano uno per uno; il carico medio riguarda l’ultimo minuto.'],
 ['.tile.gpu','GPU','Mostra quanta potenza grafica è in uso. Il grafico segue le ultime letture; un trattino indica che il dato non è disponibile.'],
 ['.tile.ram','Memoria RAM','Mostra quanta RAM è occupata. Guarda anche la pressione: «Attenzione» o «Critica» indica che la memoria scarseggia. Lo swap è spazio su disco usato come memoria.'],
 ['.tile.power','Batteria e accessori','La carica indica quanto resta adesso; la salute, quanta capacità rimane rispetto a quando la batteria era nuova. Le icone mostrano gli accessori rilevati.'],
 ['.tile.disk','Spazio disponibile','Somma lo spazio già libero e quello che macOS può recuperare. Clicca la scheda per vedere le due cifre separate.'],
 ['.tile.network','Rete','Mostra quanti dati entrano (download) ed escono (upload) al secondo sull’interfaccia attiva. Il grafico segue il download.'],
 ['.tile.temp','Temperatura','Mostra il sensore che Orbita riesce a leggere. Il picco è la temperatura più alta rilevata negli ultimi cinque minuti.'],
 ['.procHead button:last-child','Processi e PID','Il PID è il numero che identifica un processo mentre gira. La barra si accende quando rileva attività; «Energia» è un indice, non una misura in watt.']
]
const sectionGuide={
 clean:['Pulizia',[['Spazio esaminato e selezionato','La scansione cerca cache, log e installer. Il totale «Selezionati» somma solo le voci spuntate; «Consigliati» salta voci in uso o protette.']]],
 ai:['Strumenti IA',[['Cosa viene contato','Somma le cache e i log riconosciuti per nome, come ChatGPT e Claude. Non cerca modelli o documenti nell’intero Mac.']]],
 installer:['Installer',[['Cosa viene contato','Somma i DMG, PKG e MPKG in Download. Non verifica se sono già stati usati.']]],
 apps:['App',[['Dimensione delle app','Mostra lo spazio dei pacchetti nelle cartelle Applicazioni. Cache e altri dati sono separati e si aggiungono al totale solo se li selezioni.']]],
 updates:['Aggiornamenti',[['App elencate','Mostra le app con una ricevuta del Mac App Store e la versione installata. Per sapere se c’è un aggiornamento, apri lo Store.']]],
 login:['Avvio',[['Agenti elencati','Mostra i file LaunchAgents del Mac e dell’utente. Essere nella lista non significa che il servizio sia attivo.']]],
 residue:['Residui',[['Cosa viene segnalato','Cache o log che macOS non riesce ad associare a un’app installata. Controlla prima di rimuoverli.']]],
 optimize:['Ottimizza',[['Interventi previsti','Il numero conta solo i controlli in cui Mole prevede una modifica. Quelli già a posto, saltati o non disponibili non contano.']]],
 deep:['Pulizia profonda',[['Spazio recuperabile','È la stima di Mole prima dell’esecuzione. Non dipende dalle spunte della scansione rapida.']]],
 purge:['Progetti',[['Spazio recuperabile','Mole stima lo spazio dei file generati dagli strumenti di sviluppo, non quello di tutti i tuoi progetti.']]],
 slim:['App universali',[['Spazio recuperabile','Somma solo il codice Intel rimovibile dalle app spuntate, non l’intera dimensione delle app.']]],
 disk:['Analizza',[['Dimensione e percentuale','La mappa usa lo spazio occupato dai file accessibili. Ogni percentuale è la quota sul totale visibile a quel livello; se filtri, il totale cambia.']]]
}
const healthLimits=[
 ['CPU, RAM, disco','Perdono punti oltre il 50%, 70% e 80% rispettivamente. La RAM del punteggio può differire dalla scheda Memoria.'],
 ['Altre detrazioni','Pressione memoria alta, CPU oltre 65 °C, uso intenso del disco, batteria usurata e oltre 7 giorni senza riavvio.'],
 ['SMART','Se il disco segnala un guasto, il punteggio scende a un massimo di 44 prima delle altre detrazioni.']
]
function currentHelpKey(){
 if(current==='disk')return 'disk'
 if(current==='apps')return ['updates','login','residue'].includes(appTab)?appTab:'apps'
 if(current==='optimize'||view==='optimize')return 'optimize'
 if(view==='purge'||view==='projectStart')return 'purge'
 if(view==='slim')return 'slim'
 if(view==='clean')return 'deep'
 if(installerOnly)return 'installer'
 if(aiOnly)return 'ai'
 return 'clean'
}
const healthSignals={
 'High CPU':'CPU alta','High Memory':'RAM molto usata','Memory Pressure':'pressione memoria elevata',
 'Critical Memory':'pressione memoria critica','Disk Almost Full':'disco quasi pieno','Disk SMART Failing':'avviso SMART del disco',
 'Overheating':'temperatura CPU alta','Heavy Disk IO':'molta attività del disco',
 'Battery Service Soon':'batteria da verificare','Restart Recommended':'riavvio consigliato'
}
function healthNotes(raw){
 return (String(raw??'').split(':')[1]||'').split(',').map(s=>healthSignals[s.trim()]).filter(Boolean)
}
let guideIndex=0, guideFrame=0
function showPageHelp(){
 closeMenu()
 if(current!=='status'){
  const [title,rows]=sectionGuide[currentHelpKey()]??sectionGuide.clean
  dialog.innerHTML='<section class="sectionCriteria"><h2>Guida · '+esc(title)+'</h2>'+rows.map(([heading,detail])=>'<h3>'+esc(heading)+'</h3><p>'+esc(detail)+'</p>').join('')+'<div class="actions">'+btn('Chiudi','dialog.close()','secondary')+'</div></section>'
  dialog.showModal()
  return
 }
 const el=$('#pageGuide')
 if(el.open)return
 guideIndex=0
 $('#guideDetails').open=false
 el.showModal()
 paintGuide(true)
}
function guideStep(delta){
 const i=guideIndex+delta
 if(i<0)return
 if(i>=statusGuide.length){$('#pageGuide').close();return}
 guideIndex=i
 $('#guideDetails').open=false
 paintGuide(true)
}
function scheduleGuide(){
 if(!$('#pageGuide')?.open || guideFrame)return
 guideFrame=requestAnimationFrame(()=>{guideFrame=0;paintGuide()})
}
function paintGuide(focus=false){
 const el=$('#pageGuide')
 if(!el.open)return
 const [selector,title,description]=statusGuide[guideIndex]
 const target=$(selector)
 const card=$('#guideCard')
 $('#guideCount').textContent='Guida a Stato · '+(guideIndex+1)+' di '+statusGuide.length
 $('#guideTitle').textContent=title
 const notes=guideIndex===0?healthNotes(live.health_score_msg):[]
 $('#guideDescription').textContent=description
 $('#guideSignals').hidden=!notes.length
 $('#guideSignals').textContent=notes.length?'Segnalati ora: '+notes.join(', ')+'.':''
 const details=$('#guideDetails')
 details.hidden=guideIndex!==0
 if(guideIndex===0&&details.open){
  const values=healthBreakdown(live.moleHealthInput,live.health_score)
  const changed=values?.filter(([,points])=>points>0)
  const dynamic=!values?(Number.isInteger(live.health_score)?'Dettaglio punti del campione non verificabile.':'In attesa del primo campione.'):
   !changed.length?'Nessuna detrazione in questo campione.':'Detrazioni del campione:'
  const html='<p>'+dynamic+'</p>'+(changed?.length?'<dl>'+changed.map(([label,points,value])=>'<dt>'+esc(label)+'</dt><dd>−'+num(points,2)+' · '+esc(value)+'</dd>').join('')+'</dl>':'')+
   '<dl>'+healthLimits.map(([label,value])=>'<dt>'+esc(label)+'</dt><dd>'+esc(value)+'</dd>').join('')+'</dl>'
  const output=$('#guideDetailRows')
  if(output.innerHTML!==html){const y=output.scrollTop;output.innerHTML=html;output.scrollTop=y}
 }
 $('#guideBack').disabled=guideIndex===0
 $('#guideNext').textContent=guideIndex===statusGuide.length-1?'Fine':'Avanti'
 const r=target?.getBoundingClientRect()
 const hole=$('#guideHole'),line=$('#guideArrow')
 const w=innerWidth,h=innerHeight,cw=card.offsetWidth,ch=card.offsetHeight
 const clamp=(n,lo,hi)=>Math.max(lo,Math.min(n,hi))
 if(!r||!r.width||!r.height){
  hole.hidden=true;line.style.display='none'
  card.style.left=(w-cw)/2+'px';card.style.top=(h-ch)/2+'px'
 }else{
  hole.hidden=false;line.style.display=''
  const pad=4,gap=23,edge=12,l=r.left-pad,t=r.top-pad,rr=r.right+pad,b=r.bottom+pad
  const mx=(l+rr)/2,my=(t+b)/2
  Object.assign(hole.style,{left:l+'px',top:t+'px',width:(rr-l)+'px',height:(b-t)+'px'})
  let x=clamp(mx-cw/2,edge,w-cw-edge),y,sx,sy,ex,ey
  if(b+gap+ch+edge<=h){
   y=b+gap;sx=clamp(mx,x+18,x+cw-18);sy=y;ex=mx;ey=b+2
  }else if(t-gap-ch>=edge){
   y=t-gap-ch;sx=clamp(mx,x+18,x+cw-18);sy=y+ch;ex=mx;ey=t-2
  }else{
   const right=rr+gap+cw+edge<=w
   x=clamp(right?rr+gap:l-gap-cw,edge,w-edge-cw)
   y=clamp(my-ch/2,edge,h-edge-ch)
   sx=right?x:x+cw;sy=clamp(my,y+18,y+ch-18);ex=right?rr+2:l-2;ey=my
  }
  card.style.left=x+'px';card.style.top=y+'px'
  line.setAttribute('d','M'+sx+' '+sy+' L'+ex+' '+ey)
 }
 if(focus)$('#guideTitle').focus()
}
window.addEventListener('resize',scheduleGuide)
document.addEventListener('keydown',e=>{
 if(!$('#pageGuide')?.open)return
 if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
  e.preventDefault();guideStep(e.key==='ArrowRight'?1:-1)
 }
})

document.querySelector?.('#guideDetails')?.addEventListener('toggle',scheduleGuide)
