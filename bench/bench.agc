## The benchmark of the server: `agentica bench/bench.agc`, from the root of the repository. It starts the server as a
## child process for each scenario, runs players against it and prints a table.

import OP from "std/option_parser"
import {Kind, Opt} from "std/option_parser"
import Crowd from "crowd"
import Machine from "machine"
import Peers from "peers"
import Plan from "plan"
import Report from "report"
import Server from "server"

struct Options
  smoke: Bool
  runs: Int
  only: String
  target: Peers.Target
  env: Map[String, String]
end

def main() -> Void
  case run(OP.run!(OP.parse(parser(), System.args())))
    error(e) ->
      IO.warn("bench failed: #{e.message}")
      System.exit(1)
    ok(_) -> nil
  end
end

private

struct Measured
  metrics: List[Report.Metric]
  warnings: List[String]
end

def parser() -> OP.Parser
  OP.new(
    "bench",
    "Runs players against the server and prints a table",
    [],
    [
      Opt(
        name: "smoke",
        kind: Kind.Flag,
        help: "few players for a second: fails when a scenario does not finish or measures nothing",
      ),
      Opt(name: "runs", kind: Kind.Int, default: "3", min: some(1), help: "runs of each scenario"),
      Opt(name: "only", help: "one scenario by its name (move 100) or a group by its first word (move)"),
      Opt(
        name: "generator",
        default: "flat",
        choices: ["flat", "classic"],
        help: "how the world of the server is made",
      ),
      Opt(name: "profile", help: "write the VM profile of the server to this file"),
      Opt(name: "folded", kind: Kind.Flag, help: "with --profile: folded stacks, not the report"),
      Opt(name: "server", default: "agentica", choices: Peers.KINDS, help: "the server under test"),
      Opt(name: "server-path", help: "cserver's binary, or the folder of MCGalaxy's build"),
      Opt(name: "work", help: "the folder where another server gets a fresh folder for each run"),
      Opt(name: "dotnet", help: "the dotnet that runs MCGalaxy's .NET build, in place of Mono"),
    ],
  )
end

def run(parsed: OP.Parsed) -> Result[Void]
  options = try options(parsed)
  bench(options)
end

def options(parsed: OP.Parsed) -> Result[Options]
  profile = OP.optional_string(parsed, "profile")
  folded = OP.flag(parsed, "folded")
  return error("--folded needs --profile") if profile.none? and folded

  target = try target(parsed)
  if target.kind != Peers.Kind.Agentica and (profile.some? or OP.string(parsed, "generator") != "flat")
    return error("--profile and --generator are for our server only")
  end

  env: Map[String, String] = {}
  case profile
    some(path) -> env = Server.profile_env(path, folded)
    none -> nil
  end

  ok(
    Options(
      smoke: OP.flag(parsed, "smoke"),
      runs: OP.int(parsed, "runs"),
      only: OP.optional_string(parsed, "only").unwrap_or(""),
      target: target,
      env: env,
    ),
  )
end

def bench(options: Options) -> Result[Void]
  plans = Plan.scenarios(options.smoke).select { |plan| options.only == "" or Plan.named?(plan, options.only) }
  return error("no scenario is named #{options.only}") if plans.empty?
  if not options.env.empty? and (plans.length != 1 or options.runs != 1)
    return error("--profile writes one file: choose one scenario with --only and --runs 1")
  end

  machine = try Machine.read()
  setup = try Peers.prepare(options.target)
  runs: List[List[Report.Metric]] = []
  warnings: List[String] = []
  for round in 1..options.runs
    metrics: List[Report.Metric] = []
    for plan in plans
      IO.warn("run #{round} of #{options.runs}: #{plan.name}")
      measured = try measure(plan, options, setup, machine.cores)
      metrics = metrics + measured.metrics
      warnings = warnings + measured.warnings
    end

    runs = runs.push(metrics)
  end

  puts("#{Machine.describe(machine, options.runs)}#{server_note(options.target)}\n")
  puts(Report.table(runs))
  for warning in warnings
    puts("warning: #{warning}")
  end

  ok()
end

def target(parsed: OP.Parsed) -> Result[Peers.Target]
  Peers.target(
    OP.string(parsed, "server"),
    OP.optional_string(parsed, "server-path").unwrap_or(""),
    OP.optional_string(parsed, "work").unwrap_or(""),
    OP.optional_string(parsed, "dotnet").unwrap_or(""),
    server_options(OP.string(parsed, "generator")),
  )
end

def server_note(target: Peers.Target) -> String
  if target.kind == Peers.Kind.Agentica
    ""
  else
    ", server #{target.name}"
  end
end

def server_options(generator: String) -> List[String]
  if generator == "classic"
    ["--generator", "classic", "--seed", "1"]
  else
    []
  end
end

def measure(plan: Plan.Plan, options: Options, setup: Peers.Setup, cores: Int) -> Result[Measured]
  launch = ->(port: Int) { Peers.launch(setup, port) }
  outcome = try Server.serve(options.env, launch) do |server| Crowd.run(server, plan) end
  try Report.verify(plan, outcome)
  ok(Measured(metrics: Report.metrics(plan, outcome), warnings: Report.warnings(plan, outcome, cores)))
end
