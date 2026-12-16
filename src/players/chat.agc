## What a player says: the text without colour codes, and the lines of the wire.

import Regex from "std/regex"

LINE_SIZE = 64

## `name: text` in pieces of 64 characters, in order; none when the text is empty once cleaned.
def lines(name: String, text: String) -> List[String]
  said = clean(text)
  return [] if said.empty?

  line = "#{name}: #{said}"
  pieces: List[String] = []
  start = 0
  while start < line.length
    pieces = pieces.push(line.slice(start, [LINE_SIZE, line.length - start].min.unwrap!))
    start = start + LINE_SIZE
  end

  pieces
end

private

## A colour code is `&` and the hex digit after it; a `&` with none after it goes alone. One pass, so no `&` is left.
def clean(text: String) -> String = Regex.replace(text, /&[0-9A-Fa-f]?/, "").unwrap!.strip
