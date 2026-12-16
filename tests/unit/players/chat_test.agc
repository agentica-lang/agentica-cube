import Chat from "../../../src/players/chat"

def test_colour_codes_leave_no_ampersand() -> Result[Void]
  try Test.eq(Chat.clean("&chello"), "hello")
  try Test.eq(Chat.clean("a &4red&F and &0black"), "a red and black")
  try Test.eq(Chat.clean("&&cc"), "c")
  try Test.eq(Chat.clean("&&&"), "")
  try Test.eq(Chat.clean("&g&"), "g")
  Test.eq(Chat.clean("hi &"), "hi")
end

def test_text_is_trimmed() -> Result[Void]
  try Test.eq(Chat.clean("   "), "")
  try Test.eq(Chat.clean("  a  b  "), "a  b")
  Test.eq(Chat.clean("&c   "), "")
end

def test_a_character_that_replaced_a_bad_byte_is_kept() -> Result[Void] = Test.eq(Chat.clean("caf??"), "caf??")

def test_a_line_is_the_name_and_the_text() -> Result[Void] = Test.eq(Chat.lines("Ann", "hello"), ["Ann: hello"])

def test_an_empty_text_makes_no_line() -> Result[Void]
  try Test.eq(Chat.lines("Ann", ""), [])
  try Test.eq(Chat.lines("Ann", "  "), [])
  Test.eq(Chat.lines("Ann", "&c"), [])
end

def test_a_line_of_64_is_one_piece_and_one_of_65_is_two() -> Result[Void]
  try Test.eq(Chat.lines("Ann", "a" * 59), ["Ann: " + "a" * 59])
  Test.eq(Chat.lines("Ann", "a" * 60), ["Ann: " + "a" * 59, "a"])
end

def test_the_longest_message_of_the_longest_name_is_two_pieces_in_order() -> Result[Void]
  name = "n" * 16
  text = "0123456789" * 6 + "0123"
  Test.eq(Chat.lines(name, text), [name + ": " + "0123456789" * 4 + "012345", "678901234567890123"])
end

def test_a_piece_ends_inside_a_word() -> Result[Void]
  Test.eq(
    Chat.lines("Ann", "x" * 40 + " " + "word" * 10),
    ["Ann: " + "x" * 40 + " wordwordwordwordwo", "rdwordwordwordwordword"],
  )
end
