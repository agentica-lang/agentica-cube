import Bucket from "../../../src/net/bucket"

def test_a_full_bucket_gives_the_burst_and_then_refuses() -> Result[Void]
  bucket = Bucket.full(5, 1_000)
  for _ in 0...5
    bucket = try Bucket.take(bucket, 1_000)
  end

  Test.eq(Bucket.take(bucket, 1_000).message, "too many packets")
end

def test_tokens_come_back_with_time() -> Result[Void]
  bucket = Bucket.full(5, 0)
  for _ in 0...5
    bucket = try Bucket.take(bucket, 0)
  end

  try Test.error?(Bucket.take(bucket, 100))
  try Test.eq(Bucket.take(bucket, 199).message, "too many packets")
  Test.ok?(Bucket.take(bucket, 200))
end

def test_the_rate_in_steady_state_is_always_allowed() -> Result[Void]
  bucket = Bucket.full(20, 0)
  for tick in 1..400
    bucket = try Bucket.take(bucket, tick * 50)
  end

  ok()
end

def test_a_slow_rate_refills_exactly_between_close_packets() -> Result[Void]
  bucket = Bucket.full(1, 0)
  bucket = try Bucket.take(bucket, 0)
  for tick in 1...1_000
    try Test.error?(Bucket.take(bucket, tick))
  end

  Test.ok?(Bucket.take(bucket, 1_000))
end

def test_the_burst_never_grows_past_the_rate() -> Result[Void]
  bucket = Bucket.full(3, 0)
  for _ in 0...3
    bucket = try Bucket.take(bucket, 3_600_000)
  end

  Test.eq(Bucket.take(bucket, 3_600_000).message, "too many packets")
end
