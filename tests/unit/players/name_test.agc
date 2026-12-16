import Players from "../../../src/players/players"

def test_accepts_letters_digits_and_underscore() -> Result[Void]
  try Test.assert(Players.valid?("Steve"), "Steve")
  try Test.assert(Players.valid?("a_1"), "a_1")
  try Test.assert(Players.valid?("_"), "one character")
  Test.assert(Players.valid?("ABCDEFGHIJ012345"), "sixteen characters")
end

def test_refuses_what_is_not_a_name() -> Result[Void]
  refused = ["", "ABCDEFGHIJ0123456", "a b", " a", "a.b", "a-b", "a\n", "é", "a&c"]
  for name in refused
    try Test.assert(not Players.valid?(name), "refused #{name.inspect}")
  end

  ok()
end
