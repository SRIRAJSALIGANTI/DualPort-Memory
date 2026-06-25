////////////////////////////////////////////////////////////////////////////////
// Interface: memory_if
// Description:
//   Physical signaling interface connecting the verification environment 
//   to the multi-bank memory DUT. 
//
//   Maintains standard DUT port names for raw pin-level assignments while 
//   partitioning execution privileges through Port A and Port B modports.
////////////////////////////////////////////////////////////////////////////////

interface memory_if #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
) (
    input logic clka,
    input logic clkb
);

  // Locked DUT boundary signals
  logic [TOTAL_ADDR_WIDTH-1:0] addra;
  logic [TOTAL_ADDR_WIDTH-1:0] addrb;
  logic [DATA_WIDTH-1:0]       dina;
  logic [DATA_WIDTH-1:0]       dinb;
  logic                        ena;
  logic                        enb;
  logic                        wea;
  logic                        web;
  logic [DATA_WIDTH-1:0]       douta;
  logic [DATA_WIDTH-1:0]       doutb;

  // ---------------------------------------------------------------------------
  // Modports for Verification Components
  // ---------------------------------------------------------------------------
  modport driver_a_mp  (input clka, output ena, wea, addra, dina);
  modport monitor_a_mp (input douta, clka, ena, wea, addra, dina);

  modport driver_b_mp  (input clkb, output enb, web, addrb, dinb);
  modport monitor_b_mp (input doutb, clkb, enb, web, addrb, dinb);

endinterface
