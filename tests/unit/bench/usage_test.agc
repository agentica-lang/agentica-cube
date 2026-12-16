import Usage from "../../../bench/usage"

STAT = "123 (agentica (x)) S 1 1 1 0 -1 0 0 0 0 0 250 150 0 0 20 0 18 0"
STATUS = "Name:\tagentica\nVmPeak:\t 3000 kB\nVmHWM:\t  2000 kB\nVmRSS:\t  1500 kB\nThreads:\t4\n"

def test_cpu_time_is_the_user_and_system_ticks_in_milliseconds() -> Result[Void]
  usage = try Usage.parse(STAT, STATUS)
  Test.eq(usage.cpu_ms, 4_000)
end

def test_memory_is_the_resident_size_and_the_peak() -> Result[Void]
  usage = try Usage.parse(STAT, STATUS)
  try Test.eq(usage.rss_kib, 1_500)
  Test.eq(usage.peak_kib, 2_000)
end

def test_a_status_without_the_memory_fields_is_an_error() -> Result[Void]
  Test.error?(Usage.parse(STAT, "Name:\tagentica\n"))
end

def test_the_process_of_the_benchmark_can_be_read() -> Result[Void]
  usage = try Usage.read(System.pid())
  Test.assert(usage.rss_kib > 0 and usage.peak_kib >= usage.rss_kib, "the benchmark has memory")
end
