// Analizza folder history never records sections or executes file actions.
const orbitaHistory = (() => {
 const entries=[]; let cursor=-1, restoring=null, origin=-1
 function record(entry) {
  if(restoring!==null&&restoring===entry){restoring=null;return}
  if(entries[cursor]===entry)return
  restoring=null
  entries.splice(cursor+1,entries.length,entry)
  if(entries.length>100)entries.shift()
  cursor=entries.length-1
 }
 function target(step){return restoring!==null?undefined:entries[cursor+step]}
 function take(step){
  const next=target(step)
  if(next===undefined)return
  origin=cursor;cursor+=step
  restoring=next
  return next
 }
 function reject(){
  if(restoring===null)return
  entries.splice(cursor,1);cursor=origin-(cursor<origin?1:0)
  restoring=null
 }
 return {record,target,take,reject}
})()
let orbitaDiskRoute=''
function rememberOrbitaPage() {
 if(current!=='disk'||!cache.disk)return
 orbitaHistory.record(orbitaDiskRoute)
 syncDiskHistoryControls()
}
function canSwipeOrbita(){
 return current==='disk'&&view==='disk'&&!!cache.disk&&!pending.has('disk')&&
 !applying&&!dialog.open&&!drawer.open&&!$('#pageGuide')?.open&&!$('.popup')
}
function restoreOrbitaDisk(route){
 if(cache.disk&&orbitaDiskRoute===route){
  diskView();rememberOrbitaPage();return
 }
 clearDiskHover()
 pending.add('disk');syncDiskHistoryControls()
 window.webkit.messageHandlers.mac.postMessage({op:'list',key:'disk',ids:[],diskLocation:route})
}
function moveOrbitaHistory(step){
 if(!canSwipeOrbita())return
 const target=orbitaHistory.take(step)
 if(target===undefined)return
 restoreOrbitaDisk(target)
}
function syncDiskHistoryControls(){
 const enabled=current==='disk'&&!pending.has('disk')
 for(const [id,step] of [['diskBack',-1],['diskForward',1]]){
  const button=document.getElementById(id)
  if(button)button.disabled=!enabled||orbitaHistory.target(step)===undefined
 }
}
let swipeBadge
window.orbitaPageSwipe=(phase,value)=>{
 if(!swipeBadge){
  swipeBadge=document.createElement('div')
  swipeBadge.id='pageSwipeBadge';swipeBadge.setAttribute('aria-hidden','true')
  document.body.append(swipeBadge)
 }
 const step=phase==='finish'?value:value>0?-1:1
 if(phase==='preview'&&canSwipeOrbita()&&orbitaHistory.target(step)!==undefined){
  const side=step===-1?'left':'right'
  if(swipeBadge.dataset.side!==side)swipeBadge.innerHTML=icon(step===-1?'back':'arrow')
  swipeBadge.dataset.side=side
  const p=Math.min(1,Math.abs(value))
  swipeBadge.style.setProperty('--swipe-x',((side==='left'?-1:1)*(1-p)*25)+'px')
  swipeBadge.style.setProperty('--swipe-a',String(Math.min(1,p*2)))
  swipeBadge.classList.toggle('ready',Math.abs(value)>=1)
  swipeBadge.classList.add('visible')
  return
 }
 swipeBadge.classList.remove('visible')
 if(phase==='finish')moveOrbitaHistory(value)
}
document.addEventListener('keydown',e=>{
 if(e.metaKey&&!e.altKey&&!e.shiftKey&&(e.key==='['||e.key===']')&&canSwipeOrbita()&&!e.target?.closest?.('input,textarea,[contenteditable=true]')){
  const step=e.key==='['?-1:1
  if(orbitaHistory.target(step)!==undefined){e.preventDefault();moveOrbitaHistory(step)}
 }
})

