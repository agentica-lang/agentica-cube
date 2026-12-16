## The limits on live connections.

## Whether a new connection from an address is taken, given the addresses of the live ones.
def admit(live: List[String], address: String, max_total: Int, max_per_address: Int) -> Result[Void]
  return error("server is full") if live.length >= max_total
  if live.select { |other| other == address }.length >= max_per_address
    return error("too many connections from your address")
  end

  ok()
end
