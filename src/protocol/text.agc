## Strings of the wire: 64 bytes of printable ASCII, padded with spaces on the right.

TEXT_SIZE = 64
SPACE = 0x20
LAST_PRINTABLE = 0x7E

## The field of a text the server owns; one over 64 bytes is a bug and halts.
def pack_text(text: String) -> Bytes = text.bytes + (" " * (TEXT_SIZE - text.bytes.length)).bytes

## The text of a 64-byte field from a client, or an error when it holds a byte that is not printable ASCII.
def unpack_text(raw: Bytes) -> Result[String]
  for byte in raw
    return error("byte #{byte} is not printable ASCII") if byte < SPACE or byte > LAST_PRINTABLE
  end

  String.from_bytes(raw.take(trimmed_length(raw)))
end

## The text of a 64-byte field of a message: a byte that is not printable ASCII becomes `?`.
def chat_text(raw: Bytes) -> String
  letters = raw.take(trimmed_length(raw)).to_a.map { |byte| printable(byte) }
  letters.join("")
end

private

def printable(byte: Int) -> String
  if byte < SPACE or byte > LAST_PRINTABLE
    "?"
  else
    String.from_code(byte)
  end
end

def trimmed_length(raw: Bytes) -> Int
  length = raw.length
  while length > 0 and raw[length - 1] == SPACE
    length = length - 1
  end

  length
end
