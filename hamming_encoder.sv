////////////////////////////////////////////////////////////////////////////////
// Module: hamming_encoder
// Description: Generates a standard Single Error Correction (SEC) Hamming code.
//              Directly maps to 'codeword' output to completely vanish 'tmp'.
////////////////////////////////////////////////////////////////////////////////

module hamming_encoder #(
    parameter DATA_WIDTH  = 8, 
    parameter PARITY_BITS = 4, 
    parameter CODE_WIDTH  = DATA_WIDTH + PARITY_BITS  
) (
    input  wire [DATA_WIDTH-1:0] data_in,  
    output reg  [CODE_WIDTH-1:0] codeword  // Changed to reg for direct procedural assignment
);

  // Variable n tracking data_in bit offsets

  always @(*) begin : always_n
    // Clear codeword and reset counter
     bit [2:0] n;

    codeword = {CODE_WIDTH{1'b0}};
    n        = 3'd0;

    // Step 1: Map message bits directly to non-power-of-2 positions in codeword
    for (int i = 1; i <= CODE_WIDTH; i = i + 1) begin
      if ((i & (i - 1)) != 0) begin
        codeword[i-1] = data_in[n];
        n             = n + 3'd1;
      end
    end

    // Step 2: Calculate and insert even parity bits directly into power-of-2 positions
    for (int k = 0; k < PARITY_BITS; k = k + 1) begin
      reg calc_parity;
      calc_parity = 1'b0;
      
      for (int j = 1; j <= CODE_WIDTH; j = j + 1) begin
        // Check if index 'j' is part of the parity tree for parity bit 'k'
        if ((j != (1 << k)) && ((j >> k) & 1'b1)) begin
          calc_parity = calc_parity ^ codeword[j-1]; // Use codeword bits directly
        end
      end
      
      codeword[(1 << k) - 1] = calc_parity;
    end
  end

endmodule
