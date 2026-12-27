class_name PickLine
extends FeedLine
## Who has picked which card.

const PICTURE := Vector2(24.0, 24.0)


func _init(title: String, color: Color, card: Card) -> void:
	super()
	_add_words(title, Seat.text_color(color))
	_add_picture(PICTURE, card.draw_icon.bind(PICTURE * 0.5, PICTURE.x, card.color))
	_add_words(card.title, card.color.lerp(Color.WHITE, 0.35))
