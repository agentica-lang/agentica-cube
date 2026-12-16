import Crowd from "../../../bench/crowd"
import Plan from "../../../bench/plan"
import Report from "../../../bench/report"
import Usage from "../../../bench/usage"

MOVE = Plan.Plan(name: "move 2", load: Plan.Load.Poses, clients: 2, seconds: 1, joiners: 0)
EDIT = Plan.Plan(name: "edit 2", load: Plan.Load.Edits, clients: 2, seconds: 1, joiners: 0)
BUILD = Plan.Plan(name: "build+join 2+3", load: Plan.Load.Edits, clients: 2, seconds: 1, joiners: 3)
JOIN = Plan.Plan(name: "join 2", load: Plan.Load.Idle, clients: 2, seconds: 0, joiners: 0)

def outcome(lag_ms: Map[Int, Int], server_cpu_ms: Int, bench_cpu_ms: Int) -> Crowd.Outcome
  window = Crowd.Window(wall_ms: 1_000, server_cpu_ms: server_cpu_ms, bench_cpu_ms: bench_cpu_ms)
  usage = Usage.Usage(cpu_ms: 0, rss_kib: 204_800, peak_kib: 307_200)
  Crowd.Outcome(
    joining: window,
    running: window,
    at_start: usage,
    level_ms: {40: 1, 60: 1},
    latency_ms: {10: 3, 50: 1},
    lag_ms: lag_ms,
    at_end: usage,
    after_leaving: usage,
  )
end

def value_of(metrics: List[Report.Metric], name: String) -> Int
  metrics.find { |metric| metric.name == name }.unwrap!.value
end

def has?(metrics: List[Report.Metric], name: String) -> Bool = metrics.any? { |metric| metric.name == name }

def test_a_join_has_the_time_of_the_level_the_cpu_and_the_memory() -> Result[Void]
  metrics = Report.metrics(JOIN, outcome({0: 40}, 500, 100))
  try Test.eq(value_of(metrics, "level median (ms)"), 40)
  try Test.eq(value_of(metrics, "level max (ms)"), 60)
  try Test.eq(value_of(metrics, "server cpu (ms)"), 500)
  try Test.eq(value_of(metrics, "rss at start (MiB)"), 200)
  Test.eq(value_of(metrics, "peak rss (MiB)"), 300)
end

def test_a_load_has_the_percent_of_cpu_and_the_latency() -> Result[Void]
  metrics = Report.metrics(MOVE, outcome({0: 40}, 500, 100))
  try Test.eq(value_of(metrics, "server cpu (%)"), 50)
  try Test.eq(value_of(metrics, "bench cpu (%)"), 10)
  try Test.eq(value_of(metrics, "latency median (ms)"), 10)
  try Test.eq(value_of(metrics, "latency p99 (ms)"), 50)
  try Test.eq(value_of(metrics, "received"), 4)
  try Test.eq(value_of(metrics, "sent (% of expected)"), 100)
  Test.assert(not has?(metrics, "joiners level median (ms)"), "only a plan with joiners has their level time")
end

def test_the_table_has_a_row_for_each_metric_with_the_median_and_both_ends() -> Result[Void]
  runs = [30, 10, 20].map { |value| [Report.Metric(scenario: "move 2", name: "latency p99 (ms)", value: value)] }
  header = "| scenario | metric | median | least | most |\n|---|---|---:|---:|---:|"
  Test.eq(Report.table(runs), "#{header}\n| move 2 | latency p99 (ms) | 20 | 10 | 30 |")
end

def test_players_that_miss_their_rate_are_the_limit() -> Result[Void]
  try Test.eq(Report.warnings(MOVE, outcome({0: 40}, 500, 100), 8), [])
  slow = Report.warnings(MOVE, outcome({0: 20}, 500, 100), 8)
  try Test.eq(slow.length, 1)
  Test.assert(slow[0].include?("they are the limit"), "the warning says who is the limit")
end

def test_a_machine_with_no_idle_cores_is_saturated() -> Result[Void]
  busy = Report.warnings(MOVE, outcome({0: 40}, 5_000, 2_000), 8)
  try Test.eq(busy.length, 1)
  Test.assert(busy[0].include?("700% CPU of 8 cores"), "the warning gives the use")
end

def test_a_join_has_no_warnings() -> Result[Void] = Test.eq(Report.warnings(JOIN, outcome({}, 5_000, 2_000), 2), [])

def test_a_load_that_received_nothing_is_an_error() -> Result[Void]
  nothing = outcome({0: 40}, 500, 100).with(latency_ms: {})
  try Test.error?(Report.verify(MOVE, nothing))
  try Test.ok?(Report.verify(MOVE, outcome({0: 40}, 500, 100)))
  try Test.ok?(Report.verify(JOIN, nothing))
  Test.error?(Report.verify(EDIT, nothing))
end

def test_the_edits_that_arrive_are_exactly_those_due_to_the_other_players() -> Result[Void]
  due = outcome({0: 40}, 500, 100).with(latency_ms: {1: 40})
  try Test.ok?(Report.verify(EDIT, due))
  try Test.error?(Report.verify(EDIT, due.with(latency_ms: {1: 39})))
  try Test.error?(Report.verify(EDIT, due.with(latency_ms: {1: 41})))
  Test.error?(Report.verify(BUILD, due.with(latency_ms: {1: 41})))
end

def test_the_joiners_of_a_build_have_their_own_level_time() -> Result[Void]
  metrics = Report.metrics(BUILD, outcome({0: 40}, 500, 100))
  try Test.eq(value_of(metrics, "joiners level median (ms)"), 40)
  try Test.eq(value_of(metrics, "joiners level max (ms)"), 60)
  Test.ok?(Report.verify(BUILD, outcome({0: 40}, 500, 100).with(latency_ms: {1: 40})))
end
