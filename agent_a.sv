////////////////////////////////////////////////////////////////////////////////
// Class: agent_a
// Description:
//   Container component for Port A. Groups the stimulus generator, driver, 
//   and passive monitor into a single execution wrapper. Manages the 
//   internal transaction mailboxes and controls the thread fork/join life cycle.
////////////////////////////////////////////////////////////////////////////////

class agent_a #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  // Verification component instances
  driver_a  #(TOTAL_ADDR_WIDTH, DATA_WIDTH) driver_inst;
  monitor_a #(TOTAL_ADDR_WIDTH, DATA_WIDTH) monitor_inst;
  generator #(TOTAL_ADDR_WIDTH, DATA_WIDTH) generator_inst;

  // Inter-thread synchronization handles
  event drv_handshake;
  event gen_finished;
  event agent_complete;

  // Communication channels
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) tx_stream_mailbox;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) scoreboard_mailbox;
  
  // Physical boundary hook
  virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH) vif_a;

  // ---------------------------------------------------------------------------
  // Constructor
  // ---------------------------------------------------------------------------
  function new(
    virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH) physical_if,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) out_to_scoreboard
  );
    this.vif_a              = physical_if;
    this.scoreboard_mailbox = out_to_scoreboard;
    
    // Allocate internal generator-to-driver pipeline
    tx_stream_mailbox       = new();
    
    // Connect tracking blocks and handle hooks
    generator_inst = new(tx_stream_mailbox, drv_handshake, gen_finished);
    driver_inst    = new(physical_if.driver_a_mp, tx_stream_mailbox, drv_handshake);
    monitor_inst   = new(physical_if.monitor_a_mp, scoreboard_mailbox);
  endfunction

  // ---------------------------------------------------------------------------
  // Execution Control Engine
  // ---------------------------------------------------------------------------
  task run();
    // Launch all localized verification threads concurrently
    fork
      driver_inst.run();
      monitor_inst.run();
      generator_inst.run(2000);
    join_none

    // Wait until the stimulus sequence gracefully concludes
    wait(gen_finished.triggered);
    ->agent_complete;
  endtask

endclass
