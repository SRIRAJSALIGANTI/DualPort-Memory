////////////////////////////////////////////////////////////////////////////////
// Module: multi_bank_memory
// Description:
//   Combines multiple independent dual-port memory subunits (banks) into a 
//   single continuous global memory address space. 
//
//   Incoming upper address bits determine which specific bank is being targeted,
//   while the lower address bits are routed directly into the chosen bank.
//   Includes synchronous pipelines to match the programmed read latency for the 
//   bank selection routing.
////////////////////////////////////////////////////////////////////////////////
`include "hamming_encoder.sv"
`include "hamming_decoder.sv"
`include "dual_port_ram_ecc.sv"


module multi_bank_memory #(
    parameter NUM_BANKS        = 4,
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter BANK_SEL_WIDTH   = $clog2(NUM_BANKS),
    parameter BANK_ADDR_WIDTH  = TOTAL_ADDR_WIDTH - BANK_SEL_WIDTH,
    parameter READ_LATENCY     = 4,
    parameter WRITE_LATENCY    = 2
) (
    input  wire [TOTAL_ADDR_WIDTH-1:0] addra,
    input  wire [TOTAL_ADDR_WIDTH-1:0] addrb,
    input  wire                        clka,
    input  wire                        clkb,
    input  wire [DATA_WIDTH-1:0]       dina,
    input  wire [DATA_WIDTH-1:0]       dinb,
    input  wire                        ena,
    input  wire                        enb,
    input  wire                        wea,
    input  wire                        web,
    output wire [DATA_WIDTH-1:0]       douta,
    output wire [DATA_WIDTH-1:0]       doutb
);

  // Split components for internal address breakdown
  wire [BANK_ADDR_WIDTH-1:0] sub_addr_a, sub_addr_b;
  wire [BANK_SEL_WIDTH-1:0]  bank_id_a,  bank_id_b;
  
  // Data buses harvesting parallel read streams from individual banks
  wire [DATA_WIDTH-1:0] bank_out_a [0:NUM_BANKS-1];
  wire [DATA_WIDTH-1:0] bank_out_b [0:NUM_BANKS-1];

  // Address Decoding Logic
  assign sub_addr_a = addra[BANK_ADDR_WIDTH-1:0];
  assign sub_addr_b = addrb[BANK_ADDR_WIDTH-1:0];

  assign bank_id_a  = addra[TOTAL_ADDR_WIDTH-1:BANK_ADDR_WIDTH];
  assign bank_id_b  = addrb[TOTAL_ADDR_WIDTH-1:BANK_ADDR_WIDTH];

  // ---------------------------------------------------------------------------
  // Structural Generation: Memory Bank Instantiation Array
  // ---------------------------------------------------------------------------
  genvar i;
  generate
    for (i = 0; i < NUM_BANKS; i = i + 1) begin : gen_mem_banks

      dual_port_ram_ecc #(
          .DATA_WIDTH(DATA_WIDTH),
          .ADDR_WIDTH(BANK_ADDR_WIDTH),
          .READ_LATENCY(READ_LATENCY),
          .WRITE_LATENCY(WRITE_LATENCY)
      ) ram_bank_inst (
          .clka (clka),
          .clkb (clkb),
          .addra(sub_addr_a),
          .addrb(sub_addr_b),
          .dina (dina),
          .dinb (dinb),
          .ena  (ena && (bank_id_a == i)),
          .enb  (enb && (bank_id_b == i)),
          .wea  (wea),
          .web  (web),
          .douta(bank_out_a[i]),
          .doutb(bank_out_b[i])
      );

    end
  endgenerate

  // ---------------------------------------------------------------------------
  // Read Tracking Logic: Delays Selection Index to Align with Pipeline Latency
  // ---------------------------------------------------------------------------
  generate
    if (READ_LATENCY == 0) begin : direct_read
      reg [BANK_SEL_WIDTH-1:0] active_bank_a_reg;
      reg [BANK_SEL_WIDTH-1:0] active_bank_b_reg;
      
      always @(posedge clka) active_bank_a_reg <= bank_id_a;
      always @(posedge clkb) active_bank_b_reg <= bank_id_b;
      
      assign douta = bank_out_a[active_bank_a_reg];
      assign doutb = bank_out_b[active_bank_b_reg];
      
    end else begin : pipelined_read
      reg [BANK_SEL_WIDTH-1:0] delay_bank_a [0:READ_LATENCY];
      reg [BANK_SEL_WIDTH-1:0] delay_bank_b [0:READ_LATENCY];
      
      // Port A selection register tracking pipeline
      always @(posedge clka) begin : pipe_shift_a
        integer j;
        for (j = READ_LATENCY; j > 0; j = j - 1) begin
          delay_bank_a[j] <= delay_bank_a[j-1];
        end
        delay_bank_a[0] <= bank_id_a;
      end
      
      // Port B selection register tracking pipeline
      always @(posedge clkb) begin : pipe_shift_b
        integer j;
        for (j = READ_LATENCY; j > 0; j = j - 1) begin
          delay_bank_b[j] <= delay_bank_b[j-1];
        end
        delay_bank_b[0] <= bank_id_b;
      end
      
      // Select appropriate bank output data based on delayed addresses
      assign douta = bank_out_a[delay_bank_a[READ_LATENCY]];
      assign doutb = bank_out_b[delay_bank_b[READ_LATENCY]];
    end
  endgenerate

endmodule
