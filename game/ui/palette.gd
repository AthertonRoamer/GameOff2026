class_name Palette
extends RefCounted

## The game's colours ("Palette A, Backup Power"): warm charcoal steel, warm amber emergency light, near-black rooms. Everything drawn in code uses these names, and the
## theme (night_shift_theme.tres, the look of every button, panel and bar) holds the same values, so a new screen is made from these and nothing else.
## Amber is the interface's accent: what can be used, what is selected, what is on. Red is alarm and danger, green is open or safe, bone is an item or a screen.
## Everything is kept dusty, as under sodium lamps: a new colour should sit with the amber and the steel, never be brighter or purer than they are.

# darkness: the rooms and the backs of panels
const VOID : Color = Color("#07090c")
const SHADOW : Color = Color("#0c0e12")
const DEEP : Color = Color("#191815")
# the facility: lines and borders
const FLOOR : Color = Color("#1f1e1a")
const LINE : Color = Color("#292722")
const WALL : Color = Color("#33312a")
const WALL_TOP : Color = Color("#45423a")
const METAL : Color = Color("#666153")
# light and power
const FLASH : Color = Color("#fff3c4")
const BACKUP : Color = Color("#f2b544") # the accent
const WARM : Color = Color("#cf7b3a")
# signals
const ALARM : Color = Color("#c9584a")
const OK : Color = Color("#9db270")
const ITEM : Color = Color("#cbc3a6")
# text
const TEXT : Color = Color("#e7e3d8")
const MUTED : Color = Color("#a9a495")
const ACCENT_BLUE : Color = Color("#a6a79e")
# a screen's panel, a shade lighter than DEEP
const PANEL : Color = Color("#141310")
const PANEL_LINE : Color = Color("#2e2c26")
