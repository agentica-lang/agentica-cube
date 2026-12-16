## A folder that a test makes for its files and removes, whatever the test returns.

## Runs `body` with the path of a new folder under `coverage/`, which git ignores.
def within(name: String, body: Fn[String, Result[Void]]) -> Result[Void]
  _ = Dir.mkdir("coverage")
  path = "coverage/#{name}-#{System.pid()}"
  try Dir.mkdir(path)
  result = body.call(path)
  removed = Path.remove(path)
  try result
  removed
end
