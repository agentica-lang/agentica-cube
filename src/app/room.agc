## The room: the one actor that owns the level and who is online.

import Actor from "std/actor"
import Logger from "std/logger"
import Movement from "movement"
import Players from "../players/players"
import Protocol from "../protocol/protocol"
import World from "../world/world"

## What a player gets when it joins: its id, the level and where it stands.
struct Welcome
  id: Int
  level: World.Level
  spawn: Players.Pose
end

enum Entry
  Welcomed(Welcome)
  Refused(String)
end

module Room
  type Ref = Actor.Ref[State, Msg]

  def start(level: World.Level) -> Ref
    state = State(level: level, spawn: Movement.spawn_pose(level), roster: Players.new_roster(), senders: {})
    Actor.start(Actor.Behaviour(init: -> { state }, handle: &handle))
  end

  ## The refusal is worded for the player; an error is a room that does not answer. `send` writes bytes to the client:
  ## it is the only way out of the room.
  def join(room: Ref, conn: Int, name: String, send: Fn[Bytes, Void]) -> Result[Entry]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Join(conn, name, send, reply) end
  end

  ## Frees the entry of the connection, once. A full inbox is waited for again; a room that is gone needs no leave.
  def leave(room: Ref, conn: Int) -> Void
    waiting = true
    while waiting
      case Actor.cast(room.address, Msg.Leave(conn))
        ok(_) -> waiting = false
        error(e) -> waiting = e.is_a?("channel.timeout")
      end
    end
  end

  ## Whether the room took the pose: it never waits, and a pose that finds the inbox full is dropped.
  def move(room: Ref, conn: Int, pose: Players.Pose) -> Bool = Actor.cast(room.address, Msg.Move(conn, pose), 0).ok?

  ## An edit is never lost: the cast waits for a place in the inbox, and an error is a room that did not take it. The
  ## room answers the sender with the block that is really there.
  def edit(room: Ref, conn: Int, edit: World.Edit) -> Result[Void]
    Actor.cast(room.address, Msg.Edit(conn, edit), CALL_WAIT_MS)
  end

  def roster(room: Ref) -> Result[Players.Roster]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Roster(reply) end
  end

  def stop(room: Ref) -> Result[Void] = Actor.stop(room, STOP_WAIT_MS)

  private

  CALL_WAIT_MS = 5_000
  STOP_WAIT_MS = 5_000

  struct State
    level: World.Level
    spawn: Players.Pose
    roster: Players.Roster
    senders: Map[Int, Fn[Bytes, Void]]
  end

  enum Msg
    Join(Int, String, Fn[Bytes, Void], Actor.Reply[Entry])
    Leave(Int)
    Move(Int, Players.Pose)
    Edit(Int, World.Edit)
    Roster(Actor.Reply[Players.Roster])
  end

  def handle(state: State, msg: Msg) -> Actor.Step[State]
    case msg
      Msg.Join(conn, name, send, reply) -> Actor.continue(admit(state, conn, name, send, reply))
      Msg.Leave(conn) -> Actor.continue(release(state, conn))
      Msg.Move(conn, pose) -> Actor.continue(state.with(roster: Players.move(state.roster, conn, pose)))
      Msg.Edit(conn, edit) -> Actor.continue(edited(state, conn, edit))
      Msg.Roster(reply) ->
        Actor.reply(reply, state.roster)
        Actor.continue(state)
    end
  end

  def admit(state: State, conn: Int, name: String, send: Fn[Bytes, Void], reply: Actor.Reply[Entry]) -> State
    case Players.join(state.roster, conn, name, state.spawn)
      error(refusal) ->
        Actor.reply(reply, Entry.Refused(refusal.message))
        state
      ok(joined) ->
        Actor.reply(reply, Entry.Welcomed(Welcome(id: joined.id, level: state.level, spawn: state.spawn)))
        state.with(roster: joined.roster, senders: state.senders.put(conn, send))
    end
  end

  def edited(state: State, conn: Int, edit: World.Edit) -> State
    case state.senders.get(conn)
      none -> state
      some(send) ->
        return state if not World.inside?(state.level, edit.x, edit.y, edit.z)

        level = World.apply(state.level, edit).unwrap_or(state.level)
        change = Protocol.BlockChange(x: edit.x, y: edit.y, z: edit.z, block: World.get(level, edit.x, edit.y, edit.z))
        send.call(Protocol.encode_server(Protocol.ServerPacket.Block(change)))
        state.with(level: level)
    end
  end

  def release(state: State, conn: Int) -> State
    case Players.find(state.roster, conn)
      none -> state
      some(player) ->
        roster = Players.leave(state.roster, conn)
        Logger.info("left", {"name": player.name, "id": player.id.to_s, "online": Players.count(roster).to_s})
        state.with(roster: roster, senders: state.senders.delete(conn))
    end
  end
end
