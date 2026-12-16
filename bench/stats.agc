## Medians, percentiles and spreads of the numbers of a benchmark.

struct Spread
  median: Int
  least: Int
  most: Int
end

## The least value that `percent` of the samples do not pass (nearest rank), from how many samples each value has.
def percentile(counts: Map[Int, Int], percent: Int) -> Int
  rank = (counts.values.sum() * percent + 99) / 100
  seen = 0
  for value in counts.keys.sort()
    seen = seen + counts.get(value, 0)
    return value if seen >= rank
  end

  0
end

def spread(values: List[Int]) -> Spread
  Spread(median: percentile(values.tally, 50), least: values.min.unwrap_or(0), most: values.max.unwrap_or(0))
end

def total(counts: Map[Int, Int]) -> Int = counts.values.sum()

def largest(counts: Map[Int, Int]) -> Int = counts.keys.max.unwrap_or(0)
