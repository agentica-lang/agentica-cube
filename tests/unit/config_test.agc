import Config from "../../src/config"

def test_the_defaults() -> Result[Void]
  config = try Config.parse([])
  try Test.eq(config.host, "127.0.0.1")
  try Test.eq(config.port, 25_565)
  try Test.eq(config.handshake_ms, 10_000)
  try Test.eq(config.max_connections, 200)
  Test.eq(config.max_per_address, 10)
end

def test_every_option_can_be_set() -> Result[Void]
  config = try Config.parse([
    "--host", "0.0.0.0", "--port", "0", "--name", "Mini", "--motd", "Hi", "--handshake-ms", "50", "--max-connections",
    "3", "--max-per-address", "2",
  ])

  try Test.eq(config.host, "0.0.0.0")
  try Test.eq(config.port, 0)
  try Test.eq(config.server_name, "Mini")
  try Test.eq(config.motd, "Hi")
  try Test.eq(config.handshake_ms, 50)
  try Test.eq(config.max_connections, 3)
  Test.eq(config.max_per_address, 2)
end

def test_a_value_out_of_range_is_refused() -> Result[Void]
  refused = [
    ["--port", "65536"],
    ["--port", "-1"],
    ["--port", "http"],
    ["--handshake-ms", "0"],
    ["--handshake-ms", "3600001"],
    ["--max-connections", "0"],
    ["--max-per-address", "0"],
    ["--unknown", "1"],
  ]

  for args in refused
    try Test.error?(Config.parse(args))
  end

  ok()
end

def test_the_name_and_the_motd_must_fit_the_wire() -> Result[Void]
  try Test.ok?(Config.parse(["--name", "a" * 64, "--motd", ""]))
  try Test.error?(Config.parse(["--name", "a" * 65]))
  try Test.error?(Config.parse(["--motd", "a" * 65]))
  try Test.error?(Config.parse(["--name", "café"]))
  Test.error?(Config.parse(["--motd", "two\nlines"]))
end
