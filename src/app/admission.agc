## Who may join.

import Players from "../players/players"
import Protocol from "../protocol/protocol"

## The name of the player, or the reason the identification is refused.
def admit(identification: Protocol.Identification) -> Result[String]
  return error("unsupported protocol version") if identification.version != Protocol.CLASSIC_VERSION
  return error("invalid name") if not Players.valid?(identification.name)

  ok(identification.name)
end
