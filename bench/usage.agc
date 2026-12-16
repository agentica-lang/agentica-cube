## What the system says about a process, read from /proc: the CPU time it used and its memory.

struct Usage
  cpu_ms: Int
  rss_kib: Int
  peak_kib: Int
end

def read(pid: Int) -> Result[Usage]
  stat = try File.read_text("/proc/#{pid}/stat")
  status = try File.read_text("/proc/#{pid}/status")
  ok(try parse(stat, status))
end

## The user and system time of /proc/PID/stat, and VmRSS and VmHWM (the peak) of /proc/PID/status.
def parse(stat: String, status: String) -> Result[Usage]
  cpu_ms = try cpu_ms_of(stat)
  rss_kib = try kib_of(status, "VmRSS")
  peak_kib = try kib_of(status, "VmHWM")
  ok(Usage(cpu_ms: cpu_ms, rss_kib: rss_kib, peak_kib: peak_kib))
end

private

# The clock ticks are 100 a second on Linux.
MS_PER_TICK = 10
USER_TICKS = 11
SYSTEM_TICKS = 12

# The fields after the name, which sits in parentheses and may hold spaces: user and system time are fields 14 and 15.
def cpu_ms_of(stat: String) -> Result[Int]
  fields = stat.split(")").last.strip.split(" ")
  return error("no CPU time in the stat of the process") if fields.length <= SYSTEM_TICKS

  user = try fields[USER_TICKS].to_i
  system = try fields[SYSTEM_TICKS].to_i
  ok((user + system) * MS_PER_TICK)
end

def kib_of(status: String, field: String) -> Result[Int]
  line = try status.split("\n").find { |text| text.start_with?("#{field}:") }
  line.split(":").last.strip.split(" ")[0].to_i
end
