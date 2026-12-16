## A token bucket for the packets of one client: `rate` a second, and a burst of `rate` at once.

struct Bucket
  rate: Int
  millitokens: Int
  at_ms: Int
end

## A full bucket at the time the client starts.
def full(rate: Int, now_ms: Int) -> Bucket = Bucket(rate: rate, millitokens: rate * PACKET_COST, at_ms: now_ms)

## The bucket after one more packet at this time, or the reason there is no token left. The clock never goes back.
def take(bucket: Bucket, now_ms: Int) -> Result[Bucket]
  refilled = capped(bucket.millitokens + (now_ms - bucket.at_ms) * bucket.rate, bucket.rate * PACKET_COST)
  return error("too many packets") if refilled < PACKET_COST

  ok(Bucket(rate: bucket.rate, millitokens: refilled - PACKET_COST, at_ms: now_ms))
end

private

# Thousandths of a token, so a rate of a few packets a second refills exactly in milliseconds.
PACKET_COST = 1_000

def capped(millitokens: Int, capacity: Int) -> Int
  if millitokens > capacity
    capacity
  else
    millitokens
  end
end
