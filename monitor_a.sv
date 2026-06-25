class monitor_a #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) tx_observed;
  virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).monitor_a_mp vif_a;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) mon_mailbox;

  function new(
    virtual memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH).monitor_a_mp physical_if,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) out_box
  );
    this.mon_mailbox = out_box;
    this.vif_a       = physical_if;
  endfunction

  task run();
    forever begin
      @(posedge vif_a.clka);
      #1; // Settle data pins cleanly outside active delta cycle region
      
      tx_observed = new();
      tx_observed.addra = vif_a.addra;
      tx_observed.ena   = vif_a.ena;
      tx_observed.wea   = vif_a.wea;
      tx_observed.dina  = vif_a.dina;
      tx_observed.douta = vif_a.douta;
      
      mon_mailbox.put(tx_observed);
    end
  endtask
endclass
