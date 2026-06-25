////////////////////////////////////////////////////////////////////////////////
// Package: memory_pkg
// Description:
//   Compilation envelope enclosing the entire dual-port verification suite.
//   Sequentially compiles the class-based components from the basic data 
//   packet layer up to the environment control and test structures.
////////////////////////////////////////////////////////////////////////////////

package memory_pkg;

  `include "transaction.sv"
  `include "generator.sv"
  `include "driver_a.sv"
  `include "monitor_a.sv"
  `include "agent_a.sv"
  `include "driver_b.sv"
  `include "monitor_b.sv"
  `include "agent_b.sv"
  `include "scoreboard.sv"
  `include "environment.sv"
  `include "test.sv"

endpackage
