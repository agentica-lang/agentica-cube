## The saver: a task that keeps the store up to date with the level, so that no write of a disk runs in the room.

import Logger from "std/logger"
import World from "../world/world"

## The level as it is now and the numbers of the rows changed since the last hand-over.
struct Handover
  level: World.Level
  rows: Set[Int]
end

module Saver
  struct Ref
    task: Task[Result[Void]]
    stop_signal: Channel[Bool]
  end

  ## Asks `handover` for what changed every `period_ms` and saves it. Rows whose save failed are saved again with the
  ## next ones: the level goes on being played.
  def start(store: World.Store, handover: Fn[Result[Handover]], period_ms: Int) -> Ref
    stop_signal: Channel[Bool] = Channel.new(1)
    task = Task.spawn(&run, Job(store: store, handover: handover, period_ms: period_ms, stop_signal: stop_signal))
    Ref(task: task, stop_signal: stop_signal)
  end

  ## Saves what changed a last time, without a retry, and ends: the room still answers. The wait has no limit, since a
  ## save is bounded by the disk and the lock timeout of the store. The error says how many rows were not saved, or
  ## that the saver crashed.
  def stop(saver: Ref) -> Result[Void]
    _ = saver.stop_signal.send(true, 0)
    Task.await(saver.task)
  end

  private

  struct Job
    store: World.Store
    handover: Fn[Result[Handover]]
    period_ms: Int
    stop_signal: Channel[Bool]
  end

  # What a round leaves: the rows that are not saved, and whether the room answered.
  struct Left
    rows: Set[Int]
    answered: Bool
  end

  def run(job: Job) -> Result[Void]
    left = Left(rows: Set.new([]), answered: true)
    stopping = false
    while not stopping
      stopping = job.stop_signal.recv(job.period_ms).ok?
      left = flush(job, left.rows)
    end

    return error("the room did not answer at the last save: its changed rows were not saved") if not left.answered
    return ok() if left.rows.empty?

    error("#{left.rows.size} changed rows were not saved")
  end

  def flush(job: Job, unsaved: Set[Int]) -> Left
    case job.handover.call()
      error(e) ->
        Logger.warning("nothing to save from the room", {"error": e.message})
        Left(rows: unsaved, answered: false)
      ok(taken) -> Left(rows: save(job.store, taken.level, unsaved.union(taken.rows)), answered: true)
    end
  end

  def save(store: World.Store, level: World.Level, rows: Set[Int]) -> Set[Int]
    return rows if rows.empty?

    case store.save.call(World.rows_at(level, rows))
      ok(_) ->
        Logger.info("saved", {"rows": rows.size.to_s})
        Set.new([])
      error(e) ->
        Logger.err("save failed", {"rows": rows.size.to_s, "error": e.message})
        rows
    end
  end
end
