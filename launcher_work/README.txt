Jump in the Night Launcher  -  v1.6  (restyling grafico NightMer viola notte)

COME APRIRLO
Apri questa cartella come progetto Godot 4 (project.godot) e premi Play.
Per distribuirlo: Progetto > Esporta > Windows Desktop (spunta "Embed PCK"), poi ricrea l'installer con Inno Setup.

STRUTTURA
  launcher.gd            interfaccia e logica: avvio, barra laterale, Home, Libreria, Download, Impostazioni, aggiornamenti
  scripts/settings.gd    impostazioni salvate (user://settings.cfg) e avvio automatico con Windows
  hero.jpg  poster.jpg  logo.png   immagini ufficiali del gioco (screenshot, copertina, logo)
  ui/                    marchio NJ del launcher (indipendente dal gioco), immagine della scheda e icone
  fonts/                 font Inter
  archivio_non_usato/    file della versione nero/rosso (marchio luna), ignorati da Godot

NOVITA' v1.6 (restyling grafico)
  Palette aggiornata nero/viola/lavanda, pannelli con profondita' e bordi piu' raffinati.
  Sidebar piu' compatta con selezione viola luminosa e separatori.
  Barra superiore con stato NightMer e collegamento GitHub.
  Titoli delle schede con indicatore viola e banner Home rifinito.

NOVITA' v1.5 (dal launcher di Epic)
  Barra in alto: freccia indietro, ricerca (porta alla Libreria con il filtro), icona Download con pallino quando c'e' un download o un aggiornamento, avatar che apre GitHub.
  Libreria: schede Tutti / Preferiti / Installati, stella per i preferiti.
  Stato sotto la copertina: Installa / Avvia / In esecuzione.
  Home: layout dell'anteprima (banner, I nostri giochi, banner studio, colonna Info gioco e Il team).

PAGINE
  Home          immagine promozionale, titolo, descrizione, PLAY, aggiornamenti, ultime novita' (note della release su GitHub)
  Libreria      copertina, stato (Installato / Da installare / Aggiornamento), Avvia, dettagli, filtro per titolo, menu "..."
  Download      avanzamento, percentuale, velocita', dimensioni, Pausa/Riprendi, Annulla, grafici download/lettura/scrittura
  Impostazioni  cartella di installazione, avvio con Windows, controllo aggiornamenti, animazioni, scala interfaccia

FUNZIONI REALI
  - PLAY avvia Jump in the Night.exe dalla cartella di installazione (rilevata automaticamente).
  - Versione installata in version.txt; confronto con l'ultima release di GitHub.
  - Download a blocchi da 16 MB con pausa e ripresa (anche dopo aver chiuso il launcher); controllo dimensione e SHA-256.
  - Installazione "a tappe": se qualcosa va storto la versione precedente viene ripristinata.
  - Disinstalla cancella solo la cartella del gioco, mai l'intera cartella scelta.
  - Impostazioni salvate; collegamento esterno: solo GitHub.

DA SAPERE
  - La cartella di installazione si cambia solo quando il gioco non e' installato.
  - L'avvio automatico con Windows funziona solo nel launcher esportato (non dall'editor).
  - Per aggiornare il gioco: nuova release su GitHub con un tag piu' alto e UN solo file .zip.
