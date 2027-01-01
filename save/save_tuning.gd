class_name SaveTuning
extends Resource
## Numbers of saving and loading. Times in seconds.

## From the first change until it is written. The write itself has to fit in what is left
## of 5 seconds.
@export var write_after: float = 4.0
## After a write that didn't work.
@export var retry_after: float = 5.0
## Squares and piles put back in one frame.
@export var steps_per_frame: int = 64
