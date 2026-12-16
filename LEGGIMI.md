# Città incrementale: prototipo 1

Prototipo per provare il loop base e iniziare a fissare numeri e curve di costo.
La grafica usa i modelli 3D di Kenney (CC0); se un modello manca, quel pezzo torna a essere un blocco colorato.

## Come aprirlo

1. Scarica **Godot 4.7, versione standard** (non serve la versione .NET) da https://godotengine.org/download/windows/ e scompatta lo zip: non si installa, è un solo file .exe.
2. Scompatta questo progetto in una cartella, per esempio `C:\Giochi\citta-prototipo`.
3. Apri Godot, clicca **Importa**, scegli il file `project.godot` nella cartella, poi **Importa e modifica**.
4. Premi **F5** (o il pulsante ▶ in alto a destra) per avviare il gioco.

Al primo avvio Godot crea la cartella nascosta `.godot/`: è normale.

## Comandi

| Azione | Comando |
|---|---|
| Selezionare o costruire | clic sinistro su un lotto |
| Ruotare la telecamera | Q / E, oppure tasto destro tenuto premuto e trascinare |
| Zoom | rotellina |
| Spostare la vista | WASD o frecce |
| Costruire strade | scegli Strada, poi tieni premuto e trascina |
| Togliere strade | pulsante Ruspa, poi clic o trascina (rimborso completo) |
| Vista a colori (felicità, energia, collegamenti) | V o pulsante Vista |
| Annullare costruzione o spostamento | Esc |
| Mostrare/nascondere il pannello debug (nascosto all'avvio) | F1 |
| Potenziare l'edificio selezionato | U |

## Cosa c'è dentro

- Mappa 20x20 lotti divisa in 4 quartieri da 10x10; si parte con uno, gli altri si comprano con i materiali.
- **Strade**: la città ha un ingresso sul bordo sinistro. Un edificio funziona solo se tocca (lato con lato) una strada collegata all'ingresso; altrimenti si ferma e mostra un punto esclamativo rosso. Una strada si può trasformare in **viale**.
- 5 edifici: Casa, Negozio, Segheria, Centrale, Parco. Ogni tipo di edificio ha 3 rami di potenziamento da 5 gradi, che valgono per tutti gli edifici di quel tipo; ogni ramo completato rende l'edificio più grande (in attesa dei modelli nuovi, uno per ramo).
- **Bonus di disposizione** (numeri in `scripts/balance.gd`):
  - Negozio: +20% per ogni casa raggiungibile entro 4 lotti di strada; -15% per ogni altro negozio entro 2 lotti; +30% se tocca un viale.
  - Segheria: +15% per ogni altra segheria accanto (zona industriale).
  - Case: più felici vicino ai parchi, meno vicino a segherie e centrali.
  - Centrale: dà energia solo agli edifici entro 5 lotti. Anche l'ingresso dà un po' di energia intorno a sé. Fuori dal raggio gli edifici che usano energia rendono il 25%.
  - Isolato: 4 o più edifici uguali attaccati lato con lato rendono +20%.
- **Si vede tutto**: mentre costruisci, i lotti si colorano dal rosso (rende poco o niente) al verde (il lotto migliore) e sopra l'edificio fantasma compare la stima. Selezionando un edificio, il pannello a destra elenca i bonus e i malus attivi. Il tasto V cambia vista: felicità, energia, collegamenti.
- Macchine che girano sulle strade collegate e abitanti che camminano sui marciapiedi (un passante ogni 20 abitanti). Per ora sono forme semplici (testa grande, corpo piccolo), in attesa dei modelli veri.
- Vincoli senza game over: se mancano lavoratori, energia o felicità la produzione scende in proporzione, mai a zero.
- Spostare un edificio è gratis; togliere una strada restituisce quello che è costata.
- **8 minigiochi** (pulsante Minigiochi): Raccolta veloce, Traffico all'incrocio, Collega i tubi, Blackout, Tre in fila al mercato, Piano del quartiere, Foto dal drone, Consegne in bici. Si sbloccano uno alla volta con le monete guadagnate e restano dopo il prestige. Ogni partita costa un gettone (scorta unica, si ricarica col tempo). Premio = minuti della produzione attuale in proporzione al risultato (0-100%). Foto dal drone e Consegne in bici usano la tua città. Esc termina subito una partita.
- Salvataggio automatico ogni 10 secondi e alla chiusura. Produzione offline al 25% per al massimo 4 ore (l'albero prestige le allunga). Un salvataggio della versione precedente non è compatibile: si riparte da zero.

- **Prestige** (pulsante in alto a destra): dopo aver comprato tutti i quartieri della regione puoi fondare una nuova città in un'altra regione. Si riparte da zero, ma si guadagnano punti prestigio (crescono con le monete guadagnate, con rendimenti decrescenti) da spendere in 8 bonus permanenti. 4 regioni con regole diverse: Pianura (normale), Costa (negozi +25% e niente concorrenza, dalla città 2), Montagna (materiali +50%, zona industriale doppia, solo 3 quartieri, dalla città 3), Collina (+10 felicità, isolati da 3, dalla città 4). Ogni nuova città sblocca qualcosa: regioni, minigiochi (alcuni solo dalla città 2, 3, 4 o 5) e alcuni bonus permanenti (dalla città 3 o 4). L'albero si completa in circa 20 ore di gioco. Restano: punti, bonus, minigiochi sbloccati e record.

- **Obiettivi** (in alto a sinistra): 3 compiti alla volta, per esempio "Costruisci 3 edifici: Casa". Il premio è qualche minuto di produzione oppure un gettone. Crescono man mano che ne completi.
- **Traguardi permanenti** (pulsante Traguardi): 12 traguardi; ognuno dà +2% a tutta la produzione per sempre, anche dopo il prestige.

- **Modelli 3D** di Kenney (licenza CC0, uso commerciale permesso; file in `assets/kenney/` con la licenza di ogni pacchetto): case (City Kit Suburban), negozi che diventano grattacieli con 2 rami completi (City Kit Commercial), segherie e centrali eoliche (City Kit Industrial), strade che si collegano da sole e viali con alberi e lampioni (City Kit Roads), abitanti con l'animazione di camminata (Mini Characters), auto, taxi, furgoni e mezzi di soccorso che girano sulle strade (Car Kit). Se un modello manca, quel pezzo torna a essere un blocco colorato.

Non ci sono ancora: modelli per le auto (il City Kit Roads non ne ha), suoni, monumenti delle regioni.

## Dove cambiare i numeri

**Tutti i numeri sono in `scripts/balance.gd`**: costi, crescita dei costi, produzione, sblocchi, premi dei minigiochi, ore offline. Sono valori di partenza da provare, non definitivi.

Per provarli velocemente:

- **Pannello debug** (F1): velocità del tempo x1, x10, x100, pulsanti per aggiungere monete e materiali ("x100 tutto" serve a provare subito il prestige), azzeramento della partita (anche del prestige), moltiplicatori attivi.
- **Registro della curva**: ogni minuto di gioco il prototipo aggiunge una riga al file `curva.csv` (il percorso esatto è scritto nel pannello debug). Si apre con Excel per vedere come crescono monete e materiali.
- **Simulatore**: `tools/simulate.gd` gioca 8 ore da solo con una strategia semplice e senza minigiochi, fa il prestige quando la città smette di crescere, e stampa quando succedono le cose (sblocchi, quartieri, rami di potenziamento completi, prestige). Da un terminale nella cartella del progetto:

  ```
  "C:\percorso\Godot_v4.7-stable_win64_console.exe" --headless --path . --script res://tools/simulate.gd
  ```

  Il file `_console.exe` è incluso nello zip di Godot per Windows. Il risultato finisce anche in `simulazione.csv`.
- **Test di bilanciamento**: `tools/balance_test.gd` fa giocare 7 tipi di giocatore (ottimizzatore, normale, bravo ai minigiochi, due coppie di specializzazioni, chi gioca a sessioni con il gioco chiuso in mezzo, 60 ore di fila) e stampa ritmo delle novità, durata delle città, punti prestigio, quota di monete da minigiochi e offline, e quanto ci mette ogni acquisto a ripagarsi. Si lancia come il simulatore, con `res://tools/balance_test.gd`; per alcuni profili soltanto, aggiungi in fondo `-- normale casual`. Il risultato finisce anche in `bilanciamento.csv`. Ci mette qualche minuto.

## Com'è organizzato il codice

| File | Cosa fa |
|---|---|
| `scripts/balance.gd` | Tutti i numeri e le formule |
| `scripts/economy.gd` | Regole dell'economia (produzione, costi, felicità, energia), senza grafica |
| `scripts/game.gd` | Stato della partita, tempo, salvataggio, offline, gettoni (caricato sempre, nome `Game`) |
| `scripts/city_view.gd` | Disegno 3D della città e clic sui lotti |
| `scripts/camera_rig.gd` | Telecamera inclinata che ruota |
| `scripts/hud.gd` | Interfaccia: barre, pulsanti, pannelli |
| `scripts/minigame_menu.gd` | Elenco dei minigiochi |
| `scripts/minigames/` | I 10 minigiochi; `mg_base.gd` è la parte comune |
| `scripts/objectives.gd` | Obiettivi e traguardi |
| `scripts/prestige_panel.gd` | Finestra del prestige: nuova città e bonus permanenti |
| `scripts/spec_panel.gd` | Finestra delle specializzazioni (skill tree della città) |
| `scripts/models.gd` | Sceglie e sistema i modelli 3D Kenney |
| `scripts/main.gd` | Mette insieme luce, cielo, telecamera, città e interfaccia |
| `scripts/main_menu.gd` | Menu principale (scena `scenes/menu.tscn`, quella che parte per prima) con lo skyline animato; il titolo provvisorio è in `GAME_TITLE` |
| `scripts/settings.gd` | Opzioni (video, interfaccia, telecamera, città, tutorial, audio) salvate in `user://settings.cfg` (caricato sempre, nome `Settings`) |
| `scripts/ui/options_panel.gd` | Finestra delle opzioni a 4 schede, la stessa nel menu principale e in partita |
| `scripts/lang_en.gd` | Traduzioni in inglese |
| `tools/simulate.gd` | Simulatore per le curve |
| `tools/balance_test.gd` | Test di bilanciamento con più tipi di giocatore |
| `scripts/ui/ui_theme.gd` | Tema unico dell'interfaccia (colori, font, forme della guida di stile) e aiuti per finestre, chip e icone (caricato sempre, nome `Ui`) |
| `scripts/ui/icon_data.gd` | Le 56 icone come testo SVG (file generato, non modificarlo a mano) |
| `assets/ui/fonts/` | Font Fredoka e Nunito (licenza SIL OFL, file `OFL-*.txt`) |
| `assets/ui/icons/` | Le 56 icone in SVG, una per file |
| `tools/ui/make_icons.py` | Rigenera icone SVG e `icon_data.gd` da `tools/ui/icons_src.py` (appendice A del brief UI) |
| `scripts/ui/thumbs.gd` | Miniature dei modelli 3D veri per i pulsanti degli edifici e il pannello dell'edificio |
| `tools/ui/comfy/` | Icone "ricche" con ComfyUI: `icon_list.py` (quali icone), `make_refs.py` (immagini di partenza in `refs/`), `run_icons.py` (le manda a ComfyUI sul PC), `postprocess.py` (toglie il fondo e salva in `assets/ui/icons_ai/`) |
| `tools/ui/sprites_src.py` | Appendice B del brief UI: disegni SVG degli sprite dei minigiochi (non ancora usati nel gioco) |

GDScript assomiglia a Python. L'economia è separata dalla grafica di proposito: così il simulatore usa esattamente le stesse regole del gioco.

## Tutorial

Al primo avvio compare un riquadro in alto al centro che spiega il gioco passo per passo (strade, case, negozi, bonus, potenziamenti, obiettivi, vista V, minigiochi, prestige). Alcuni passi vanno avanti da soli quando fai la cosa richiesta. Si può saltare; per rifarlo: F1 → "Rifai il tutorial". Codice: `scripts/tutorial.gd`.

## Menu e lingue

Il gioco parte dal menu principale: Continua, Nuova partita (chiede conferma se c'è una partita salvata, e azzera anche prestige e tutorial), Opzioni, Esci. In partita il pulsante **Menu** in alto a destra apre una tendina: Opzioni, oppure Torna al menu principale (salva prima).

Opzioni (4 schede, ogni modifica vale e si salva subito):
- **Gioco**: lingua (al primo avvio quella del sistema se è l'italiano, altrimenti inglese), tutorial sì/no (spento non compare più, neanche nelle partite nuove; riacceso riprende da dove eri), fumetti dei minigiochi sì/no, abitanti sì/no, auto sì/no, formato numeri (abbreviato 1.25M o scientifico 1.25e6), dimensione interfaccia 80-150%.
- **Video**: finestra / schermo intero / finestra senza bordi, risoluzione della finestra, VSync, limite FPS, qualità (Bassa = senza ombre, Media = ombre, Alta = ombre più ombreggiatura negli angoli e bordi più lisci, Personalizzata = ombre, SSAO e antialiasing uno per uno).
- **Audio**: volume generale, musica (bus `Music`), effetti (bus `SFX`), silenzia quando la finestra non è attiva. Il gioco non ha ancora suoni: un `AudioStreamPlayer` con bus `Music` o `SFX` seguirà da solo questi volumi.
- **Comandi**: velocità di rotazione, spostamento e zoom, inverti la rotazione col tasto destro, sposta la vista col mouse ai bordi.
- In fondo: Ripristina predefinite (non tocca la lingua) e, solo dal menu principale, Azzera progressi.

Come funzionano le lingue: nel codice i testi sono scritti in italiano dentro `tr("...")`. `scripts/lang_en.gd` contiene la versione inglese di ogni testo, usando l'italiano come chiave. Se aggiungi o cambi un testo italiano devi aggiungere o cambiare la riga anche lì, altrimenti in inglese resta in italiano.

## Specializzazioni (skill tree della città)

Pulsante **Specializzazioni** in alto a destra, sotto Prestigio. Si apre dopo il primo quartiere comprato.

- 3 alberi: **Città ecologica**, **Città industriale**, **Città turistica**. Se ne scelgono al massimo 2 per città e non si torna indietro.
- 8 nodi per albero su 3 livelli; ogni nodo costa 1 punto. Il livello 2 chiede 2 punti già spesi in quell'albero, il livello 3 ne chiede 5.
- Punti: il primo a 5.000 monete guadagnate nella città, poi uno ogni volta che le monete guadagnate raddoppiano.
- Ogni albero sblocca 2 costruzioni uniche (una sola per città): Campo solare e Torre dell'acqua (ecologica), Porto container e Raffineria (industriale), Piazza del mercato e Grattacielo panoramico (turistica).
- Il look cambia da solo con 2, 4 e 8 nodi comprati, ogni volta di più: i lotti vuoti si riempiono (boschi / container e serbatoi / piazzette con ombrelloni: 15%, 35%, 60% dei lotti), il terreno cambia colore (verde scuro / cemento / sabbia), gli edifici prendono oggetti agli angoli del lotto (alberi e pannelli solari / ciminiere con fumo, serbatoi e pali / ombrelloni e fioriere), cambiano cielo e luce (più azzurro / grigio con foschia / luce calda), le strade hanno decorazioni sui marciapiedi e cambia il traffico (meno auto / camion / taxi e più gente a piedi; nella turistica i negozi diventano grattacieli prima).
- Con il prestige (nuova città) le specializzazioni si azzerano.

Numeri ed effetti in `scripts/balance.gd` (`SPEC_...`); le regole in `scripts/economy.gd` (`spec_...`). I numeri sono provvisori: il simulatore non compra ancora i nodi.
