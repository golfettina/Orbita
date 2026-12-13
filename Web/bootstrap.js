(() => {
 const en=window.orbitaLang==='en'
 document.documentElement.lang=en?'en':'it'
 if(en){
  const copy={brand:'Orbita tools',activity:'History and Trash',guideBack:'Back',guideNext:'Next'}
  for(const [id,value] of Object.entries(copy)){
   const el=id==='brand'?document.querySelector('.brand'):document.getElementById(id)
   if(el.hasAttribute('aria-label'))el.setAttribute('aria-label',value)
   if(el.hasAttribute('title'))el.title=value
   if(!el.hasAttribute('aria-label'))el.textContent=value
  }
  document.querySelector('#guideCard .guideMeta button').setAttribute('aria-label','Close guide')
  document.querySelector('#guideDetails summary').textContent='Scoring details'
 }
 for(const name of ['status','sections','app','reports','activity','health-criteria','help']){
  document.write('<script src="'+(en?'en/':'')+name+'.js"><\/script>')
 }
})()
