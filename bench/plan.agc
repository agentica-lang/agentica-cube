## The scenarios: how many players join, what they do afterwards and for how long.

## Packets a second of every player that moves or edits, under the 100 a second that the server accepts.
PACKET_RATE = 20

enum Load
  Idle
  Poses
  Edits
end

## `joiners` more players join, spread over `seconds`, while the `clients` do their load.
struct Plan
  name: String
  load: Load
  clients: Int
  seconds: Int
  joiners: Int
end

def scenarios(smoke: Bool) -> List[Plan]
  if smoke
    [
      Plan(name: "join 1", load: Load.Idle, clients: 1, seconds: 0, joiners: 0),
      Plan(name: "join 5", load: Load.Idle, clients: 5, seconds: 0, joiners: 0),
      Plan(name: "move 5", load: Load.Poses, clients: 5, seconds: 1, joiners: 0),
      Plan(name: "edit 3", load: Load.Edits, clients: 3, seconds: 1, joiners: 0),
      Plan(name: "idle 5", load: Load.Idle, clients: 5, seconds: 1, joiners: 0),
      Plan(name: "build+join 3+4", load: Load.Edits, clients: 3, seconds: 1, joiners: 4),
    ]
  else
    [
      Plan(name: "join 1", load: Load.Idle, clients: 1, seconds: 0, joiners: 0),
      Plan(name: "join 20", load: Load.Idle, clients: 20, seconds: 0, joiners: 0),
      Plan(name: "join 100", load: Load.Idle, clients: 100, seconds: 0, joiners: 0),
      Plan(name: "move 100", load: Load.Poses, clients: 100, seconds: 10, joiners: 0),
      Plan(name: "edit 20", load: Load.Edits, clients: 20, seconds: 10, joiners: 0),
      Plan(name: "idle 100", load: Load.Idle, clients: 100, seconds: 10, joiners: 0),
      Plan(name: "build+join 20+100", load: Load.Edits, clients: 20, seconds: 10, joiners: 100),
    ]
  end
end

## The name a player joins with.
def player_name(index: Int) -> String = "bench#{index}"

def timed?(plan: Plan) -> Bool = plan.seconds > 0

## Whether the player of this index is one of the `joiners`, who come after the `clients`.
def joiner?(plan: Plan, index: Int) -> Bool = index >= plan.clients

## The players whose time to the end of the level is the result: the joiners, or everybody when nobody joins late.
def measured?(plan: Plan, index: Int) -> Bool = plan.joiners == 0 or joiner?(plan, index)

## Whether the name is the scenario's or its first word, which selects the group (`move` for `move 100`).
def named?(plan: Plan, name: String) -> Bool = plan.name == name or plan.name.split(" ")[0] == name
