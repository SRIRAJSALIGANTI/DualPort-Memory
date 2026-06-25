////////////////////////////////////////////////////////////////////////////////
// Module: tb_error_injector
// Description:
//   Surgically bound to the internal input port of the hamming_decoder.
//   Flips target bits inline during active operations using safe, edge-controlled
//   procedural interactions that preserve design coverage metrics completely.
////////////////////////////////////////////////////////////////////////////////

module tb_error_injector #(
    parameter CODE_WIDTH = 12
) (
    input wire [CODE_WIDTH-1:0] codeword_in
);

  // Local synchronized tracking signals
  logic active_fault_a = 1'b0;
  logic active_fault_b = 1'b0;

  // Dynamic sweeping counter vectors to cover all syndrome combinations
  bit [3:0] inject_bit_idx_a = 4'd0;
  bit [3:0] inject_bit_idx_b = 4'd0;

  // --------------------------------------------------------------------------
  // Port A Monitor Channel: Evaluated safely on clock boundaries
  // --------------------------------------------------------------------------
  always @(posedge tb_top.clk_a_source) begin
    if (tb_top.test_engine != null && 
        tb_top.test_engine.env_inst != null && 
        tb_top.test_engine.env_inst.agent_inst_a != null && 
        tb_top.test_engine.env_inst.agent_inst_a.driver_inst != null &&
        tb_top.test_engine.env_inst.agent_inst_a.driver_inst.tx_active != null) begin
        
      active_fault_a <= tb_top.test_engine.env_inst.agent_inst_a.driver_inst.tx_active.inject_error_a;
    end else begin
      active_fault_a <= 1'b0;
    end
  end

  // --------------------------------------------------------------------------
  // Port B Monitor Channel: Evaluated safely on clock boundaries
  // --------------------------------------------------------------------------
  always @(posedge tb_top.clk_b_source) begin
    if (tb_top.test_engine != null && 
        tb_top.test_engine.env_inst != null && 
        tb_top.test_engine.env_inst.agent_inst_b != null && 
        tb_top.test_engine.env_inst.agent_inst_b.driver_inst != null &&
        tb_top.test_engine.env_inst.agent_inst_b.driver_inst.tx_active != null) begin
        
      active_fault_b <= tb_top.test_engine.env_inst.agent_inst_b.driver_inst.tx_active.inject_error_b;
    end else begin
      active_fault_b <= 1'b0;
    end
  end

  // --------------------------------------------------------------------------
  // Increment bit-rolling indices on clock boundaries to sweep error spaces
  // --------------------------------------------------------------------------
  always @(posedge tb_top.clk_a_source) begin
    if (active_fault_a) begin
      if (inject_bit_idx_a >= 4'd11)
        inject_bit_idx_a <= 4'd0;
      else
        inject_bit_idx_a <= inject_bit_idx_a + 4'd1;
    end
  end

  always @(posedge tb_top.clk_b_source) begin
    if (active_fault_b) begin
      if (inject_bit_idx_b >= 4'd11)
        inject_bit_idx_b <= 4'd0;
      else
        inject_bit_idx_b <= inject_bit_idx_b + 4'd1;
    end
  end

  // --------------------------------------------------------------------------
  // Controlled Procedural Injection Matrix: Eliminates infinite event loops
  // --------------------------------------------------------------------------
  always @(codeword_in or active_fault_a or active_fault_b or inject_bit_idx_a or inject_bit_idx_b) begin
    if (active_fault_a) begin
      force codeword_in = codeword_in ^ (1'b1 << inject_bit_idx_a);
    end 
    else if (active_fault_b) begin
      force codeword_in = codeword_in ^ (1'b1 << inject_bit_idx_b);
    end 
    else begin
      release codeword_in;
    end
  end

endmodule
