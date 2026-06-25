class monitor_b #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) tx_observed;
  virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).monitor_b_mp vif_b;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) mon_mailbox;

  function new(
    virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).monitor_b_mp physical_if,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) out_box
  );
    this.mon_mailbox = out_box;
    this.vif_b       = physical_if;
  endfunction

  task run();
    forever begin
      @(posedge vif_b.clkb);
      #1; // Settle data pins cleanly outside active delta cycle region
      
      tx_observed = new();
      tx_observed.addrb = vif_b.addrb;
      tx_observed.enb   = vif_b.enb;
      tx_observed.web   = vif_b.web;
      tx_observed.dinb  = vif_b.dinb;
      tx_observed.doutb = vif_b.doutb;
      
      mon_mailbox.put(tx_observed);
    end
  endtask
endclass
