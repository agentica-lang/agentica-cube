## The machine and the Agentica of a benchmark: the numbers mean nothing without them.

struct Machine
  agentica: String
  cpu: String
  cores: Int
end

def read() -> Result[Machine]
  running = try Process.spawn_captured(System.executable(), ["--version"])
  version = try Process.output(running, VERSION_WAIT_MS)
  cpuinfo = try File.read_text("/proc/cpuinfo")
  ok(Machine(agentica: version.stdout.strip, cpu: cpu_model(cpuinfo), cores: cores(cpuinfo)))
end

def cores(cpuinfo: String) -> Int = cpuinfo.split("\n").count { |line| line.start_with?("processor") }

def cpu_model(cpuinfo: String) -> String
  line = cpuinfo.split("\n").find { |text| text.start_with?("model name") }.unwrap_or("model name: unknown")
  line.split(":").last.strip
end

def describe(machine: Machine, runs: Int) -> String
  "Agentica #{machine.agentica}, #{machine.cpu}, #{machine.cores} cores, median of #{runs} runs"
end

private

VERSION_WAIT_MS = 10_000
