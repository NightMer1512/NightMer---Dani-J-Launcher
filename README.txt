NIGHTMER - DANI J GAME STUDIO — LAUNCHER v3.4 "NIGHTFALL"
===============================================

Riprogettazione grafica completa del launcher. La logica di gioco (download a blocchi,
verifica SHA-256, installazione protetta, aggiornamenti, avvio) è quella della v2.2:
è cambiato tutto il modo in cui il launcher si presenta.

v3.1 "Nightfall" — palette viola/indaco luminoso su nero profondo, come da mockup
fornito, e Home ridisegnata: logo e descrizione a sinistra, immagine del gioco in una
cornice luminosa a destra, poi aggiornamenti, notizie e download.

NOVITÀ: vedi CHANGELOG_NUOVE_FUNZIONI.txt (finestra comoda, schermata iniziale, rilevamento crash).

COME APRIRLO
------------
1. Apri Godot 4 (testato con 4.6.2) → Importa → scegli la cartella che contiene
   project.godot.
2. Premi F5 (Play). La scena principale è res://launcher.tscn.

Non serve installare nulla: nessun plugin, nessuna dipendenza esterna.

STRUTTURA
---------
  launcher.tscn                  scena principale (un solo nodo Control)
  project.godot                  progetto, finestra 1440x860, min 1024x620, tema scuro
  scripts/launcher_main.gd       coordinatore: finestra, pagine, segnali, testi di stato
  scripts/core/launcher_core.gd  logica: GitHub, download a blocchi, SHA-256, installazione
  scripts/core/github_client.gd richieste a GitHub: cache, ETag, limiti, offline
  scripts/core/settings.gd       impostazioni salvate + avvio automatico con Windows
  scripts/core/window_keeper.gd  finestra: posizione/monitor ricordati, snap ai bordi, modalità compatta
  scripts/core/game_monitor.gd   sessioni di gioco, codice di uscita, rapporti di crash (user://logs)
  scripts/ui/compact_view.gd     vista compatta (Ctrl+M)
  scripts/ui/crash_dialog.gd     finestra "Il gioco si è chiuso in modo imprevisto"
  scripts/ui/splash_screen.gd    schermata iniziale con logo neon
  scripts/ui/ui_palette.gd       tutti i colori e le misure del launcher
  scripts/ui/ui_builder.gd       fabbrica di componenti (pannelli, icone vettoriali, pulsanti)
  scripts/ui/sidebar.gd          barra laterale con indicatore animato e pulsante rapido
  scripts/ui/home_page.gd        Home: banner, logo, GIOCA, tempo di gioco, aggiornamenti, notizie
  scripts/ui/news_page.gd        Novità: le note di tutte le versioni del gioco (da GitHub)
  scripts/ui/library_page.gd     Libreria: copertina, filtri, preferiti, dettagli, azioni
  scripts/ui/downloads_page.gd   Download: barra, velocità, grafici, pausa/annulla
  scripts/ui/settings_page.gd    Impostazioni: cartella, Windows, aggiornamenti, grafica
  scripts/ui/install_dialog.gd   finestra "Installa Jump in the Night"
  scripts/ui/speed_graph.gd      grafico di velocità disegnato a mano
  scripts/ui/toast.gd            avvisi in basso a destra
  scripts/animations/ui_motion.gd micro-animazioni condivise
  assets/images/                 hero, poster, logo, marchio, immagine notizie
  assets/fonts/                  Poppins SemiBold/Bold/ExtraBold
  preview/                       screenshot delle pagine (documentazione)

DIREZIONE ARTISTICA
-------------------
  Sfondo nero profondo, pannelli viola scuro, viola luminoso come unico accento,
  testo bianco e grigio, aloni viola morbidi. Poppins in grassetto: vedi ui_palette.gd.
  I colori stanno tutti in scripts/ui/ui_palette.gd: si cambiano da lì.
  Icone Lucide a contorno, rasterizzate nitide a ogni scala (icon_set.gd).

PAGINE
------
  Sidebar       Logo NJ, Home, Libreria, Download, Impostazioni; voce attiva con
                barra luminosa, hover con scorrimento del testo, pulsante rapido
                in basso (Gioca / Installa / Aggiorna / Riprendi) e stato del gioco.
  Home          Banner panoramico con zoom lento, logo ufficiale, pill del genere,
                descrizione, pulsante GIOCA (icona + testo centrati, alone, hover,
                pressione), scheda di stato e versione, sezione Aggiornamenti,
                Ultime notizie, scheda Download con avanzamento.
  Libreria      Filtri Tutti/Preferiti/Installati, ricerca, copertina con hover,
                stella preferiti animata, riga di sintesi (installata/ultima/spazio),
                dettagli completi, Gioca, Apri cartella, Disinstalla con conferma.
  Download      Scheda dell'operazione con pill dello stato, barra animata, percentuale,
                dimensione, tre riquadri con grafici di velocità (download, lettura,
                scrittura), Pausa/Riprendi, Annulla, attività recente.
  Impostazioni  Quattro pannelli: Installazione, Sistema, Grafica e animazioni,
                Informazioni. Cambio cartella, avvio con Windows, aggiornamenti
                all'avvio, animazioni, scala dell'interfaccia.

ANIMAZIONI
----------
  Transizioni tra pagine (dissolvenza + scorrimento), comparsa a cascata dei blocchi,
  hover dei pulsanti (colore, alone, leggero ingrandimento), pressione con ritorno
  elastico, respiro degli aloni di sfondo, zoom lento del banner, strisce animate
  sotto la barra di download, comparsa dei popup, avvisi che salgono dal basso.
  Tutte rispettano l'interruttore "Animazioni" nelle Impostazioni.

FUNZIONI MANTENUTE (identiche alla v2.2)
----------------------------------------
  - Avvio di "Jump in the Night.exe" e rilevamento del processo in esecuzione.
  - Controllo delle release GitHub (NightMer1512/only-upProject).
  - Download a blocchi da 16 MB con Range, pausa e ripresa senza ripartire da zero.
  - Verifica della dimensione e SHA-256 quando la release lo fornisce.
  - Installazione in area protetta con cartella di appoggio e ripristino in caso di errore.
  - Cartella di installazione modificabile, collegamento sul desktop, disinstallazione.
  - Preferiti, filtro della libreria, impostazioni salvate, avvio automatico con Windows.

NOTE
----
  - L'avvio automatico con Windows funziona solo nel launcher esportato.
  - La finestra è senza bordo: si trascina dall'area in alto, si riduce/chiude dai
    tre pulsanti in alto a destra; la dimensione viene ricordata.
  - Le impostazioni stanno in %APPDATA%\Godot\app_userdata\... in sviluppo e accanto
    all'eseguibile quando il launcher è esportato.


------------------------------------------------------------------
AGGIORNAMENTO AUTOMATICO DEL LAUNCHER
------------------------------------------------------------------
Il launcher controlla da solo, a ogni avvio, se esiste una versione piu' recente
(si puo' disattivare da Aggiornamenti > "Controlla all'avvio").

Configurazione (scripts/core/launcher_updater.gd):
  OWNER   proprietario del repository GitHub
  REPO    nome del repository che contiene le release del launcher
  VERSION versione di questa build  -> aggiornala a ogni nuova build

Per pubblicare un aggiornamento:
  1. Esporta il launcher da Godot (Windows).
  2. Su GitHub crea una Release con tag piu' alto di VERSION (es. v3.2.0).
  3. Allega alla release il file .exe oppure uno .zip (con .exe e .pck).
  4. Scrivi le novita' nel testo della release: compaiono nella pagina Aggiornamenti.

L'installazione automatica (scarica, chiude, sostituisce, riapre) funziona solo sul
launcher esportato per Windows. Dall'editor Godot il pulsante apre la pagina della release.
