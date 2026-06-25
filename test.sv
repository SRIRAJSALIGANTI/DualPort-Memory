////////////////////////////////////////////////////////////////////////////////
// Class: test
// Description:
//   Verification test case component. Instantiates the verification 
//   environment class, provides the physical interface routing handle, and 
//   triggers the multi-threaded simulation pipeline to run.
////////////////////////////////////////////////////////////////////////////////

class test #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter READ_LATENCY     = 4,
    parameter WRITE_LATENCY    = 2
);

  // This variable must match the hierarchy call inside tb_top.sv
  environment #(TOTAL_ADDR_WIDTH, DATA_WIDTH, READ_LATENCY, WRITE_LATENCY) env_inst;

  // ---------------------------------------------------------------------------
  // Constructor
  // ---------------------------------------------------------------------------
  function new(virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH) physical_if);
    env_inst = new(physical_if);
  endfunction

  // ---------------------------------------------------------------------------
  // Simulation Step Trigger
  // ---------------------------------------------------------------------------
  task run();
    env_inst.run();
  endtask

endclass
