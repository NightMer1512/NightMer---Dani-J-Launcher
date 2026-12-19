extends RefCounted
# Palette, misure e font del launcher "Jump in the Night" — edizione Nightfall (v3.1).
#
# Tutto il colore del launcher passa da qui: cambiando questi valori cambia l'intera
# interfaccia (sidebar, pagine, pulsanti, popup, grafici).
#
# Riferimento: mockup "Nightfall" — viola/indaco luminoso su nero profondo.

# ---- superfici: nero profondo, pannelli viola scuro
const BG := Color("08060f")
const BG_2 := Color("0c0a18")
const SIDEBAR := Color("0a0716")
const PANEL := Color("131024")
const PANEL_2 := Color("1a1630")
const PANEL_3 := Color("241d42")
const INSET := Color("0e0b1b")
const HOVER := Color("201a3a")

# ---- viola: accento principale
const ACC := Color("8b2ff5")
const ACC_LIGHT := Color("a855f7")
const ACC_BRIGHT := Color("c084fc")
const ACC_DEEP := Color("5b1a9e")
const ACC_DARK := Color("241a3d")
const ACC_SOFT := Color("d8b4fe")
const ACC_VIOLET := Color("6d28d9")

# ---- testo
const TEXT := Color("ffffff")
const TEXT_2 := Color("d6d2e6")
const MUTED := Color("9a94b3")
const MUTED_DIM := Color("6b6685")

# ---- linee e stati
const LINE := Color(0.65, 0.45, 1.0, 0.14)
const LINE_STRONG := Color(0.72, 0.52, 1.0, 0.34)
const SUCCESS := Color("34d399")
const WARNING := Color("fbbf24")
const ERROR := Color("f87171")
const STAR := Color("fbbf24")

# ---- ombre e bagliori
const SHADOW := Color(0, 0, 0, 0.55)
const GLOW := Color(0.55, 0.19, 0.96, 0.55)

# ---- misure condivise
const SIDEBAR_W := 240
const PAD := 28
const GAP := 18
const RADIUS := 16
const RADIUS_SM := 10
const RADIUS_LG := 22

# ---- font: Poppins in grassetto per tutto il launcher
# Ogni ruolo ha la sua costante, cosi' si puo' cambiare un solo ruolo senza toccare il codice.
const FONT_DIR := "res://assets/fonts/"
const POPPINS_SEMI := FONT_DIR + "poppins-600.woff"
const POPPINS_BOLD := FONT_DIR + "poppins-700.woff"
const POPPINS_XBOLD := FONT_DIR + "poppins-800.woff"

const FONT_REGULAR := POPPINS_SEMI      # testi, descrizioni, note
const FONT_BOLD := POPPINS_BOLD         # etichette in evidenza, impostazioni, errori, tooltip
const FONT_DISPLAY := POPPINS_XBOLD     # titoli di pagina
const F_LOGO := POPPINS_XBOLD           # logo del launcher
const F_LOADING := POPPINS_XBOLD        # schermata di caricamento
const F_GAME := POPPINS_XBOLD           # nome del gioco
const F_TITLE := POPPINS_BOLD           # titoli di sezione e aggiornamenti
const F_MENU := POPPINS_BOLD            # menu laterale
const F_BTN := POPPINS_XBOLD            # pulsanti principali
const F_NUM_REG := POPPINS_SEMI         # date
const F_NUM_MED := POPPINS_SEMI         # versione launcher, barra download
const F_NUM_SEMI := POPPINS_BOLD        # versione gioco, tempo di gioco
const F_NUM_BOLD := POPPINS_XBOLD       # percentuale download, statistiche
