## The rule of a player's name.

import Regex from "std/regex"

## Letters, digits and underscores, from 1 to 16.
def valid?(name: String) -> Bool = Regex.match?(name, /^[A-Za-z0-9_]{1,16}$/)
