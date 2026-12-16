## The scenarios: how many players join, what they do afterwards and for how long.

## Packets a second of every player that moves or edits, under the 100 a second that the server accepts.
PACKET_RATE = 20

enum Load
  Idle
  Poses
  Edits
end

struct Plan
  name: String
  load: Load
  clients: Int
  seconds: Int
end

def scenarios(smoke: Bool) -> List[Plan]
  if smoke
    [
      Plan(name: "join 1", load: Load.Idle, clients: 1, seconds: 0),
      Plan(name: "join 5", load: Load.Idle, clients: 5, seconds: 0),
      Plan(name: "move 5", load: Load.Poses, clients: 5, seconds: 1),
      Plan(name: "edit 3", load: Load.Edits, clients: 3, seconds: 1),
      Plan(name: "idle 5", load: Load.Idle, clients: 5, seconds: 1),
    ]
  else
    [
      Plan(name: "join 1", load: Load.Idle, clients: 1, seconds: 0),
      Plan(name: "join 20", load: Load.Idle, clients: 20, seconds: 0),
      Plan(name: "join 100", load: Load.Idle, clients: 100, seconds: 0),
      Plan(name: "move 100", load: Load.Poses, clients: 100, seconds: 10),
      Plan(name: "edit 20", load: Load.Edits, clients: 20, seconds: 10),
      Plan(name: "idle 100", load: Load.Idle, clients: 100, seconds: 10),
    ]
  end
end

def timed?(plan: Plan) -> Bool = plan.seconds > 0
