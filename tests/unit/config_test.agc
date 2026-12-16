import Config from "../../src/config"

def test_the_defaults() -> Result[Void]
  config = try Config.parse([])
  try Test.eq(config.host, "127.0.0.1")
  try Test.eq(config.port, 25_565)
  try Test.eq(config.handshake_ms, 10_000)
  try Test.eq(config.max_connections, 200)
  try Test.eq([config.width, config.height, config.length], [256, 64, 256])
  try Test.eq(config.ping_ms, 5_000)
  try Test.eq(config.idle_ms, 60_000)
  try Test.eq(config.packet_rate, 100)
  try Test.eq(config.tick_ms, 50)
  try Test.eq(config.world, "world.db")
  Test.eq(config.save_ms, 5_000)
end

def test_every_option_can_be_set() -> Result[Void]
  config = try Config.parse([
    "--host", "0.0.0.0", "--port", "0", "--name", "Mini", "--motd", "Hi", "--handshake-ms", "50", "--max-connections",
    "3", "--width", "8", "--height", "9", "--length", "10", "--ping-ms", "20", "--idle-ms", "400", "--packet-rate",
    "30", "--world", "/srv/mc/level.db", "--save-ms", "200",
  ])

  try Test.eq(config.host, "0.0.0.0")
  try Test.eq(config.port, 0)
  try Test.eq(config.server_name, "Mini")
  try Test.eq(config.motd, "Hi")
  try Test.eq(config.handshake_ms, 50)
  try Test.eq(config.max_connections, 3)
  try Test.eq([config.width, config.height, config.length], [8, 9, 10])
  try Test.eq(config.ping_ms, 20)
  try Test.eq(config.idle_ms, 400)
  try Test.eq(config.packet_rate, 30)
  try Test.eq(config.world, "/srv/mc/level.db")
  Test.eq(config.save_ms, 200)
end

def test_a_value_out_of_range_is_refused() -> Result[Void]
  refused = [
    ["--port", "65536"],
    ["--port", "-1"],
    ["--port", "http"],
    ["--handshake-ms", "0"],
    ["--handshake-ms", "3600001"],
    ["--max-connections", "0"],
    ["--height", "1"],
    ["--width", "257"],
    ["--ping-ms", "0"],
    ["--ping-ms", "25001"],
    ["--packet-rate", "0"],
    ["--packet-rate", "1000001"],
    ["--save-ms", "0"],
    ["--save-ms", "3600001"],
    ["--world", ""],
    ["--world", "world.db?mode=ro"],
    ["--world", "file:world.db"],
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
