import Machine from "../../../bench/machine"

CPUINFO = "processor\t: 0\nmodel name\t: Some CPU\nflags\t: fpu\n\nprocessor\t: 1\nmodel name\t: Some CPU\n"

def test_the_cores_are_the_processors_listed() -> Result[Void] = Test.eq(Machine.cores(CPUINFO), 2)

def test_the_model_is_the_first_name_listed() -> Result[Void]
  try Test.eq(Machine.cpu_model(CPUINFO), "Some CPU")
  Test.eq(Machine.cpu_model("flags\t: fpu\n"), "unknown")
end

def test_a_description_has_the_version_the_cpu_and_the_cores() -> Result[Void]
  machine = Machine.Machine(agentica: "0.45.2", cpu: "Some CPU", cores: 8)
  Test.eq(Machine.describe(machine, 3), "Agentica 0.45.2, Some CPU, 8 cores, median of 3 runs")
end
