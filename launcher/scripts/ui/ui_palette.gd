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

const FONT_REGULAR := "res://assets/fonts/inter-700.woff"
const FONT_BOLD := "res://assets/fonts/inter-800.woff"
const FONT_DISPLAY := "res://assets/fonts/bahnschrift.ttf"
