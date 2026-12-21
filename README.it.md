<p align="center"><img src="docs/images/icon.png" width="88" alt="Icona di Orbita"></p>
<h1 align="center">Orbita</h1>
<p align="center">Scopri cosa occupa spazio, scegli cosa rimuovere e tieni d’occhio il tuo Mac.</p>
<p align="center"><a href="#per-iniziare">Per iniziare</a> · <a href="#barra-dei-menu">Barra dei menu</a> · <a href="CHANGELOG.md">Novità</a> · <a href="docs/UPDATES.md">Aggiornamenti</a> · <a href="README.md">English</a></p>

![Schermata Pulizia di Orbita, con le categorie esaminate dalla scansione](docs/images/cleanup.png)

Orbita è un’app macOS gratuita e indipendente per pulire il Mac, analizzare lo spazio e monitorare il sistema. Ha una propria interfaccia e integra componenti della [CLI open source di Mole](https://github.com/tw93/Mole). Non è l’app ufficiale Mole for Mac.

| Sezione | Cosa puoi fare |
| --- | --- |
| **Pulizia** | Esamina cache, registri e installer. Controlla i percorsi e scegli cosa spostare nel Cestino. |
| **App** | Esamina le app installate e i file associati. Scegli quali includere nella rimozione. |
| **Ottimizza** | Vedi in anteprima le operazioni di manutenzione supportate e consulta il rapporto dopo averle applicate. |
| **Analizza** | Esplora la mappa dello spazio nelle aree selezionate del disco. |
| **Stato** | Monitora CPU, GPU, memoria, disco, rete e processi. Batteria e temperature dipendono dall’hardware. |

In Analizza, scorri orizzontalmente con due dita o usa le frecce per tornare avanti o indietro tra le cartelle. Il gesto non cambia sezione. Passa il puntatore su un elemento per vederne la dimensione. Usa ⇧-clic per un intervallo o ⌘-clic per singoli elementi, poi il menu contestuale per spostare la selezione nel Cestino dopo la conferma.

## Per iniziare

**Testata su Apple silicon (M4).** Il supporto Intel e la versione minima di macOS non sono stati verificati. Al primo avvio Orbita sceglie l’italiano se è la prima lingua di sistema, altrimenti l’inglese. La lingua si può cambiare nelle impostazioni.

Non è ancora disponibile un installer pubblico. Per una build locale, segui la [guida alla compilazione](docs/BUILD.md). Se hai già uno ZIP di Orbita di provenienza verificata, estrailo, trascina **Orbita.app** in **Applicazioni** e apri quella copia. Non serve installare Mole o Homebrew a parte.

**Vuoi farlo con un assistente?** Copia questo messaggio:

> Aiutami a installare Orbita seguendo le istruzioni ufficiali del file llms.txt di questo repository. Verifica prima fonte e build. Chiedimi conferma per i permessi di macOS e fermati dopo aver aperto Orbita, senza avviare pulizie.

La [guida per gli assistenti](llms.txt) spiega anche come procedere se non c’è una build pubblica.

## Barra dei menu

Scegli **Aggiungi alla barra dei menu** al primo avvio o attivala in seguito dalle impostazioni di Orbita. Quando acconsenti, Orbita apre Impostazioni di Sistema per completare la configurazione. Se l’icona non compare, chiudi Orbita e riapri la copia in **Applicazioni**. Se usi un’app che riordina le icone, controlla anche quelle nascoste.

<img src="docs/images/menu-bar.png" width="300" alt="Pannello di Orbita con metriche, processi e azioni rapide">

*Schermate di Orbita. I valori e i nomi dei processi nel pannello sono dimostrativi.*

## Sicurezza e privacy

Parti dalla scansione o dall’anteprima. Le operazioni standard mostrano cosa verrà rimosso; la cronologia può ripristinare dal Cestino gli elementi compatibili. Alcune operazioni avanzate non sono reversibili: leggi la conferma e tieni una copia dei file importanti.

Scansioni e monitoraggio avvengono sul Mac. L’accesso completo al disco è facoltativo e serve alle scansioni che leggono percorsi protetti. Il controllo versioni di Mole contatta GitHub, ma non invia risultati delle scansioni e non installa nulla. Vedi [permessi e gestione dei file](docs/SAFETY.md) e [segnalazioni di sicurezza](SECURITY.md).

## Aggiornamenti

Usa **Orbita → Controlla aggiornamenti…** oppure **Impostazioni → Aggiornamenti**. Puoi attivare l’installazione automatica delle release firmate di Orbita. Mole si aggiorna insieme a Orbita, non separatamente. Le build locali senza un feed firmato non si aggiornano da sole. Vedi la [guida agli aggiornamenti](docs/UPDATES.md).

## Contributi e crediti

Per segnalazioni e proposte, leggi [Contributing](CONTRIBUTING.md). Orbita è mantenuta da [@golfettina](https://github.com/golfettina), con licenza [GPL-3.0](LICENSE). Grazie a [tw93 e a chi contribuisce a Mole](https://github.com/tw93/Mole). Vedi [crediti e sorgenti upstream](docs/CREDITS.md).
