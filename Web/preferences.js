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

let updateSettingsState={configured:false,canCheck:false,autoCheck:false,autoInstall:false,canAutoInstall:false}
function updatesMarkup(en){
 const l=en?{
  title:'Orbita updates',check:'Check for Updates…',autoCheck:'Check automatically',
  autoCheckInfo:'Orbita checks its official update channel in the background.',
  autoInstall:'Download and install automatically',
  autoInstallInfo:'Optional. Verified Orbita updates are installed when the app can safely restart.'
 }:{
  title:'Aggiornamenti di Orbita',check:'Controlla aggiornamenti…',autoCheck:'Controlla automaticamente',
  autoCheckInfo:'Orbita controlla il suo canale ufficiale in background.',
  autoInstall:'Scarica e installa automaticamente',
  autoInstallInfo:'Facoltativo. Gli aggiornamenti verificati di Orbita si installano quando l’app può riavviarsi.'
 }
 const setting=(id,op,title,info)=>'<label class="prefRow"><div><strong>'+title+'</strong><small>'+info+'</small></div><input id="'+id+'" type="checkbox" disabled onchange="mac(&quot;'+op+'&quot;,this.checked?&quot;on&quot;:&quot;off&quot;)"></label>'
 return '<div class="updatePrefs"><h3>'+l.title+'</h3>'+
 setting('orbitaAutoCheck','setOrbitaAutoCheck',l.autoCheck,l.autoCheckInfo)+
 setting('orbitaAutoInstall','setOrbitaAutoInstall',l.autoInstall,l.autoInstallInfo)+
 '<div class="updateStatus"><p id="orbitaInstalledVersion"></p><p id="orbitaUpdateState" role="status"></p></div>'+
 '<div class="updateActions"><button type="button" class="secondary" id="checkOrbitaNow" onclick="mac(&quot;checkOrbitaUpdates&quot;)">'+l.check+'</button></div></div>'
}
function receiveUpdateSettings(value){
 updateSettingsState=value
 renderUpdateSettings()
}
function renderUpdateSettings(){
 const autoCheck=document.getElementById('orbitaAutoCheck')
 if(!autoCheck)return
 const v=updateSettingsState,en=window.orbitaLang==='en',autoInstall=document.getElementById('orbitaAutoInstall')
 autoCheck.checked=!!v.autoCheck
 autoCheck.disabled=!v.configured&&!v.discovery
 autoInstall.checked=!!v.autoInstall
 autoInstall.disabled=!v.configured||!v.canAutoInstall
 document.getElementById('checkOrbitaNow').disabled=(!!v.configured||!!v.discovery)&&!v.canCheck
 document.getElementById('orbitaInstalledVersion').textContent=(en?'Orbita version: ':'Versione Orbita: ')+(v.version??'—')
 const state=document.getElementById('orbitaUpdateState')
 state.hidden=v.configured&&v.canCheck
 const discovery = v.discoveryStatus==='checking'?(en?'Checking GitHub…':'Controllo GitHub…'):
  v.discoveryStatus==='none'?(en?'No stable releases yet.':'Non ci sono ancora release stabili.'):
  v.discoveryStatus==='current'?(en?'No newer stable release.':'Nessuna release stabile più recente.'):
  v.discoveryStatus==='available'?(en?'Available on GitHub: ':'Disponibile su GitHub: ')+v.latestVersion:
  v.discoveryStatus==='failed'?(en?'Could not check GitHub.':'Controllo GitHub non riuscito.'):''
 state.textContent=!v.configured
  ?[discovery,en?'Automatic installation requires a signed update channel.':'L’installazione automatica richiede un canale di aggiornamento firmato.'].filter(Boolean).join(' ')
  :!v.canCheck?(en?'The update checker is busy.':'Il controllo aggiornamenti è in corso.'):''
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
