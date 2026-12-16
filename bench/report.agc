## The numbers of a run as metrics, the table of several runs, and the warnings that tell when the players were the
## limit and not the server.

import Crowd from "crowd"
import Plan from "plan"
import Stats from "stats"

struct Metric
  scenario: String
  name: String
  value: Int
end

## The metrics of one scenario run; the same ones, in the same order, every time.
def metrics(plan: Plan.Plan, outcome: Crowd.Outcome) -> List[Metric]
  if Plan.timed?(plan)
    timed_metrics(plan, outcome)
  else
    joined_metrics(plan, outcome)
  end
end

## A markdown table with a row for each metric: the median of the runs, the least value and the most.
def table(runs: List[List[Metric]]) -> String
  rows = (0...runs[0].length).map { |index| row(runs.map { |run| run[index] }) }
  lines = [line("scenario", "metric", "median", "least", "most"), "|---|---|---:|---:|---:|"] + rows
  lines.join("\n")
end

## An error when a timed scenario measured nothing: no packet of another player arrived, or an edit that did not reach
## every other player (when nobody joins late, that is a number known in advance).
def verify(plan: Plan.Plan, outcome: Crowd.Outcome) -> Result[Void]
  return ok() if not Plan.timed?(plan) or plan.load == Plan.Load.Idle

  received = Stats.total(outcome.latency_ms)
  return error("#{plan.name}: no packet of another player arrived") if received == 0

  due = plan.clients * (plan.clients - 1) * plan.seconds * Plan.PACKET_RATE
  if plan.load == Plan.Load.Edits and plan.joiners == 0 and received != due
    return error("#{plan.name}: #{received} edits arrived, #{due} were due")
  end

  ok()
end

## What the numbers of a run do not show: that the machine or the players, not the server, set the limit.
def warnings(plan: Plan.Plan, outcome: Crowd.Outcome, cores: Int) -> List[String]
  return [] if not Plan.timed?(plan)

  messages: List[String] = []
  expected = plan.clients * plan.seconds * Plan.PACKET_RATE
  sent_percent = (Stats.total(outcome.lag_ms) * 100) / expected
  if plan.load != Plan.Load.Idle and sent_percent < MIN_SENT_PERCENT
    messages = messages.push("#{plan.name}: the players sent #{sent_percent}% of their packets: they are the limit")
  end

  busy_percent = ((outcome.running.server_cpu_ms + outcome.running.bench_cpu_ms) * 100) / outcome.running.wall_ms
  if busy_percent > cores * MAX_BUSY_PERCENT
    messages = messages.push("#{plan.name}: server and benchmark use #{busy_percent}% CPU of #{cores} cores")
  end

  messages
end

private

MIN_SENT_PERCENT = 95
MAX_BUSY_PERCENT = 80
KIB_PER_MIB = 1_024

def joined_metrics(plan: Plan.Plan, outcome: Crowd.Outcome) -> List[Metric]
  [
    metric(plan, "level median (ms)", Stats.percentile(outcome.level_ms, 50)),
    metric(plan, "level max (ms)", Stats.largest(outcome.level_ms)),
    metric(plan, "server cpu (ms)", outcome.joining.server_cpu_ms),
    metric(plan, "rss at start (MiB)", outcome.at_start.rss_kib / KIB_PER_MIB),
    metric(plan, "rss (MiB)", outcome.at_end.rss_kib / KIB_PER_MIB),
    metric(plan, "peak rss (MiB)", outcome.at_end.peak_kib / KIB_PER_MIB),
    metric(plan, "rss after leaving (MiB)", outcome.after_leaving.rss_kib / KIB_PER_MIB),
  ]
end

def timed_metrics(plan: Plan.Plan, outcome: Crowd.Outcome) -> List[Metric]
  running = outcome.running
  load = [
    metric(plan, "server cpu (%)", (running.server_cpu_ms * 100) / running.wall_ms),
    metric(plan, "bench cpu (%)", (running.bench_cpu_ms * 100) / running.wall_ms),
    metric(plan, "rss (MiB)", outcome.at_end.rss_kib / KIB_PER_MIB),
    metric(plan, "peak rss (MiB)", outcome.at_end.peak_kib / KIB_PER_MIB),
  ]

  return load if plan.load == Plan.Load.Idle

  expected = plan.clients * plan.seconds * Plan.PACKET_RATE
  (
    load +
    joiners_metrics(plan, outcome) +
    [
      metric(plan, "latency median (ms)", Stats.percentile(outcome.latency_ms, 50)),
      metric(plan, "latency p99 (ms)", Stats.percentile(outcome.latency_ms, 99)),
      metric(plan, "latency max (ms)", Stats.largest(outcome.latency_ms)),
      metric(plan, "received", Stats.total(outcome.latency_ms)),
      metric(plan, "sent (% of expected)", (Stats.total(outcome.lag_ms) * 100) / expected),
      metric(plan, "send lag p99 (ms)", Stats.percentile(outcome.lag_ms, 99)),
    ]
  )
end

def joiners_metrics(plan: Plan.Plan, outcome: Crowd.Outcome) -> List[Metric]
  return [] if plan.joiners == 0

  [
    metric(plan, "joiners level median (ms)", Stats.percentile(outcome.level_ms, 50)),
    metric(plan, "joiners level max (ms)", Stats.largest(outcome.level_ms)),
  ]
end

def metric(plan: Plan.Plan, name: String, value: Int) -> Metric = Metric(scenario: plan.name, name: name, value: value)

def row(runs: List[Metric]) -> String
  spread = Stats.spread(runs.map { |run| run.value })
  line(runs[0].scenario, runs[0].name, spread.median.to_s, spread.least.to_s, spread.most.to_s)
end

def line(scenario: String, name: String, median: String, least: String, most: String) -> String
  "| #{scenario} | #{name} | #{median} | #{least} | #{most} |"
end
