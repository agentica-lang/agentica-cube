## The room: the one actor that owns the level and who is online.

import Actor from "std/actor"
import Logger from "std/logger"
import Crowds from "crowd"
import Join from "join"
import Movement from "movement"
import Players from "../players/players"
import Protocol from "../protocol/protocol"
import Savers from "saver"
import Snapshots from "snapshot"
import World from "../world/world"

## What a player gets when it joins: its id, the level packets to send as they are, the level for its bounds and where
## it stands.
struct Welcome
  id: Int
  level: World.Level
  snapshot: Bytes
  spawn: Players.Pose
end

enum Entry
  Welcomed(Welcome)
  Refused(String)
end

module Room
  type Ref = Actor.Ref[State, Msg]

  ## The poses that came in are sent to the others every `tick_ms`.
  def start(level: World.Level, tick_ms: Int) -> Ref
    state = State(
      level: level,
      spawn: Movement.spawn_pose(level),
      crowd: Crowds.new_crowd(),
      senders: {},
      unsaved: Set.new([]),
      snapshot: Snapshots.new(Join.level_packets(level)),
      tick_ms: tick_ms,
    )

    timeout = Actor.Timeout(after_ms: &period, handle: &tick, kind: Actor.TimeoutKind.Deadline)
    Actor.start(Actor.Behaviour(init: -> { state }, handle: &handle, timeout: some(timeout)))
  end

  ## The refusal is worded for the player; an error is a room that does not answer. `send` writes bytes to the client:
  ## it is the only way out of the room. The player is loading until `ready`: it gets nothing before.
  def join(room: Ref, conn: Int, name: String, send: Fn[Bytes, Void]) -> Result[Entry]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Join(conn, name, send, reply) end
  end

  ## The player has been given the level: the room shows it to the others and them to it, once. Never lost, as an edit.
  def ready(room: Ref, conn: Int) -> Result[Void] = Actor.cast(room.address, Msg.Ready(conn), CALL_WAIT_MS)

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

  ## An edit is never lost: the cast waits for a place in the inbox, and an error is a room that did not take it. A
  ## change of the level goes to everybody; a refused or useless edit is answered to the sender with the block there.
  def edit(room: Ref, conn: Int, edit: World.Edit) -> Result[Void]
    Actor.cast(room.address, Msg.Edit(conn, edit), CALL_WAIT_MS)
  end

  ## Like an edit, a message is never lost. The room cleans it and sends it, with the name, to the players shown.
  def say(room: Ref, conn: Int, text: String) -> Result[Void]
    Actor.cast(room.address, Msg.Say(conn, text), CALL_WAIT_MS)
  end

  ## The level as it is and the rows changed since the last call, which forgets them.
  def handover(room: Ref) -> Result[Savers.Handover]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Handover(reply) end
  end

  def roster(room: Ref) -> Result[Players.Roster]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Roster(reply) end
  end

  ## Sends the reason, as a kick, to every player that joined, the loading ones too: dock writes it before it closes.
  def dismiss(room: Ref, reason: String) -> Result[Bool]
    Actor.call(room.address, CALL_WAIT_MS) do |reply| Msg.Dismiss(reason, reply) end
  end

  def stop(room: Ref) -> Result[Void] = Actor.stop(room, STOP_WAIT_MS)

  private

  CALL_WAIT_MS = 5_000
  STOP_WAIT_MS = 5_000

  struct State
    level: World.Level
    spawn: Players.Pose
    crowd: Crowds.Crowd
    senders: Map[Int, Fn[Bytes, Void]]
    unsaved: Set[Int]
    snapshot: Snapshots.Snapshot
    tick_ms: Int
  end

  struct Build
    level: World.Level
    room: Address[Msg]
  end

  enum Msg
    Join(Int, String, Fn[Bytes, Void], Actor.Reply[Entry])
    Ready(Int)
    Leave(Int)
    Move(Int, Players.Pose)
    Edit(Int, World.Edit)
    Say(Int, String)
    Renewed(Bytes)
    Roster(Actor.Reply[Players.Roster])
    Handover(Actor.Reply[Savers.Handover])
    Dismiss(String, Actor.Reply[Bool])
  end

  def handle(state: State, msg: Msg) -> Actor.Step[State]
    case msg
      Msg.Join(conn, name, send, reply) -> Actor.continue(admit(state, conn, name, send, reply))
      Msg.Ready(conn) -> Actor.continue(sent(state, Crowds.ready(state.crowd, conn)))
      Msg.Leave(conn) -> Actor.continue(release(state, conn))
      Msg.Move(conn, pose) -> Actor.continue(state.with(crowd: Crowds.move(state.crowd, conn, pose)))
      Msg.Edit(conn, edit) -> Actor.continue(edited(state, conn, edit))
      Msg.Say(conn, text) -> Actor.continue(sent(state, Crowds.say(state.crowd, conn, text)))
      Msg.Renewed(packets) ->
        Actor.continue(renewing(state.with(snapshot: Snapshots.renewed(state.snapshot, packets))))
      Msg.Roster(reply) ->
        Actor.reply(reply, Crowds.roster(state.crowd))
        Actor.continue(state)
      Msg.Handover(reply) -> Actor.continue(handed_over(state, reply))
      Msg.Dismiss(reason, reply) ->
        kick = Protocol.encode_server(Protocol.ServerPacket.Kick(reason))
        for send in state.senders.values
          send.call(kick)
        end

        Actor.reply(reply, true)
        Actor.continue(state)
    end
  end

  def period(state: State) -> Optional[Int] = some(state.tick_ms)

  def tick(state: State) -> Actor.Step[State] = Actor.continue(sent(state, Crowds.tick(state.crowd)))

  def admit(state: State, conn: Int, name: String, send: Fn[Bytes, Void], reply: Actor.Reply[Entry]) -> State
    case Crowds.join(state.crowd, conn, name, state.spawn, state.snapshot.since)
      error(refusal) ->
        Actor.reply(reply, Entry.Refused(refusal.message))
        state
      ok(entered) ->
        Actor.reply(
          reply,
          Entry.Welcomed(
            Welcome(id: entered.id, level: state.level, snapshot: state.snapshot.packets, spawn: state.spawn),
          ),
        )

        state.with(crowd: entered.crowd, senders: state.senders.put(conn, send))
    end
  end

  def edited(state: State, conn: Int, edit: World.Edit) -> State
    return state if Players.find(Crowds.roster(state.crowd), conn).none?
    return state if not World.inside?(state.level, edit.x, edit.y, edit.z)

    level = World.apply(state.level, edit)
    block = World.get(level, edit.x, edit.y, edit.z)
    change = Protocol.BlockChange(x: edit.x, y: edit.y, z: edit.z, block: block)
    packet = Protocol.encode_server(Protocol.ServerPacket.Block(change))
    if block == World.get(state.level, edit.x, edit.y, edit.z)
      sent(state, Crowds.answer(state.crowd, conn, packet))
    else
      row = World.row_of(level, edit.y, edit.z)
      changed = state.with(
        level: level,
        unsaved: state.unsaved.add(row),
        snapshot: Snapshots.record(state.snapshot, packet),
      )

      sent(renewing(changed), Crowds.changed(state.crowd, packet))
    end
  end

  # The rows are forgotten once the saver has them: a saver that gave up keeps them here.
  def handed_over(state: State, reply: Actor.Reply[Savers.Handover]) -> State
    if Actor.reply(reply, Savers.Handover(level: state.level, rows: state.unsaved))
      state.with(unsaved: Set.new([]))
    else
      state
    end
  end

  def release(state: State, conn: Int) -> State
    case Players.find(Crowds.roster(state.crowd), conn)
      none -> state
      some(player) ->
        update = Crowds.leave(state.crowd, conn)
        online = Players.count(Crowds.roster(update.crowd))
        Logger.info("left", {"name": player.name, "id": player.id.to_s, "online": online.to_s})
        sent(state.with(senders: state.senders.delete(conn)), update)
    end
  end

  # The new snapshot is built from the level as it is now, in a task: the room goes on and what changes meanwhile
  # is kept for the new one by the snapshot.
  def renewing(state: State) -> State
    return state if not Snapshots.due?(state.snapshot)

    inbox: Channel[Msg] = Actor.inbox()
    Task.spawn_link(&build_level, Build(level: state.level, room: inbox.address))
    state.with(snapshot: Snapshots.building(state.snapshot))
  end

  def build_level(job: Build) -> Void
    packets = Join.level_packets(job.level)
    waiting = true
    while waiting
      case Actor.cast(job.room, Msg.Renewed(packets))
        ok(_) -> waiting = false
        error(e) -> waiting = e.is_a?("channel.timeout")
      end
    end
  end

  def sent(state: State, update: Crowds.Update) -> State
    for delivery in update.deliveries
      state.senders.get(delivery.conn).unwrap!.call(delivery.bytes)
    end

    state.with(crowd: update.crowd)
  end
end
