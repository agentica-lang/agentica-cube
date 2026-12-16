import App from "../../../src/app/app"
import Protocol from "../../../src/protocol/protocol"

def identify(version: Int, name: String) -> Protocol.Identification
  Protocol.Identification(version: version, name: name)
end

def test_a_valid_identification_gives_the_name() -> Result[Void]
  Test.eq(App.admit(identify(7, "Steve")), ok("Steve"))
end

def test_another_version_is_refused() -> Result[Void]
  try Test.eq(App.admit(identify(6, "Steve")), error("unsupported protocol version"))
  Test.eq(App.admit(identify(8, "Steve")), error("unsupported protocol version"))
end

def test_an_invalid_name_is_refused() -> Result[Void]
  try Test.eq(App.admit(identify(7, "")), error("invalid name"))
  Test.eq(App.admit(identify(7, "two words")), error("invalid name"))
end
