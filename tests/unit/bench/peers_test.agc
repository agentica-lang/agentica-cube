import Peers from "../../../bench/peers"

def test_our_server_needs_no_build_and_keeps_its_options() -> Result[Void]
  target = try Peers.target("agentica", "", "", "", ["--generator", "classic"], false)
  try Test.eq(target.kind, Peers.Kind.Agentica)
  Test.eq(target.options, ["--generator", "classic"])
end

def test_another_server_needs_its_build_and_a_work_folder() -> Result[Void]
  try Test.error?(Peers.target("cserver", "", "work", "", [], false))
  try Test.error?(Peers.target("mcgalaxy", "build", "", "", [], false))
  try Test.error?(Peers.target("cserver", "build", "work", "dotnet", [], false))
  target = try Peers.target("mcgalaxy", "build", "work", "dotnet", [], false)
  Test.eq(target.kind, Peers.Kind.Mcgalaxy)
end

def test_another_server_takes_neither_our_options_nor_the_profile() -> Result[Void]
  try Test.error?(Peers.target("cserver", "build", "work", "", ["--generator", "classic", "--seed", "1"], false))
  try Test.error?(Peers.target("mcgalaxy", "build", "work", "", [], true))
  target = try Peers.target("agentica", "", "", "", ["--generator", "classic", "--seed", "1"], true)
  Test.eq(target.kind, Peers.Kind.Agentica)
end

def test_cserver_gets_the_port_the_flat_world_and_its_most_connections_from_one_address() -> Result[Void]
  expected = [
    "server-ip=127.0.0.1",
    "server-port=4000",
    "max-players=127",
    "max-connections-per-ip=5",
    "worlds-list=world:256x64x256:flat",
  ]

  Test.eq(Peers.cserver_config(4_000), expected.join("\n") + "\n")
end

def test_mcgalaxy_gets_the_port_and_its_limits_lifted() -> Result[Void]
  expected = [
    "port = 4000",
    "listen-ip = 127.0.0.1",
    "max-players = 127",
    "max-guests = 127",
    "verify-names = false",
    "position-interval = 50",
    "block-spam-check = false",
    "ip-spam-check = false",
    "check-updates = false",
    "HeartbeatURL = http://127.0.0.1:1/heartbeat.jsp",
  ]

  Test.eq(Peers.mcgalaxy_files(4_000).get("properties/server.properties", ""), expected.join("\n") + "\n")
end

def test_every_player_of_mcgalaxy_reaches_the_whole_level_and_may_place_every_block() -> Result[Void]
  files = Peers.mcgalaxy_files(4_000)
  reach = files.get("extra/reach.txt", "").split("\n")
  try Test.eq(reach.length, 128)
  try Test.eq([reach[0], reach[126], reach[127]], ["bench0 8192", "bench126 8192", ""])
  try Test.eq(files.get("properties/place.properties", ""), "7 : 0 :  : \n8 : 0 :  : \n10 : 0 :  : \n")
  try Test.eq(files.get("properties/command.properties", ""), "ReachDistance : 0 :  : \n")
  Test.eq(files.get("levels/level properties/main.properties", ""), "GrassGrowth = false\nPhysics = 0\n")
end
