## The coverage gate: line coverage of the files under a source folder, from an LCOV report.

struct FileStat
  path: String
  lines: Int
  hit: Int
end

struct Source
  path: String
  text: String
end

struct Verdict
  passed: Bool
  report: String
end

## Per-file stats of the `SF:` records under `prefix`; an empty report or one with no such file is an error.
def parse_lcov(text: String, prefix: String) -> Result[List[FileStat]]
  stats: List[FileStat] = []
  path = ""
  lines = 0
  hit = 0
  for line in text.split("\n")
    if line.start_with?("SF:")
      stats = stats + finished(path, lines, hit, prefix)
      path = line.slice(3, line.length - 3).strip
      lines = 0
      hit = 0
    elsif line.start_with?("DA:")
      counted = try executions(line)
      lines = lines + 1

      if counted > 0
        hit = hit + 1
      end
    end
  end

  stats = stats + finished(path, lines, hit, prefix)
  return error("the coverage report has no file under #{prefix}") if stats.empty?

  ok(stats)
end

## The sources with a function that the report does not list: no test loaded them.
def unlisted(stats: List[FileStat], sources: List[Source]) -> List[String]
  listed = stats.map { |stat| stat.path }
  sources
    |> select(->(source) { defines?(source.text) and not listed.include?(source.path) })
    |> map(->(source) { source.path })
end

def judge(stats: List[FileStat], missing: List[String], threshold: Int) -> Verdict
  lines = stats.map { |stat| stat.lines }.sum
  hit = stats.map { |stat| stat.hit }.sum
  rows = stats.map { |stat| "  #{stat.path} #{stat.hit}/#{stat.lines} (#{percent(stat.hit, stat.lines)})" }
  absent = missing.map { |path| "  #{path} is not in the report: no test loads it" }
  total = "total #{hit}/#{lines} lines (#{percent(hit, lines)}), required #{threshold}%"
  passed = missing.empty? and lines > 0 and hit * 100 >= threshold * lines
  Verdict(passed: passed, report: (rows + absent + [total]).join("\n"))
end

def percent(hit: Int, lines: Int) -> String
  return "n/a" if lines == 0

  tenths = (hit * 1_000) / lines
  "#{tenths / 10}.#{tenths % 10}%"
end

private

def finished(path: String, lines: Int, hit: Int, prefix: String) -> List[FileStat]
  if path.start_with?(prefix)
    [FileStat(path: path, lines: lines, hit: hit)]
  else
    []
  end
end

def executions(line: String) -> Result[Int]
  fields = line.slice(3, line.length - 3).split(",")
  return error("malformed coverage line: #{line}") if fields.length < 2

  fields[1].strip.to_i
end

def defines?(text: String) -> Bool = text.split("\n").any? { |row| row.start_with?("def ") }
