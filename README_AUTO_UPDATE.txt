JUMP IN THE NIGHT LAUNCHER — PATCH AUTO-UPDATE (BASE v3.1.3)

MODIFICHE
- La sezione Aggiornamenti resta nella sidebar (voce 4) ed è collegata a UpdatesPage.
- L'aggiornamento del gioco resta gestito da scripts/core/launcher_core.gd
  e continua a usare NightMer1512/only-upProject.
- L'aggiornamento del launcher è separato e usa:
  NightMer1512/NightMer---Dani-J-Launcher
- Versione locale configurata: 3.1.3.
- Il launcher updater preferisce gli archivi ZIP completi, non EXE isolati.
- Durante l'installazione da ZIP cerca ricorsivamente la cartella che contiene
  l'EXE attualmente in esecuzione e copia anche il relativo PCK.

PUBBLICAZIONE DI UNA NUOVA VERSIONE
1. Esporta il launcher Windows da Godot.
2. Crea uno ZIP che contenga Launcher.exe, Launcher.pck e gli eventuali file
   aggiuntivi richiesti dall'esportazione. Può essere nella radice o in una
   singola cartella interna allo ZIP.
3. Pubblica lo ZIP come asset di una GitHub Release nel repository del launcher.
4. Usa un tag più alto della versione locale, ad esempio v3.1.4.
5. Per la build successiva aggiorna VERSION in scripts/core/launcher_updater.gd.

VERIFICA
La struttura e i collegamenti sono stati controllati staticamente.
Non è stato possibile eseguire il parser/import Godot in questo ambiente:
Godot 4.4 non è installato qui. Aprire il progetto in Godot 4.4 e controllare
Output/Debugger prima di distribuire la build.
