class_name JoinCode
extends RefCounted
## The code a visitor types to find a host.

const LENGTH: int = 6
## Without the letters and digits that look alike: O and 0, I, L and 1.
const SIGNS: String = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"


## What `typed` holds of a code: large letters, without anything a code never has.
static func clean(typed: String) -> String:
	var code: String = ""
	for letter: String in typed.to_upper():
		if letter in SIGNS:
			code += letter
	return code.left(LENGTH)


static func is_complete(code: String) -> bool:
	return code.length() == LENGTH and clean(code) == code
