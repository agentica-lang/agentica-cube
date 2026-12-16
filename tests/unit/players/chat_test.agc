import Chat from "../../../src/players/chat"

def said(text: String) -> List[String] = Chat.lines("Ann", text)

def test_colour_codes_leave_no_ampersand() -> Result[Void]
  try Test.eq(said("&chello"), ["Ann: hello"])
  try Test.eq(said("a &4red&F and &0black"), ["Ann: a red and black"])
  try Test.eq(said("&&cc"), ["Ann: c"])
  try Test.eq(said("&&&"), [])
  try Test.eq(said("&g&"), ["Ann: g"])
  try Test.eq(said("hi &"), ["Ann: hi"])
  Test.eq(said("100% de"), ["Ann: 100% de"])
end

def test_text_is_trimmed() -> Result[Void]
  try Test.eq(said("  a  b  "), ["Ann: a  b"])
  Test.eq(said("&c   hi"), ["Ann: hi"])
end

def test_an_empty_text_makes_no_line() -> Result[Void]
  try Test.eq(said(""), [])
  try Test.eq(said("  "), [])
  Test.eq(said("&c"), [])
end

def test_a_line_of_64_is_one_piece_and_one_of_65_is_two() -> Result[Void]
  try Test.eq(said("a" * 59), ["Ann: " + "a" * 59])
  Test.eq(said("a" * 60), ["Ann: " + "a" * 59, "a"])
end

def test_the_longest_message_of_the_longest_name_is_two_pieces_in_order() -> Result[Void]
  name = "n" * 16
  text = "0123456789" * 6 + "0123"
  Test.eq(Chat.lines(name, text), [name + ": " + "0123456789" * 4 + "012345", "678901234567890123"])
end
