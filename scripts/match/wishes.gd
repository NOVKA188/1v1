class_name Wishes
extends RefCounted
## How the admin changes the values of a match that a friend hosts. The friend's game
## has the last word on them, so the admin's game has to send its wishes there.
##
## At the start, the host sends a ticket: random bytes that nobody can know before.
## The guest signs every bundle of wishes together with this ticket, the number of the
## connection and one that goes up. So a bundle that somebody recorded is worth nothing,
## neither in this match nor in another one. The host tells every guest the same, and
## never finds out who the admin is before the first wish.
##
## One way around it is left. Somebody with a changed program who hosts the admin's match
## and is a guest in another one at the same time could pass the ticket of that one to the
## admin and get their wishes into it, word for word. But only what the admin wants right
## then, nothing of their own.

## Only one connection ever uses this one.
var ticket := PackedByteArray()

var _admin: Admin
var _session := 0
## The guest's last bundle.
var _number := 0
## The host heard something with a wrong signature, so it stops listening.
var _is_fooled := false

# What the guest still waits for. Each is a list of sections with values.
var _unsent := {}
var _sent := {}
## The host's values, the way they told them last.
var _theirs := {}


func _init(admin: Admin, session: int) -> void:
	_admin = admin
	_session = session


# --- The host -------------------------------------------------------------


func give_ticket() -> PackedByteArray:
	ticket = _admin.new_ticket()
	return ticket


## What the guest may have changed, by section. Empty if they are not the admin.
func hear(number: int, bundle: PackedByteArray, signature: PackedByteArray) -> Dictionary:
	if _is_fooled or not _admin.has_signed(signature, ticket, _session, number, bundle):
		_is_fooled = true
		return {}
	if number <= _number:
		return {}
	_number = number
	var wishes: Variant = bytes_to_var(bundle)
	return wishes if wishes is Dictionary else {}


# --- The guest ------------------------------------------------------------


func add(section: String, values: Dictionary) -> void:
	_unsent.get_or_add(section, {}).merge(values, true)


## The next bundle to send, with its number and signature. Empty if there is nothing to
## send, or no ticket yet, or no key.
func next() -> Array:
	if _unsent.is_empty() or ticket.is_empty() or not _admin.is_here():
		return []
	_number += 1
	var bundle := var_to_bytes(_unsent)
	_sent[_number] = _unsent
	_unsent = {}
	return [_number, bundle, _admin.sign(ticket, _session, _number, bundle)]


## The host's values with everything on top that they have not answered yet. Otherwise a
## slider would jump back while you move it.
func on_top_of(rules: Dictionary) -> Dictionary:
	_theirs = rules
	var values := rules.duplicate(true)
	for wishes: Dictionary in _sent.values() + [_unsent]:
		for section: String in wishes:
			if not values.get(section) is Dictionary:
				values[section] = {}
			values[section].merge(wishes[section], true)
	return values


## The host has worked through all bundles up to this one. Whatever is still different
## is their decision.
func answered(number: int) -> Dictionary:
	for each: int in _sent.keys():
		if each <= number:
			_sent.erase(each)
	return on_top_of(_theirs)
