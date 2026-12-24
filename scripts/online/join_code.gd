class_name JoinCode
extends RefCounted
## What you send a friend so that their game finds yours: every address your PC may
## be reached at, and a secret that keeps others out.
##
## It is written with capital letters and digits only, so it survives any chat.

## Without I, L, O and U, which are easily mixed up.
const LETTERS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const MIX_UPS := {"O": "0", "I": "1", "L": "1"}
## Old addresses (IPv4) and new ones (IPv6) that fit, each.
const MOST := 15

## 0 in a code that only names an address.
var secret := 0
## Each one as "ip:port".
var addresses: PackedStringArray


func _init(shared_secret := 0, at: PackedStringArray = []) -> void:
	secret = shared_secret
	addresses = at


func text() -> String:
	var old: Array[PackedByteArray] = []
	var new: Array[PackedByteArray] = []
	for address in addresses:
		var bytes := _to_bytes(address)
		if bytes.size() == 6 and old.size() < MOST:
			old.append(bytes)
		elif bytes.size() == 18 and new.size() < MOST:
			new.append(bytes)
	var data := PackedByteArray([old.size() << 4 | new.size()])
	data.resize(5)
	data.encode_u32(1, secret)
	for bytes in old + new:
		data.append_array(bytes)
	data.append(_check_byte(data))
	return _to_letters(data)


## Reads a code, or a plain address like 192.168.0.5. Returns null if it is neither.
static func from_text(written: String) -> JoinCode:
	var plain := written.strip_edges()
	if "." in plain:
		return _from_address(plain)
	var letters := plain.to_upper().replace("-", "").replace(" ", "")
	for wrong: String in MIX_UPS:
		letters = letters.replace(wrong, MIX_UPS[wrong])
	var data := _from_letters(letters)
	if data.size() < 6 or data[-1] != _check_byte(data.slice(0, -1)) or _to_letters(data) != letters:
		return null
	var old := data[0] >> 4
	var new := data[0] & 15
	if data.size() != 6 + old * 6 + new * 18:
		return null
	var at := PackedStringArray()
	for i in old:
		at.append(to_address(data.slice(5 + i * 6, 11 + i * 6)))
	for i in new:
		at.append(to_address(data.slice(5 + old * 6 + i * 18, 23 + old * 6 + i * 18)))
	return JoinCode.new(data.decode_u32(1), at)


static func _from_address(plain: String) -> JoinCode:
	var ip := plain.get_slice(":", 0)
	var port := plain.get_slice(":", 1).to_int() if ":" in plain else Wire.PORT
	if not ip.is_valid_ip_address() or port < 1 or port > 65535:
		return null
	return JoinCode.new(0, ["%s:%d" % [ip, port]])


# --- Bytes and letters ----------------------------------------------------


## The address in 4 or 16 bytes, then the port in 2.
static func _to_bytes(address: String) -> PackedByteArray:
	var parts := address.rsplit(":", true, 1)
	var bytes := PackedByteArray()
	if parts.size() != 2 or not parts[0].is_valid_ip_address():
		return bytes
	if "." in parts[0]:
		for number in parts[0].split("."):
			bytes.append(number.to_int())
	else:
		# "::" stands for as many zeros as are missing.
		var halves := parts[0].split("::")
		var front := halves[0].split(":", false)
		var back := halves[1].split(":", false) if halves.size() > 1 else PackedStringArray()
		while front.size() + back.size() < 8:
			front.append("0")
		for group in front + back:
			var number := group.hex_to_int()
			bytes.append(number >> 8)
			bytes.append(number & 255)
	bytes.append(parts[1].to_int() >> 8)
	bytes.append(parts[1].to_int() & 255)
	return bytes


static func to_address(bytes: PackedByteArray) -> String:
	var parts := PackedStringArray()
	if bytes.size() == 6:
		for i in 4:
			parts.append(str(bytes[i]))
		return "%s:%d" % [".".join(parts), bytes[4] << 8 | bytes[5]]
	for i in 8:
		parts.append("%x" % (bytes[i * 2] << 8 | bytes[i * 2 + 1]))
	return "%s:%d" % [":".join(parts), bytes[16] << 8 | bytes[17]]


## Five bits make one letter.
static func _to_letters(data: PackedByteArray) -> String:
	var letters := ""
	var bits := 0
	var count := 0
	for byte in data:
		bits = bits << 8 | byte
		count += 8
		while count >= 5:
			count -= 5
			letters += LETTERS[bits >> count & 31]
		bits &= (1 << count) - 1
	if count > 0:
		letters += LETTERS[bits << (5 - count) & 31]
	return letters


## Empty if there is anything in it that cannot be part of a code.
static func _from_letters(letters: String) -> PackedByteArray:
	var data := PackedByteArray()
	var bits := 0
	var count := 0
	for letter in letters:
		var value := LETTERS.find(letter)
		if value < 0:
			return PackedByteArray()
		bits = bits << 5 | value
		count += 5
		if count >= 8:
			count -= 8
			data.append(bits >> count & 255)
		bits &= (1 << count) - 1
	return data


## Finds typing mistakes and codes that were not copied to the end.
static func _check_byte(data: PackedByteArray) -> int:
	var sum := 7
	for byte in data:
		sum = (sum * 31 + byte) & 0xFFFFFF
	return (sum ^ sum >> 8 ^ sum >> 16) & 255
