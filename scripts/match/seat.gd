class_name Seat
## The places in a match. In an online match, a seat has the same number in every game.
## So everybody has the same colour for all of you, and messages can say whom they are
## about.

const MOST := 5
## Yours while you play alone, and the one of whoever hosts.
const FIRST := 0

const COLORS: Array[Color] = [
	Color("e8604c"), Color("2fa7a0"), Color("e0a526"), Color("8f62d6"), Color("6fb23c"),
]
## What to call somebody who did not choose a name.
const NAMES: Array[String] = ["Red", "Teal", "Gold", "Violet", "Green"]

## So that a name fits everywhere.
const LONGEST_NAME := 12


## The colour for words about somebody. Bodies are too dark for that.
static func text_color(body: Color) -> Color:
	return body.lightened(0.35)


## A name as it can be shown: only plain letters, digits and signs, and not too long.
static func clean_name(written: String) -> String:
	var plain := ""
	for letter in written:
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) < 127:
			plain += letter
	return plain.strip_edges().left(LONGEST_NAME).strip_edges()
