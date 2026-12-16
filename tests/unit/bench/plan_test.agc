import Plan from "../../../bench/plan"

def test_a_scenario_is_selected_by_its_name_or_by_its_first_word() -> Result[Void]
  plans = Plan.scenarios(false)
  join_1 = plans[0]
  try Test.eq(plans.select { |plan| Plan.named?(plan, "join 1") }, [join_1])
  try Test.eq(plans.select { |plan| Plan.named?(plan, "join") }.length, 3)
  try Test.eq(plans.select { |plan| Plan.named?(plan, "build+join") }.length, 1)
  Test.eq(plans.select { |plan| Plan.named?(plan, "mov") }, [])
end

def test_the_joiners_are_the_players_after_the_clients() -> Result[Void]
  build = Plan.Plan(name: "build+join 2+3", load: Plan.Load.Edits, clients: 2, seconds: 1, joiners: 3)
  try Test.eq([0, 1, 2, 4].map { |index| Plan.joiner?(build, index) }, [false, false, true, true])
  try Test.eq([0, 1, 2, 4].map { |index| Plan.measured?(build, index) }, [false, false, true, true])
  plain = Plan.Plan(name: "join 2", load: Plan.Load.Idle, clients: 2, seconds: 0, joiners: 0)
  Test.eq([0, 1].map { |index| Plan.measured?(plain, index) }, [true, true])
end
