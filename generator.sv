////////////////////////////////////////////////////////////////////////////////
// Class: generator
// Description:
//   Stimulus orchestration component. Creates random scenarios, fills them via 
//   randomization, and passes them to downstream drivers. At execution end, 
//   injects an idle recovery transaction to safely reset bus activities.
////////////////////////////////////////////////////////////////////////////////

class generator #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  // Verification handles and communication primitives
  transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) tx_blueprint;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) comm_mailbox;
  
  // Synchronization events
  event seq_complete;
  event ack_from_driver;

  // ---------------------------------------------------------------------------
  // Constructor
  // ---------------------------------------------------------------------------
  function new(
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) out_box, 
    ref event drv_ack, 
    ref event gen_stop
  );
    this.comm_mailbox     = out_box;
    this.ack_from_driver  = drv_ack;
    this.seq_complete     = gen_stop;
  endfunction

  // ---------------------------------------------------------------------------
  // Main Execution Loop
  // ---------------------------------------------------------------------------
  task run(int loop_count);
    repeat (loop_count) begin
      tx_blueprint = new();
      
      if (!tx_blueprint.randomize()) begin
        $display("[GEN_ERROR] Randomization breakdown inside stimulus block");
      end
      
      // Dispatch deep copy of object to mailbox
      comm_mailbox.put(tx_blueprint.copy());
      
      // Hold next generation loop until driver actively finishes processing current tx
      @(ack_from_driver);
    end
    
    // Construct and append a terminal dummy packet to park the memory ports safely
    tx_blueprint     = new();
    tx_blueprint.ena = 1'b0;
    tx_blueprint.enb = 1'b0;
    comm_mailbox.put(tx_blueprint.copy());
    
    @(ack_from_driver);
    
    // Trigger termination notification banner
    ->seq_complete;
  endtask
  
endclass
