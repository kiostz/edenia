class_name HeightRules
extends RefCounted
## Which objects stop the player. An object's height is how tall it is drawn, in game
## pixels: low ones can be climbed, tall ones always block.

## From this height up (half a square) an object always blocks, whatever the feet height.
const CLIMB_LIMIT: float = 32.0
## Heights that can be climbed, by the physics layer (counted from 1) that holds objects
## of that height. A new height needs a line here and a physics layer in the tile set.
const CLIMBABLE: Dictionary[int, float] = {2: 12.0, 3: 24.0, 4: 16.0, 5: 20.0}


## Whether an object `height` pixels tall stops a player whose feet are at `feet`. One with
## a `mark`, such as water or a pit, always does.
static func blocks(height: float, feet: float, mark: String = "") -> bool:
	if not mark.is_empty():
		return true
	if height <= 0.0:
		return false
	return height >= CLIMB_LIMIT or feet < height
