////////////////////////////////////////////////////////////////////////////////
// Module: tb_top
// Description:
//   Top-level verification environment with module-type injection bindings.
////////////////////////////////////////////////////////////////////////////////

`include "../RTL/multi_bank_memory.sv"
`include "memory_if.sv"

module tb_top;
  parameter NUM_BANKS        = 4;
  parameter TOTAL_ADDR_WIDTH = 5;
  parameter DATA_WIDTH       = 8;
  parameter READ_LATENCY     = 4;
  parameter WRITE_LATENCY    = 2;

  reg clk_a_source;
  reg clk_b_source;

  import memory_pkg::*;

  memory_if #(TOTAL_ADDR_WIDTH, DATA_WIDTH) physical_bus (
      .clka(clk_a_source),
      .clkb(clk_b_source)
  );

  test #(TOTAL_ADDR_WIDTH, DATA_WIDTH, READ_LATENCY, WRITE_LATENCY) test_engine;

  // DUT Instantiation
  multi_bank_memory #(
      .NUM_BANKS       (NUM_BANKS),
      .TOTAL_ADDR_WIDTH(TOTAL_ADDR_WIDTH),
      .DATA_WIDTH      (DATA_WIDTH),
      .READ_LATENCY    (READ_LATENCY),
      .WRITE_LATENCY   (WRITE_LATENCY)
  ) target_dut (
      .clka (clk_a_source),
      .clkb (clk_b_source),
      .addra(physical_bus.addra),
      .addrb(physical_bus.addrb),
      .dina (physical_bus.dina),
      .dinb (physical_bus.dinb),
      .ena  (physical_bus.ena),
      .enb  (physical_bus.enb),
      .wea  (physical_bus.wea),
      .web  (physical_bus.web),
      .douta(physical_bus.douta),
      .doutb(physical_bus.doutb)
  );

  initial begin
    clk_a_source = 1'b0;
    clk_b_source = 1'b0;
  end
  
  always #5 clk_a_source = ~clk_a_source;
  always #6 clk_b_source = ~clk_b_source;

  initial begin
    test_engine = new(physical_bus);
    test_engine.run();
  end

  initial begin
    @(test_engine.env_inst.agent_inst_a.agent_complete);
    @(test_engine.env_inst.agent_inst_b.agent_complete);
    #100;
    $display("[TB_SYSTEM] Randomization tests completed successfully.");
    test_engine.env_inst.scoreboard_inst.report();
    $finish;
  end

  // Link Functional Coverage Monitor 
  bind multi_bank_memory multi_bank_memory_fcov #(
      .NUM_BANKS(NUM_BANKS),
      .TOTAL_ADDR_WIDTH(TOTAL_ADDR_WIDTH),
      .DATA_WIDTH(DATA_WIDTH)
  ) u_fcov_bind (
      .clka(clka),
      .clkb(clkb),
      .addra(addra),
      .addrb(addrb),
      .ena(ena),
      .enb(enb),
      .wea(wea),
      .web(web),
      .collision_flag_a(gen_mem_banks[0].ram_bank_inst.collision_flag), 
      .err_detected_a(gen_mem_banks[0].ram_bank_inst.err_status[0]),
      .err_detected_b(gen_mem_banks[0].ram_bank_inst.err_status[1])
  );

  // ---------------------------------------------------------------------------
  // THE FINAL BIND: Targets every decoder instance at its port boundary
  // ---------------------------------------------------------------------------
  bind hamming_decoder tb_error_injector #(
      .CODE_WIDTH(CODE_WIDTH)
  ) u_decoder_coerced_inject (
      .codeword_in(codeword_in)
  );

endmodule
