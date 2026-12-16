## Who is online: a player has an id from 0 to 126, a unique name and a pose; a connection owns one player.

import {Pose} from "pose"

struct Player
  conn: Int
  id: Int
  name: String
  pose: Pose
end

struct Roster
  private

  players: Map[Int, Player]
end

struct Joined
  roster: Roster
  id: Int
end

def new_roster() -> Roster = Roster(players: {})

## Adds the player in the lowest free id, or refuses: the name is taken (case ignored) or the roster is full.
def join(roster: Roster, conn: Int, name: String, pose: Pose) -> Result[Joined]
  players = roster.players.values
  return error("name already in use") if players.any? { |player| player.name.downcase == name.downcase }

  id = try free_id(Set.new(players.map { |player| player.id }))
  joined = roster.players.put(conn, Player(conn: conn, id: id, name: name, pose: pose))
  ok(Joined(roster: Roster(players: joined), id: id))
end

## The roster without the player of this connection; a connection that is not in it changes nothing.
def leave(roster: Roster, conn: Int) -> Roster = Roster(players: roster.players.delete(conn))

def find(roster: Roster, conn: Int) -> Optional[Player] = roster.players.get(conn)

## The roster with the new pose of the player of this connection; a connection that is not in it changes nothing.
def move(roster: Roster, conn: Int, pose: Pose) -> Roster
  case find(roster, conn)
    some(player) -> Roster(players: roster.players.put(conn, player.with(pose: pose)))
    none -> roster
  end
end

def count(roster: Roster) -> Int = roster.players.size

def online(roster: Roster) -> List[Player] = roster.players.values

private

MAX_PLAYERS = 127

def free_id(taken: Set[Int]) -> Result[Int]
  for id in 0...MAX_PLAYERS
    return ok(id) if not taken.include?(id)
  end

  error("server is full")
end
