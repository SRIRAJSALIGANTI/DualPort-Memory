////////////////////////////////////////////////////////////////////////////////
// Class: environment
// Description:
//   Top-level verification container (testbench environment). Instantiates 
//   and hooks up Port A and Port B operational agents directly to a cycle-accurate 
//   multi-port scoreboard using dedicated monitor data communication mailboxes.
////////////////////////////////////////////////////////////////////////////////

class environment #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter READ_LATENCY     = 4,
    parameter WRITE_LATENCY    = 2
);

  // Structural sub-component instances
  agent_a    #(TOTAL_ADDR_WIDTH, DATA_WIDTH)                   agent_inst_a;
  agent_b    #(TOTAL_ADDR_WIDTH, DATA_WIDTH)                   agent_inst_b;
  scoreboard #(TOTAL_ADDR_WIDTH, DATA_WIDTH, READ_LATENCY, WRITE_LATENCY) scoreboard_inst;

  // Inter-component observation pipelines
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) obs_mailbox_a;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) obs_mailbox_b;

  // ---------------------------------------------------------------------------
  // Constructor
  // ---------------------------------------------------------------------------
  function new(virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH) physical_if);
    // Allocate the observation communication mailboxes
    obs_mailbox_a = new();
    obs_mailbox_b = new();
    
    // Construct the scoreboard and map its incoming monitor channels
    scoreboard_inst = new(obs_mailbox_a, obs_mailbox_b);
    
    // Construct individual port agents and attach their outbound scoreboard boxes
    agent_inst_a    = new(physical_if, obs_mailbox_a);
    agent_inst_b    = new(physical_if, obs_mailbox_b);
  endfunction

  // ---------------------------------------------------------------------------
  // Concurrent Thread Activation Engine
  // ---------------------------------------------------------------------------
  task run();
    fork
      agent_inst_a.run();
      agent_inst_b.run();
      scoreboard_inst.run();
    join_none
  endtask

endclass
