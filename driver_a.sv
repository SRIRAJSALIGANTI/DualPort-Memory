class driver_a #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).driver_a_mp vif_a;
  transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) tx_active;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) comm_mailbox;
  event ack_from_driver;

  function new(
    virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).driver_a_mp physical_if,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) in_box, 
    ref event drv_ack
  );
    this.vif_a           = physical_if;
    this.comm_mailbox    = in_box;
    this.ack_from_driver = drv_ack;
  endfunction

  task run();
    forever begin
      comm_mailbox.get(tx_active);
      
      @(negedge vif_a.clka);
      vif_a.addra <= tx_active.addra;
      vif_a.ena   <= tx_active.ena;
      vif_a.wea   <= tx_active.wea;
      
      // Inject single-bit fault on Port A data pins
      if (tx_active.ena && tx_active.wea && tx_active.inject_error_a) begin
        vif_a.dina <= tx_active.dina ^ (1'b1 << tx_active.error_bit_pos_a);
        $display("[DRV_A_ECC] Injecting single-bit fault. Original: %0h | Corrupted Pin: %0h", 
                 tx_active.dina, tx_active.dina ^ (1'b1 << tx_active.error_bit_pos_a));
      end else begin
        vif_a.dina <= tx_active.dina;
      end
      
      // FIXED: Wait for the active positive clock edge to finish 
      // before acknowledging. This gives the monitor and functional coverage 
      // models time to sample the active transaction states cleanly.
      @(posedge vif_a.clka);
      #1;
      ->ack_from_driver;
      
      vif_a.wea   <= 1'b0;
      vif_a.ena   <= 1'b0;
    end
  endtask
endclass
