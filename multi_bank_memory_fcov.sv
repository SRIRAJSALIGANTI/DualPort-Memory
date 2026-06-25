////////////////////////////////////////////////////////////////////////////////
// Module: multi_bank_memory_fcov
// Description:
//   Functional coverage monitor bound directly to the multi_bank_memory array.
//   Tracks operational crosses, sub-bank mapping, address boundaries, 
//   simultaneous access collisions, and error-correction scenarios.
////////////////////////////////////////////////////////////////////////////////

module multi_bank_memory_fcov #(
    parameter NUM_BANKS        = 4,
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter BANK_SEL_WIDTH   = $clog2(NUM_BANKS),
    parameter BANK_ADDR_WIDTH  = TOTAL_ADDR_WIDTH - BANK_SEL_WIDTH
) (
    input wire                        clka,
    input wire                        clkb,
    input wire [TOTAL_ADDR_WIDTH-1:0] addra,
    input wire [TOTAL_ADDR_WIDTH-1:0] addrb,
    input wire                        ena,
    input wire                        enb,
    input wire                        wea,
    input wire                        web,
    input wire                        collision_flag_a, 
    input wire                        err_detected_a,   
    input wire                        err_detected_b    
);

  // ---------------------------------------------------------------------------
  // Address Breakdown Helpers
  // ---------------------------------------------------------------------------
  wire [BANK_SEL_WIDTH-1:0]  bank_id_a  = addra[TOTAL_ADDR_WIDTH-1 : BANK_ADDR_WIDTH];
  wire [BANK_SEL_WIDTH-1:0]  bank_id_b  = addrb[TOTAL_ADDR_WIDTH-1 : BANK_ADDR_WIDTH];
  wire [BANK_ADDR_WIDTH-1:0] sub_addr_a = addra[BANK_ADDR_WIDTH-1 : 0];
  wire [BANK_ADDR_WIDTH-1:0] sub_addr_b = addrb[BANK_ADDR_WIDTH-1 : 0];

  wire [1:0] op_a = {ena, wea};
  wire [1:0] op_b = {enb, web};
  
  wire same_bank = (bank_id_a == bank_id_b);
  wire same_addr = (sub_addr_a == sub_addr_b);

  // ---------------------------------------------------------------------------
  // Covergroup 1: Port A Structural Operations
  // ---------------------------------------------------------------------------
  covergroup cg_port_a @(posedge clka);
    option.per_instance = 1;
    option.name = "cg_port_a";

    cp_ena: coverpoint ena {
      bins disabled = {1'b0};
      bins enabled  = {1'b1};
    }

    cp_wea: coverpoint wea {
      bins read  = {1'b0};
      bins write = {1'b1};
    }

    cp_bank_id_a: coverpoint bank_id_a {
      bins banks[] = {[0:NUM_BANKS-1]};
    }

    cp_sub_addr_a: coverpoint sub_addr_a {
      bins min_addr  = {0};
      bins max_addr  = {(1 << BANK_ADDR_WIDTH) - 1};
      bins mid_range = {[1 : (1 << BANK_ADDR_WIDTH) - 2]};
    }

    cross_op_a: cross cp_ena, cp_wea {
      bins write_op = binsof(cp_ena.enabled) && binsof(cp_wea.write);
      bins read_op  = binsof(cp_ena.enabled) && binsof(cp_wea.read);
      bins idle_op  = binsof(cp_ena.disabled);
    }

    cross_bank_a: cross cross_op_a, cp_bank_id_a;
  endgroup

  // ---------------------------------------------------------------------------
  // Covergroup 2: Port B Structural Operations
  // ---------------------------------------------------------------------------
  covergroup cg_port_b @(posedge clkb);
    option.per_instance = 1;
    option.name = "cg_port_b";

    cp_enb: coverpoint enb {
      bins disabled = {1'b0};
      bins enabled  = {1'b1};
    }

    cp_web: coverpoint web {
      bins read  = {1'b0};
      bins write = {1'b1};
    }

    cp_bank_id_b: coverpoint bank_id_b {
      bins banks[] = {[0:NUM_BANKS-1]};
    }

    cp_sub_addr_b: coverpoint sub_addr_b {
      bins min_addr  = {0};
      bins max_addr  = {(1 << BANK_ADDR_WIDTH) - 1};
      bins mid_range = {[1 : (1 << BANK_ADDR_WIDTH) - 2]};
    }

    cross_op_b: cross cp_enb, cp_web {
      bins write_op = binsof(cp_enb.enabled) && binsof(cp_web.write);
      bins read_op  = binsof(cp_enb.enabled) && binsof(cp_web.read);
      bins idle_op  = binsof(cp_enb.disabled);
    }

    cross_bank_b: cross cross_op_b, cp_bank_id_b;
  endgroup

  // ---------------------------------------------------------------------------
  // Covergroup 3: Multi-Port Concurrent Matrix Interactions
  // ---------------------------------------------------------------------------
  covergroup cg_multi_port_cross @(posedge clka);
    option.per_instance = 1;
    option.name = "cg_multi_port_cross";

    cp_active_op_a: coverpoint op_a {
      bins a_idle  = {2'b00, 2'b01};
      bins a_read  = {2'b10};
      bins a_write = {2'b11};
    }

    cp_active_op_b: coverpoint op_b {
      bins b_idle  = {2'b00, 2'b01};
      bins b_read  = {2'b10};
      bins b_write = {2'b11};
    }

    cp_bank_relationship: coverpoint same_bank {
      bins different_banks = {1'b0};
      bins same_bank        = {1'b1};
    }

    cp_addr_relationship: coverpoint same_addr {
      bins different_addresses = {1'b0};
      bins same_address         = {1'b1};
    }

    cp_collisions: coverpoint collision_flag_a {
      bins collision_asserted = {1'b1};
      bins safe_access        = {1'b0};
    }

    cross_concurrent_ports: cross cp_active_op_a, cp_active_op_b, cp_bank_relationship, cp_addr_relationship;
  endgroup

  // ---------------------------------------------------------------------------
  // Covergroup 4: Hamming ECC Decoder Verification
  // ---------------------------------------------------------------------------
  covergroup cg_ecc_error_handling @(posedge clka);
    option.per_instance = 1;
    option.name = "cg_ecc_error_handling";

    cp_ecc_status_a: coverpoint err_detected_a {
      bins clean_read   = {1'b0};
      bins corrected_bit = {1'b1};
    }

    cp_ecc_status_b: coverpoint err_detected_b {
      bins clean_read   = {1'b0};
      bins corrected_bit = {1'b1};
    }
  endgroup

  // ---------------------------------------------------------------------------
  // Dynamic Instance Triggers
  // ---------------------------------------------------------------------------
  cg_port_a             inst_cg_port_a             = new();
  cg_port_b             inst_cg_port_b             = new();
  cg_multi_port_cross   inst_cg_multi_port_cross   = new();
  cg_ecc_error_handling inst_cg_ecc_error_handling = new();

endmodule
