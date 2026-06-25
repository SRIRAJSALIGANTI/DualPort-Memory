////////////////////////////////////////////////////////////////////////////////
// Class: transaction
// Description:
//   Data container encapsulating a single operational sequence for both Port A
//   and Port B. Enhanced with transaction-level random error injection fields.
////////////////////////////////////////////////////////////////////////////////

class transaction #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8
);

  // Locked boundary signals matching the interface and DUT pins
  rand bit [TOTAL_ADDR_WIDTH-1:0] addra;
  rand bit [TOTAL_ADDR_WIDTH-1:0] addrb;
  rand bit [DATA_WIDTH-1:0]       dina;
  rand bit [DATA_WIDTH-1:0]       dinb;
  rand bit                        ena;
  rand bit                        enb;
  rand bit                        wea;
  rand bit                        web;
       bit [DATA_WIDTH-1:0]       douta;
       bit [DATA_WIDTH-1:0]       doutb;

  // FIX TASK 1: Dynamic error parameters for transaction execution
  rand bit                        inject_error_a;
  rand bit                        inject_error_b;
  rand bit [2:0]                  error_bit_pos_a;
  rand bit [2:0]                  error_bit_pos_b;

  // ---------------------------------------------------------------------------
  // Randomization Policy Constraints
  // ---------------------------------------------------------------------------
  
  constraint port_a_active_weight {
    ena dist {
      1'b0 := 10,
      1'b1 := 90
    };
  }

  constraint port_b_active_weight {
    enb dist {
      1'b0 := 10,
      1'b1 := 90
    };
  }

  constraint port_a_cmd_weight {
    wea dist {
      1'b0 := 50,
      1'b1 := 50
    };
  }

  constraint port_b_cmd_weight {
    web dist {
      1'b0 := 50,
      1'b1 := 50
    };
  }

  // FIX TASK 1: Controlled injection profiles to drive 100% ECC branch coverage
  constraint error_injection_policy {
    inject_error_a dist {1'b1 := 15, 1'b0 := 85};
    inject_error_b dist {1'b1 := 15, 1'b0 := 85};
    error_bit_pos_a inside {[0:DATA_WIDTH-1]};
    error_bit_pos_b inside {[0:DATA_WIDTH-1]};
  }

  // ---------------------------------------------------------------------------
  // Utility Methods
  // ---------------------------------------------------------------------------

  function void display();
    $display(
        "[TX_LOG] EN_A=%0b EN_B=%0b WR_A=%0b WR_B=%0b ADDR_A=%0h ADDR_B=%0h DIN_A=%0h DIN_B=%0h ERR_A=%0b ERR_POS_A=%0d",
        ena, enb, wea, web, addra, addrb, dina, dinb, inject_error_a, error_bit_pos_a
    );
  endfunction

  function transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) copy();
    transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) cp;
    cp = new();
    cp.addra           = this.addra;
    cp.addrb           = this.addrb;
    cp.dina            = this.dina;
    cp.dinb            = this.dinb;
    cp.ena             = this.ena;
    cp.enb             = this.enb;
    cp.wea             = this.wea;
    cp.web             = this.web;
    cp.douta           = this.douta;
    cp.doutb           = this.doutb;
    cp.inject_error_a  = this.inject_error_a;
    cp.inject_error_b  = this.inject_error_b;
    cp.error_bit_pos_a = this.error_bit_pos_a;
    cp.error_bit_pos_b = this.error_bit_pos_b;
    return cp;
  endfunction

endclass
