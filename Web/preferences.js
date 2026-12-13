function showPreferences(){
 closeMenu()
 const en=window.orbitaLang==='en',lang=window.orbitaPreference??'system'
 const labels=en?{
  title:'Settings',label:'App language',auto:'Same as Mac',note:'Uses Italian if your Mac is set to Italian, English otherwise.',close:'Done',notice:'You can change the language after the current operation finishes.'
 }:{
  title:'Impostazioni',label:'Lingua dell’app',auto:'Come il Mac',note:'Italiano se il Mac è in italiano, inglese negli altri casi.',close:'Fine',notice:'Puoi cambiare lingua al termine dell’operazione.'
 }
 if(applying){notify(labels.notice);return}
 const options=[['system',labels.auto],['it','Italiano'],['en','English']]
 dialog.innerHTML='<section class="preferences"><h2>'+labels.title+'</h2><label class="prefRow"><div><strong>'+labels.label+'</strong><small>'+labels.note+'</small></div><select aria-label="'+labels.label+'" onchange="mac(\'setLanguage\',this.value,[Object.keys(names).indexOf(current)])">'+options.map(([id,label])=>'<option value="'+id+'" '+(lang===id?'selected':'')+'>'+label+'</option>').join('')+'</select></label>'+menuBarOption(en)+updatesMarkup(en)+'<div class="actions">'+btn(labels.close,'dialog.close()','secondary')+'</div></section>'
 if(!dialog.open)dialog.showModal()
 renderUpdateSettings()
 mac('queryUpdateState')
 mac('queryMenuBarEnabled')
}

let updateSettingsState={mode:'automatic',state:'idle'}
function updatesMarkup(en){
 const l=en?['Updates','Check for updates','Automatic','Manual','Check now','Mole releases','Checks stable Mole releases. Orbita installs no Mole files from GitHub.']:
   ['Aggiornamenti','Controllo aggiornamenti','Automatico','Manuale','Controlla ora','Release di Mole','Controlla le release stabili di Mole. Orbita non installa file di Mole da GitHub.']
 return '<div class="updatePrefs"><h3>'+l[0]+'</h3><label class="prefRow"><div><strong>'+l[1]+'</strong><small>'+l[6]+'</small></div><select id="updateMode" aria-label="'+l[1]+'" onchange="mac(\'setUpdateMode\',this.value)"><option value="automatic">'+l[2]+'</option><option value="manual">'+l[3]+'</option></select></label>'+
 '<div class="updateStatus"><p id="moleVersions"></p><p id="moleCheckState" role="status"></p></div><div class="updateActions"><button type="button" class="secondary" id="checkMoleNow" onclick="mac(\'checkMoleUpdates\')">'+l[4]+'</button><button type="button" class="text" onclick="mac(\'openMoleReleases\')">'+l[5]+' ↗</button></div></div>'
}
function receiveUpdateSettings(value){
 updateSettingsState=value
 renderUpdateSettings()
}
function renderUpdateSettings(){
 const select=document.getElementById('updateMode')
 if(!select)return
 const v=updateSettingsState,en=window.orbitaLang==='en'
 select.value=v.mode==='manual'?'manual':'automatic'
 const versions=[(en?'Mole included: ':'Mole incluso: ')+(v.bundled??'—')]
 if(v.latest)versions.push((en?'Latest on GitHub: ':'Ultima su GitHub: ')+v.latest)
 document.getElementById('moleVersions').textContent=versions.join(' · ')
 const messages=en?{
  current:'No newer stable release.',available:'New Mole release. A tested Orbita build is needed to install it.',checking:'Checking GitHub…',limited:'GitHub rate limit reached. Try again later.',unavailable:'Could not check GitHub. Try again later.',idle:'No check yet.'
 }:{
  current:'Non ci sono release stabili più recenti.',available:'Nuova release di Mole. Per installarla serve una build di Orbita verificata.',checking:'Controllo su GitHub…',limited:'Limite di GitHub raggiunto. Riprova più tardi.',unavailable:'Controllo non riuscito. Riprova più tardi.',idle:'Nessun controllo ancora eseguito.'
 }
 const time=v.checked&&new Date(v.checked*1000)
 document.getElementById('moleCheckState').textContent=(messages[v.state]??messages.idle)+(time?' '+(en?'Last check: ':'Ultimo controllo: ')+new Intl.DateTimeFormat(en?'en-US':'it-IT',{dateStyle:'short',timeStyle:'short'}).format(time):'')
 document.getElementById('checkMoleNow').disabled=v.state==='checking'
}

function menuBarOption(en){
 const name=en?'Show in the menu bar':'Mostra nella barra dei menu'
 const help=en?'If the icon is missing, check that macOS allows Orbita in the menu bar.':'Se l’icona non compare, controlla che macOS consenta Orbita nella barra dei menu.'
 const label=en?'Open macOS settings':'Apri Impostazioni di Sistema'
 return '<label class="prefRow prefMenuBar"><strong>'+name+'</strong><input type="checkbox" id="showOrbitaMenuBar" onchange="mac(\'setMenuBarEnabled\',this.checked?\'on\':\'off\')"></label><p id="menuBarPlacementHelp" hidden><small>'+help+' '+btn(label,"mac('openSystemMenuBarSettings')",'text')+'</small></p>'
}
function setMenuBarOption(value){
 const el=document.getElementById('showOrbitaMenuBar'),help=document.getElementById('menuBarPlacementHelp')
 if(el)el.checked=!!value.enabled
 if(help)help.hidden=!value.enabled||!!value.placed
}
