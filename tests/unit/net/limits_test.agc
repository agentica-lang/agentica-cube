import Limits from "../../../src/net/limits"

def test_below_both_limits() -> Result[Void] = Test.ok?(Limits.admit(["a", "b"], "a", 3, 2))

def test_the_total_limit() -> Result[Void] = Test.eq(Limits.admit(["a", "b"], "c", 2, 2), error("server is full"))

def test_the_limit_of_an_address_counts_only_that_address() -> Result[Void]
  live = ["a", "b", "a"]
  try Test.eq(Limits.admit(live, "a", 10, 2), error("too many connections from your address"))
  Test.ok?(Limits.admit(live, "b", 10, 2))
end

def test_the_first_connection_of_an_empty_server() -> Result[Void] = Test.ok?(Limits.admit([], "a", 1, 1))
