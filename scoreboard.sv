////////////////////////////////////////////////////////////////////////////////
// File name  : scoreboard.sv
// Description: Asynchronous-safe transaction ledger model.
//              Eliminates reference-memory race conditions by tracking historic
//              write events via absolute simulation timestamps.
////////////////////////////////////////////////////////////////////////////////

class scoreboard #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter READ_LATENCY     = 4,
    parameter WRITE_LATENCY    = 2
);
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) mbxa;
  mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) mbxb;

  int unsigned pass_count;
  int unsigned fail_count;

  // Structure to capture historical write entries
  typedef struct {
    bit [DATA_WIDTH-1:0] data;
    real                 timestamp;
  } write_history_t;

  // Global historical write ledger mapped by memory address
  write_history_t write_ledger[bit [TOTAL_ADDR_WIDTH-1:0]][$];

  // Pipeline structures for tracking delayed outputs
  typedef struct {
    bit [TOTAL_ADDR_WIDTH-1:0] addr;
    bit [DATA_WIDTH-1:0]       expected_data;
    real                       cmd_time;
  } pending_read_t;

  pending_read_t pending_reads_a[$];
  pending_read_t pending_reads_b[$];

  // --------------------------------------------------------------------------
  // Constructor
  // --------------------------------------------------------------------------
  function new(
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) box_a,
    mailbox #(transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH)) box_b
  );
    this.mbxa = box_a;
    this.mbxb = box_b;
    pass_count = 0;
    fail_count = 0;
  endfunction

  // --------------------------------------------------------------------------
  // Dynamic Reference Data Lookup Function
  // --------------------------------------------------------------------------
  function bit [DATA_WIDTH-1:0] get_expected_data(bit [TOTAL_ADDR_WIDTH-1:0] addr, real access_time);
    bit [DATA_WIDTH-1:0] expected = '0; // Default uninitialized memory value
    real latest_match_time = -1.0;

    if (write_ledger.exists(addr)) begin
      foreach (write_ledger[addr][i]) begin
        // Find the write that occurred closest to, but before/at the command sampling edge
        if (write_ledger[addr][i].timestamp <= access_time && write_ledger[addr][i].timestamp > latest_match_time) begin
          latest_match_time = write_ledger[addr][i].timestamp;
          expected = write_ledger[addr][i].data;
        end
      end
    end
    return expected;
  endfunction

  // --------------------------------------------------------------------------
  // Execution Entry Thread Setup
  // --------------------------------------------------------------------------
  task run();
    fork
      port_a_process();
      port_b_process();
    join_none
  endtask

  // --------------------------------------------------------------------------
  // Port A Processing Engine
  // --------------------------------------------------------------------------
  task port_a_process();
    transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) trans_sa;
    real current_edge_time;
    real expected_write_commit_time;
    
    forever begin
      mbxa.get(trans_sa);
      
      // Calculate active command edge time (1ns monitor stabilization adjustment offset removed)
      current_edge_time = $realtime - 1.0; 

      if (trans_sa.ena) begin
        if (trans_sa.wea) begin
          // Calculate when this write physically commits to the memory array matrix
          expected_write_commit_time = current_edge_time + (WRITE_LATENCY * 10.0);
          write_ledger[trans_sa.addra].push_back('{trans_sa.dina, expected_write_commit_time});
          $display("A WRITE logged: Addr=0x%0h, Data=0x%0h, Will commit at = %0t ns", 
                   trans_sa.addra, trans_sa.dina, expected_write_commit_time);
        end else begin
          // Queue active read transaction with its dynamic reference lookup
          pending_reads_a.push_back('{
            addr:          trans_sa.addra,
            expected_data: get_expected_data(trans_sa.addra, current_edge_time),
            cmd_time:      current_edge_time
          });
        end
      end

      // Evaluate outbound data streams against expected latencies
      if (pending_reads_a.size() > 0) begin
        // Verify output pin match exactly READ_LATENCY cycles (4 cycles * 10ns = 40ns later)
        if (($realtime - 1.0 - pending_reads_a[0].cmd_time) >= (READ_LATENCY * 10.0)) begin
          pending_read_t current_check = pending_reads_a.pop_front();
          
          if (trans_sa.douta=== current_check.expected_data) begin
            pass_count++;
            $display("TEST PASSED [PORT A]: CmdTime=%0t ns, MatchTime=%0t ns, Addr=0x%0h, Dout=0x%0h, Expected=0x%0h",
                     current_check.cmd_time, $realtime - 1.0, current_check.addr, trans_sa.douta, current_check.expected_data);
          end else begin
            fail_count++;
            $display("TEST FAILED [PORT A]: CmdTime=%0t ns, MatchTime=%0t ns, Addr=0x%0h, Dout=0x%0h, Expected=0x%0h",
                     current_check.cmd_time, $realtime - 1.0, current_check.addr, trans_sa.douta, current_check.expected_data);
          end
        end
      end
    end
  endtask

  // --------------------------------------------------------------------------
  // Port B Processing Engine
  // --------------------------------------------------------------------------
  task port_b_process();
    transaction #(TOTAL_ADDR_WIDTH, DATA_WIDTH) trans_sb;
    real current_edge_time;
    real expected_write_commit_time;
    
    forever begin
      mbxb.get(trans_sb);
      current_edge_time = $realtime - 1.0; 

      if (trans_sb.enb) begin
        if (trans_sb.web) begin
          // Port B cycle length is 12ns
          expected_write_commit_time = current_edge_time + (WRITE_LATENCY * 12.0);
          write_ledger[trans_sb.addrb].push_back('{trans_sb.dinb, expected_write_commit_time});
          $display("B WRITE logged: Addr=0x%0h, Data=0x%0h, Will commit at = %0t ns", 
                   trans_sb.addrb, trans_sb.dinb, expected_write_commit_time);
        end else begin
          pending_reads_b.push_back('{
            addr:          trans_sb.addrb,
            expected_data: get_expected_data(trans_sb.addrb, current_edge_time),
            cmd_time:      current_edge_time
          });
        end
      end

      // Evaluate outbound data streams against expected latencies
      if (pending_reads_b.size() > 0) begin
        // Verify output pin match exactly READ_LATENCY cycles (4 cycles * 12ns = 48ns later)
        if (($realtime - 1.0 - pending_reads_b[0].cmd_time) >= (READ_LATENCY * 12.0)) begin
          pending_read_t current_check = pending_reads_b.pop_front();
          
          if (trans_sb.doutb=== current_check.expected_data) begin
            pass_count++;
            $display("TEST PASSED [PORT B]: CmdTime=%0t ns, MatchTime=%0t ns, Addr=0x%0h, Dout=0x%0h, Expected=0x%0h",
                     current_check.cmd_time, $realtime - 1.0, current_check.addr, trans_sb.doutb, current_check.expected_data);
          end else begin
            fail_count++;
            $display("TEST FAILED [PORT B]: CmdTime=%0t ns, MatchTime=%0t ns, Addr=0x%0h, Dout=0x%0h, Expected=0x%0h",
                     current_check.cmd_time, $realtime - 1.0, current_check.addr, trans_sb.doutb, current_check.expected_data);
          end
        end
      end
    end
  endtask

  // --------------------------------------------------------------------------
  // System Summary Report
  // --------------------------------------------------------------------------
  function void report();
    $display("\n======================= SIMULATION REPORT =======================");
    $display("  TOTAL OPERATIONS ANALYZED : %0d", (pass_count + fail_count));
    $display("  SUCCESSFUL MATCHES (PASS) : %0d", pass_count);
    $display("  VERIFICATION FAULTS(FAIL) : %0d", fail_count);
    $display("=================================================================\n");
  endfunction
endclass
