class_name Pal
extends RefCounted
## Midnight Mall palette. The four blueprint tokens are MIDNIGHT, VIOLET, MINT
## and AMBER; everything else is derived to sit with them. Lights, moods and
## species also carry their own shapes, never colour alone.

const MIDNIGHT := Color("211C35")
const VIOLET := Color("B76CE0")
const MINT := Color("7FE0CC")
const AMBER := Color("FFB970")

const INK := Color("F4EEFF")          # text on the dark background
const INK_SOFT := Color("B9AED6")
const INK_DARK := Color("1A1529")     # text on light chips
const MIDNIGHT_DEEP := Color("16122A")
const MIDNIGHT_SOFT := Color("2E2748")
const PLUM := Color("3B3160")
const PLUM_PALE := Color("5A4E86")
const VIOLET_DEEP := Color("8C45B8")
const VIOLET_PALE := Color("E3C9F5")
const MINT_DEEP := Color("3FB39C")
const AMBER_DEEP := Color("E08F3A")
const CORAL := Color("FF7A8A")
const GHOST := Color("E8F6FF")
const VAMPIRE := Color("C2384E")
const OGRE := Color("8DB65A")
const WEREWOLF := Color("A08A72")
const MUMMY := Color("E9DDBF")
const WHITE := Color("FFFFFF")
const SHADOW := Color("0B0816")

const SPECIES := {"ghost": GHOST, "vampire": VAMPIRE, "ogre": OGRE, "werewolf": WEREWOLF, "mummy": MUMMY}
const SHOP := {"cafe": AMBER, "arcade": MINT, "boutique": VIOLET, "pharmacy": Color("7FB8FF")}


static func ui() -> Dictionary:
	return {
		"bg": MIDNIGHT,
		"surface": MIDNIGHT_SOFT,
		"surface_alt": PLUM,
		"primary": AMBER,
		"on_primary": INK_DARK,
		"accent": VIOLET,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL,
		"success": MINT_DEEP,
		"outline": Color(1, 1, 1, 0.16),
	}
