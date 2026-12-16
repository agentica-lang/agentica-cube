import Stats from "../../../bench/stats"

def test_percentile_of_counts_by_value_is_the_nearest_rank() -> Result[Void]
  counts = {1: 2, 5: 1, 10: 1}
  try Test.eq(Stats.percentile(counts, 50), 1)
  try Test.eq(Stats.percentile(counts, 75), 5)
  try Test.eq(Stats.percentile(counts, 99), 10)
  Test.eq(Stats.percentile(counts, 100), 10)
end

def test_percentile_does_not_depend_on_the_order_the_values_came_in() -> Result[Void]
  Test.eq(Stats.percentile({10: 1, 1: 2, 5: 1}, 75), 5)
end

def test_percentile_of_no_samples_is_zero() -> Result[Void]
  empty: Map[Int, Int] = {}
  try Test.eq(Stats.percentile(empty, 99), 0)
  try Test.eq(Stats.total(empty), 0)
  Test.eq(Stats.largest(empty), 0)
end

def test_total_and_largest() -> Result[Void]
  try Test.eq(Stats.total({3: 4, 9: 1}), 5)
  Test.eq(Stats.largest({3: 4, 9: 1}), 9)
end

def test_spread_of_runs_is_the_median_and_both_ends() -> Result[Void]
  try Test.eq(Stats.spread([30, 10, 20]), Stats.Spread(median: 20, least: 10, most: 30))
  try Test.eq(Stats.spread([7]), Stats.Spread(median: 7, least: 7, most: 7))
  Test.eq(Stats.spread([]), Stats.Spread(median: 0, least: 0, most: 0))
end
