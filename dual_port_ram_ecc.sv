////////////////////////////////////////////////////////////////////////////////
// Module: dual_port_ram_ecc
// Description : 
//   A configurable dual-port RAM supporting independent clock domains,
//   pipelined read/write latencies, and integrated ECC protection.
//
//   Refactored with an Early Capture architecture to prevent cross-port 
//   read-write collisions in asynchronous clock environments.
//
//   FIXED: Restored internal tracking wires (err_status) for hierarchical 
//          functional coverage binding in tb_top.
////////////////////////////////////////////////////////////////////////////////

module dual_port_ram_ecc #(
    parameter DATA_WIDTH    = 8,
    parameter ADDR_WIDTH    = 3,
    parameter READ_LATENCY  = 4,
    parameter WRITE_LATENCY = 2
) (
    input  wire                  clka,
    input  wire                  clkb,
    input  wire [ADDR_WIDTH-1:0] addra,
    input  wire [ADDR_WIDTH-1:0] addrb,
    input  wire [DATA_WIDTH-1:0] dina,
    input  wire [DATA_WIDTH-1:0] dinb,
    input  wire                  ena,
    input  wire                  enb,
    input  wire                  wea,
    input  wire                  web,
    output reg  [DATA_WIDTH-1:0] douta,
    output reg  [DATA_WIDTH-1:0] doutb
);

  localparam PARITY_BITS = 4;
  localparam CODE_WIDTH  = DATA_WIDTH + PARITY_BITS;
  localparam RAM_DEPTH   = 1 << ADDR_WIDTH;

  // Memory Storage Matrix
  reg [CODE_WIDTH-1:0] storage_matrix [0:RAM_DEPTH-1];

  // Interconnect Vectors
  wire [CODE_WIDTH-1:0] enc_out [0:1];
  wire [DATA_WIDTH-1:0] dec_out [0:1];
  wire [CODE_WIDTH-1:0] dec_in  [0:1];

  // Decoder internal observation signals for verification/coverage
  wire err_det_a;
  wire err_det_b;
  wire [PARITY_BITS-1:0] syn_a, syn_b;
  wire [$clog2(CODE_WIDTH+1)-1:0] err_pos_a, err_pos_b;

  // FIXED: Internal wire targeted by the hierarchical bind in tb_top.sv
  wire [1:0] err_status = {err_det_b, err_det_a};

  // Write Pipeline Registers
  reg                        wr_active_pipe [0:WRITE_LATENCY-1][0:1];
  reg [ADDR_WIDTH-1:0]       wr_addr_pipe   [0:WRITE_LATENCY-1][0:1];
  reg [CODE_WIDTH-1:0]       wr_data_pipe   [0:WRITE_LATENCY-1][0:1];

  // Read Pipeline Registers 
  reg                        rd_active_pipe [0:READ_LATENCY-1][0:1];
  reg [CODE_WIDTH-1:0]       rd_data_pipe   [0:READ_LATENCY-1][0:1];

  wire collision_flag = (ena && wea && enb && web && (addra == addrb));

  // Instantiate Hamming Codecs
  hamming_encoder #(DATA_WIDTH, PARITY_BITS) enc_port_a (.data_in(dina), .codeword(enc_out[0]));
  hamming_encoder #(DATA_WIDTH, PARITY_BITS) enc_port_b (.data_in(dinb), .codeword(enc_out[1]));

  // Connected error tracking nodes to catch ECC faults for coverage
  hamming_decoder #(DATA_WIDTH, PARITY_BITS) dec_port_a (
      .codeword_in   (dec_in[0]), 
      .data_out      (dec_out[0]),
      .syndrome      (syn_a),
      .error_detected(err_det_a),
      .error_pos     (err_pos_a)
  );
  
  hamming_decoder #(DATA_WIDTH, PARITY_BITS) dec_port_b (
      .codeword_in   (dec_in[1]), 
      .data_out      (dec_out[1]),
      .syndrome      (syn_b),
      .error_detected(err_det_b),
      .error_pos     (err_pos_b)
  );

  // Memory Initialization
  initial begin
    for (int i = 0; i < RAM_DEPTH; i = i + 1) begin
      storage_matrix[i] = {CODE_WIDTH{1'b0}};
    end
  end

  // ===========================================================================
  // PORT A CLOCK DOMAIN
  // ===========================================================================
  always @(posedge clka) begin
    // Write Pipeline
    if (WRITE_LATENCY == 0) begin
      if (ena && wea && !collision_flag) storage_matrix[addra] <= enc_out[0];
    end else begin
      for (int i = WRITE_LATENCY - 1; i > 0; i = i - 1) begin
        wr_active_pipe[i][0] <= wr_active_pipe[i-1][0];
        wr_addr_pipe[i][0]   <= wr_addr_pipe[i-1][0];
        wr_data_pipe[i][0]   <= wr_data_pipe[i-1][0];
      end
      wr_active_pipe[0][0] <= ena && wea;
      wr_addr_pipe[0][0]   <= addra;
      wr_data_pipe[0][0]   <= enc_out[0];

      if (wr_active_pipe[WRITE_LATENCY-1][0] && !collision_flag) begin
        storage_matrix[wr_addr_pipe[WRITE_LATENCY-1][0]] <= wr_data_pipe[WRITE_LATENCY-1][0];
      end
    end

    // Read Pipeline (Early Capture Implementation)
    if (READ_LATENCY == 0) begin
      if (ena && !wea) douta <= dec_out[0];
    end else begin
      for (int i = READ_LATENCY - 1; i > 0; i = i - 1) begin
        rd_active_pipe[i][0] <= rd_active_pipe[i-1][0];
        rd_data_pipe[i][0]   <= rd_data_pipe[i-1][0];
      end
      rd_active_pipe[0][0] <= ena && !wea;
      
      // Freeze the snapshot data immediately at the start of the read command cycle
      rd_data_pipe[0][0]   <= (ena && !wea) ? storage_matrix[addra] : {CODE_WIDTH{1'b0}};

      if (rd_active_pipe[READ_LATENCY-1][0]) begin
        douta <= dec_out[0];
      end
    end
  end

  // ===========================================================================
  // PORT B CLOCK DOMAIN
  // ===========================================================================
  always @(posedge clkb) begin
    // Write Pipeline
    if (WRITE_LATENCY == 0) begin
      if (enb && web && !collision_flag) storage_matrix[addrb] <= enc_out[1];
    end else begin
      for (int i = WRITE_LATENCY - 1; i > 0; i = i - 1) begin
        wr_active_pipe[i][1] <= wr_active_pipe[i-1][1];
        wr_addr_pipe[i][1]   <= wr_addr_pipe[i-1][1];
        wr_data_pipe[i][1]   <= wr_data_pipe[i-1][1];
      end
      wr_active_pipe[0][1] <= enb && web;
      wr_addr_pipe[0][1]   <= addrb;
      wr_data_pipe[0][1]   <= enc_out[1];

      if (wr_active_pipe[WRITE_LATENCY-1][1] && !collision_flag) begin
        storage_matrix[wr_addr_pipe[WRITE_LATENCY-1][1]] <= wr_data_pipe[WRITE_LATENCY-1][1];
      end
    end

    // Read Pipeline (Early Capture Implementation)
    if (READ_LATENCY == 0) begin
      if (enb && !web) doutb <= dec_out[1];
    end else begin
      for (int i = READ_LATENCY - 1; i > 0; i = i - 1) begin
        rd_active_pipe[i][1] <= rd_active_pipe[i-1][1];
        rd_data_pipe[i][1]   <= rd_data_pipe[i-1][1];
      end
      rd_active_pipe[0][1] <= enb && !web;
      
      // Freeze the snapshot data immediately at the start of the read command cycle
      rd_data_pipe[0][1]   <= (enb && !web) ? storage_matrix[addrb] : {CODE_WIDTH{1'b0}};

      if (rd_active_pipe[READ_LATENCY-1][1]) begin
        doutb <= dec_out[1];
      end
    end
  end

  // Decoder Multiplexer Interconnect Routing
  assign dec_in[0] = (READ_LATENCY != 0) ? rd_data_pipe[READ_LATENCY-1][0] : storage_matrix[addra];
  assign dec_in[1] = (READ_LATENCY != 0) ? rd_data_pipe[READ_LATENCY-1][1] : storage_matrix[addrb];

endmodule
