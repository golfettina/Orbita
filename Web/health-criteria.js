// Explanatory reconstruction of Mole status 1.77.0. The official score is
// always the value from status-go, never this reconstruction.
function healthBreakdown(raw,official){
 if(!raw||!Number.isInteger(official))return null
 const {cpu,ram,pressure,disks,temperature,io,batteries,uptime}=raw
 if(![cpu,ram,temperature,io,uptime].every(Number.isFinite)||!Array.isArray(disks)||!Array.isArray(batteries)||
    !disks.every(d=>Number.isFinite(d?.used_percent))||!batteries.every(b=>Number.isFinite(b?.capacity)&&Number.isFinite(b?.cycle_count)))return null
 const ramp=(x,start,high,max)=>x<=start?0:x>high?max*(x-start)/(100-start):max/2*(x-start)/(high-start)
 const service=new Set(['check battery','permanent battery failure','service recommended','service battery','replace soon','replace now'])
 const use=disks[0]?.used_percent??0
 const rows=[
  ['CPU',ramp(cpu,50,85,30),num(cpu,1)+'%'],
  ['RAM',ramp(ram,70,88,25),num(ram,1)+'%'],
  ['Pressione memoria',pressure==='critical'?15:pressure==='warn'?5:0,({critical:'Critica',warn:'Attenzione',normal:'Normale'})[pressure]??'Non rilevata'],
  ['Disco',ramp(use,80,93,20),disks.length?num(use,1)+'% occupato':'Non rilevato']
 ]
 let score=100
 for(const [,points] of rows)score-=points
 if(disks.some(x=>x.smart_status==='failing')){
  rows.push(['SMART del disco',Math.max(0,score-44),'Limite a 44'])
  score=Math.min(score,44)
 }
 const battery=batteries.some(b=>service.has(String(b.health??'').trim().toLowerCase())||b.capacity>0&&b.capacity<60)?5
  :batteries.some(b=>b.cycle_count>1000||b.capacity>0&&b.capacity<80)?2:0
 const more=[
  ['Temperatura CPU',Math.max(0,Math.min(15,15*(temperature-65)/20)),temperature>0?num(temperature,1)+' °C':'Non rilevata'],
  ['Attività del disco',Math.max(0,Math.min(10,10*(io-50)/100)),num(io,1)+' MB/s lettura + scrittura'],
  ['Usura batteria',battery,batteries.length?(battery===5?'Assistenza o capacità sotto 60%':battery===2?'Capacità sotto 80% o oltre 1.000 cicli':'Nessuna detrazione'):'Non rilevata'],
  ['Dall’ultimo avvio',uptime>14*86400?3:uptime>7*86400?1:0,num(uptime/86400,1)+' giorni']
 ]
 for(const [,points] of more)score-=points
 return Math.trunc(Math.max(0,Math.min(100,score)))===official?[...rows,...more]:null
}
