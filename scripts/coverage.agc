## Fails when the line coverage of a source folder is under a threshold.
## Usage: agentica scripts/coverage.agc LCOV_FILE SOURCE_FOLDER MIN_PERCENT

import Gate from "coverage_gate"

def main() -> Void
  args = System.args()
  if args.length != 3
    IO.warn("usage: coverage.agc LCOV_FILE SOURCE_FOLDER MIN_PERCENT")
    System.exit(2)
  end

  case run(args[0], args[1], args[2])
    ok(verdict) ->
      puts(verdict.report)
      if verdict.passed
        System.exit(0)
      end

      System.exit(1)
    error(e) ->
      IO.warn("coverage: #{e.message}")
      System.exit(1)
  end
end

def run(lcov: String, folder: String, minimum: String) -> Result[Gate.Verdict]
  threshold = try minimum.to_i
  text = try File.read_text(lcov)
  stats = try Gate.parse_lcov(text, "#{folder}/")
  sources = try read_sources(folder)
  ok(Gate.judge(stats, Gate.unlisted(stats, sources), threshold))
end

private

def read_sources(folder: String) -> Result[List[Gate.Source]]
  found: List[Gate.Source] = []
  for name in try Dir.list(folder)
    path = "#{folder}/#{name}"
    info = try File.stat(path)
    if info.kind == "directory"
      found = found + try read_sources(path)
    elsif path.end_with?(".agc")
      found = found.push(Gate.Source(path: path, text: try File.read_text(path)))
    end
  end

  ok(found)
end
