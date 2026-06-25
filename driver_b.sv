class driver_b #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).driver_b_mp vif_b;
  transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) tx_active;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) comm_mailbox;
  event ack_from_driver;

  function new(
    virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).driver_b_mp physical_if,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) in_box, 
    ref event drv_ack
  );
    this.vif_b           = physical_if;
    this.comm_mailbox    = in_box;
    this.ack_from_driver = drv_ack;
  endfunction

  task run();
    forever begin
      comm_mailbox.get(tx_active);
      
      @(negedge vif_b.clkb);
      vif_b.addrb <= tx_active.addrb;
      vif_b.enb   <= tx_active.enb;
      vif_b.web   <= tx_active.web;
      
      // Inject single-bit fault on Port B data pins
      if (tx_active.enb && tx_active.web && tx_active.inject_error_b) begin
        vif_b.dinb <= tx_active.dinb ^ (1'b1 << tx_active.error_bit_pos_b);
        $display("[DRV_B_ECC] Injecting single-bit fault. Original: %0h | Corrupted Pin: %0h", 
                 tx_active.dinb, tx_active.dinb ^ (1'b1 << tx_active.error_bit_pos_b));
      end else begin
        vif_b.dinb <= tx_active.dinb;
      end
      
      // FIXED: Wait for the active positive clock edge to finish 
      // before acknowledging. This gives the monitor and functional coverage 
      // models time to sample the active transaction states cleanly.
      @(posedge vif_b.clkb);
      #1;
      ->ack_from_driver;
      
      vif_b.web   <= 1'b0;
      vif_b.enb   <= 1'b0;
    end
  endtask
endclass
