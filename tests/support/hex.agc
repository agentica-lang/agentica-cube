## Byte vectors written as hex text.

def hex(text: String) -> Bytes = OpenSSL.Digest.hexdecode(text.replace(" ", "")).unwrap!

def repeat_hex(byte: String, count: Int) -> Bytes = hex(byte * count)

def zeros(count: Int) -> Bytes = repeat_hex("00", count)

def padded(text: String, size: Int) -> Bytes
  head = hex(text)
  head + repeat_hex("20", size - head.length)
end

def padded_text(text: String, size: Int) -> Bytes = text.bytes + (" " * (size - text.bytes.length)).bytes
