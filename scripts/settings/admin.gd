class_name Admin
extends RefCounted
## Knows whether this is the admin's PC. Only one PC has the private key that belongs
## to the public key below. Only there the console opens, and only there changes to the
## movement, the guns and most of the rules count.
##
## Whatever the admin changes in a friend's game goes there signed with the private key,
## and that game checks it with the public one. So nobody else can do this, not even
## with a program they changed. But somebody who changes their own program can still
## cheat, because each game decides about its own player.

const PUBLIC_KEY := """
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAvaKANm48vt+syxROBDFo
cOMmp8GcLtjM1uTkcOv32BZMb74jyt+nm+0WKeyvnXWcuDyg0qxe1XZLDOfEVTQE
a3PyMESZn13VKJTkjJrrLzCSZ2SSYWFhQyoyvBlvbmyxuG3g49/1AW3SiRVW9AzU
ClxIJzl1GCHcVdq72OpZHD3pUyrFrZmu6bYu43eJv/33t3Z+L6PCIgrKr4pQMc3U
h8zTlQx+1vico+tK1fWU8pKUcjN7MIR9zNmp58NVqiFordQ+zdkjr0bhfHv3kxrG
p2FFtOJifk1lDv5MSKC6Ctxb3BcppjKZ4ZE3C62fHQUqR0Uq1fDKPnio/uUpI+gU
OtlQrrirVBIIG+R08U4AO0a/iSJ0caa2wzjwDZ+hzBrDDeOOj9j+uIlBfOYbkZDh
vBlMtqx36P48NHdsWTmxsa77ArwdU51G0dx7vxRxVcfXz2ticTpXeJ6MMt7iQdmW
UoL2pNIMhZh66GCP2pX+vZ8I9fpSi7rXlyKnb/McmvXlAgMBAAE=
-----END PUBLIC KEY-----
"""
const KEPT := "user://admin.key"
## A signature also covers what it is for, so it is good for nothing else.
const PURPOSE := "1v1 admin: change these values"
## Bytes in a ticket, which are never used twice. More about them in Wishes.
const TICKET_SIZE := 32

## A key in the game's folder that could not be moved out of it. Somebody who gets a
## copy of the folder would have it, too.
var left_behind := ""

var _crypto := Crypto.new()
var _public := CryptoKey.new()
## Null on every other PC.
var _private: CryptoKey


## Tests use a pair of their own.
func _init(public_key := PUBLIC_KEY) -> void:
	_public.load_from_string(public_key.strip_edges(), true)


## Looks for the key where it is kept and next to the program. From there it moves to
## where it is kept, so the game's folder can be passed on. The first copy is only
## removed once the second one is known to work.
func look_for_key(folder: String, kept := KEPT) -> void:
	_private = _key_in(kept)
	for file in DirAccess.get_files_at(folder):
		var path := folder.path_join(file)
		if not _is_named_like_a_key(file) or path == ProjectSettings.globalize_path(kept):
			continue
		var found := _key_in(path)
		if found == null:
			continue
		_private = found
		var text := FileAccess.get_file_as_string(path)
		if _key_in(kept) or _keep(text, kept):
			DirAccess.remove_absolute(path)
			# Two ways can lead to the same file.
			if _key_in(kept) == null:
				_keep(text, kept)
		if FileAccess.file_exists(path):
			left_behind = path


func is_here() -> bool:
	return _private != null


func new_ticket() -> PackedByteArray:
	return _crypto.generate_random_bytes(TICKET_SIZE)


## Only for a whole ticket, or a friend's game could have other things signed.
func sign(ticket: PackedByteArray, session: int, number: int, content: PackedByteArray) -> PackedByteArray:
	if not is_here() or ticket.size() != TICKET_SIZE:
		return PackedByteArray()
	return _crypto.sign(HashingContext.HASH_SHA256, _digest(ticket, session, number, content), _private)


func has_signed(signature: PackedByteArray, ticket: PackedByteArray, session: int, number: int,
		content: PackedByteArray) -> bool:
	return ticket.size() == TICKET_SIZE and _crypto.verify(
			HashingContext.HASH_SHA256, _digest(ticket, session, number, content), signature, _public)


## Everything in front of the content has a fixed length, so no two meanings look alike.
static func _digest(ticket: PackedByteArray, session: int, number: int, content: PackedByteArray) -> PackedByteArray:
	var numbers := PackedByteArray()
	numbers.resize(16)
	numbers.encode_s64(0, session)
	numbers.encode_s64(8, number)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(PURPOSE.to_utf8_buffer() + ticket + numbers + content)
	return context.finish()


## Loading the same file twice makes "admin (1).key" of it.
static func _is_named_like_a_key(file: String) -> bool:
	return file.to_lower().begins_with("admin") and ".key" in file.to_lower()


## Null unless it is the private half of the public key.
func _key_in(path: String) -> CryptoKey:
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var key := CryptoKey.new()
	if "PRIVATE KEY-----" not in text or key.load_from_string(text) != OK:
		return null
	var digest := PURPOSE.sha256_buffer()
	var signature := _crypto.sign(HashingContext.HASH_SHA256, digest, key)
	return key if _crypto.verify(HashingContext.HASH_SHA256, digest, signature, _public) else null


func _keep(text: String, kept: String) -> bool:
	var file := FileAccess.open(kept, FileAccess.WRITE)
	if file:
		file.store_string(text)
		file.close()
	return _key_in(kept) != null
