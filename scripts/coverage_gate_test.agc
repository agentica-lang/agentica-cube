import Coverage from "coverage"
import Gate from "coverage_gate"

REPORT = <<~LCOV
  SF:src/a.agc
  DA:1,3
  DA:2,0
  DA:3,1
  end_of_record
  SF:tests/support/x.agc
  DA:1,1
  end_of_record
  SF:src/sub/b.agc
  DA:5,0
  end_of_record
LCOV

DECLARATIONS = <<~SRC
  ## Types only.

  import Other from "other"

  struct Point
    x: Int
  end

  export Other.thing
SRC

CODE = <<~SRC
  import Other from "other"

  LIMIT = 3

  # a note
  def f(n: Int) -> Int
    n + LIMIT
  end

  private

  def g() -> Int = 1
SRC

def stat(path: String, lines: Int, hit: Int) -> Gate.FileStat = Gate.FileStat(path: path, lines: lines, hit: hit)

def test_parse_counts_lines_and_hits_of_the_prefix_only() -> Result[Void]
  Test.eq(Gate.parse_lcov(REPORT, "src/"), ok([stat("src/a.agc", 3, 2), stat("src/sub/b.agc", 1, 0)]))
end

def test_parse_refuses_an_empty_report() -> Result[Void]
  try Test.error?(Gate.parse_lcov("", "src/"))
  Test.error?(Gate.parse_lcov("\n\n", "src/"))
end

def test_parse_refuses_a_report_without_the_prefix() -> Result[Void]
  Test.error?(Gate.parse_lcov("SF:tests/a.agc\nDA:1,1\nend_of_record\n", "src/"))
end

def test_parse_refuses_a_malformed_line() -> Result[Void]
  try Test.error?(Gate.parse_lcov("SF:src/a.agc\nDA:1\n", "src/"))
  Test.error?(Gate.parse_lcov("SF:src/a.agc\nDA:1,x\n", "src/"))
end

def test_a_listed_file_with_no_lines_is_kept() -> Result[Void]
  Test.eq(Gate.parse_lcov("SF:src/a.agc\nend_of_record\n", "src/"), ok([stat("src/a.agc", 0, 0)]))
end

def test_percent() -> Result[Void]
  try Test.eq(Gate.percent(1, 3), "33.3%")
  try Test.eq(Gate.percent(2, 3), "66.6%")
  try Test.eq(Gate.percent(5, 5), "100.0%")
  try Test.eq(Gate.percent(0, 5), "0.0%")
  Test.eq(Gate.percent(0, 0), "n/a")
end

def test_a_source_with_a_function_that_the_report_lacks_is_unlisted() -> Result[Void]
  listed = [stat("src/a.agc", 3, 3)]
  sources = [
    Gate.Source(path: "src/a.agc", text: CODE),
    Gate.Source(path: "src/c.agc", text: CODE),
    Gate.Source(path: "src/p.agc", text: DECLARATIONS),
  ]

  Test.eq(Gate.unlisted(listed, sources), ["src/c.agc"])
end

def test_exactly_the_threshold_passes() -> Result[Void]
  Test.assert(Gate.judge([stat("src/a.agc", 10, 8)], [], 80).passed, "80 of 100 must pass")
end

def test_just_under_the_threshold_fails() -> Result[Void]
  Test.assert(not Gate.judge([stat("src/a.agc", 1_000, 799)], [], 80).passed, "79.9 must fail")
end

def test_an_unlisted_file_fails_and_is_named() -> Result[Void]
  verdict = Gate.judge([stat("src/a.agc", 10, 10)], ["src/c.agc"], 80)
  try Test.assert(not verdict.passed, "an unlisted file must fail the gate")
  Test.assert(verdict.report.include?("src/c.agc is not in the report"), "the report must name the file")
end

def test_no_lines_fails() -> Result[Void]
  Test.assert(not Gate.judge([stat("src/a.agc", 0, 0)], [], 0).passed, "zero lines must fail")
end

def test_the_report_names_every_file_and_the_total() -> Result[Void]
  report = Gate.judge([stat("src/a.agc", 4, 3), stat("src/b.agc", 4, 4)], [], 80).report
  Test.eq(report, "  src/a.agc 3/4 (75.0%)\n  src/b.agc 4/4 (100.0%)\ntotal 7/8 lines (87.5%), required 80%")
end

def test_run_names_an_unlisted_source_of_a_nested_folder() -> Result[Void]
  folder = "coverage/gate-test-#{System.pid()}"
  _ = Dir.mkdir("coverage")
  try Dir.mkdir(folder)
  try Dir.mkdir("#{folder}/src")
  try Dir.mkdir("#{folder}/src/nested")
  try File.write_text("#{folder}/src/a.agc", CODE)
  try File.write_text("#{folder}/src/nested/c.agc", CODE)
  try File.write_text("#{folder}/lcov.info", "SF:#{folder}/src/a.agc\nDA:1,1\nend_of_record\n")
  verdict = try Coverage.run("#{folder}/lcov.info", "#{folder}/src", "80")
  try Path.remove("#{folder}/lcov.info")
  try Path.remove("#{folder}/src/nested/c.agc")
  try Path.remove("#{folder}/src/nested")
  try Path.remove("#{folder}/src/a.agc")
  try Path.remove("#{folder}/src")
  try Path.remove(folder)
  try Test.assert(not verdict.passed, "an unlisted nested source must fail the gate")
  Test.assert(verdict.report.include?("#{folder}/src/nested/c.agc is not in the report"), "the report must name it")
end
