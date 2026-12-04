with open("rtl/cps_gamebub_top.sv", "r") as f:
    code = f.read()

old_mmcm = """  wire clk_sdram_raw;
  MMCME2_BASE #(
    .CLKFBOUT_MULT_F(10.000),
    .CLKIN1_PERIOD(10.416),
    .CLKOUT0_DIVIDE_F(10.0),
    .CLKOUT0_PHASE(-108.0)
  ) u_sdram_phase (
    .CLKOUT0(clk_sdram_raw),
    .CLKFBOUT(),
    .LOCKED(),
    .CLKIN1(clk96),
    .PWRDWN(1'b0),
    .RST(~pll_locked),
    .CLKFBIN(clk_sdram_raw)
  );
  assign sdram_clock = clk_sdram_raw;"""

new_mmcm = """  wire clk_sdram_raw, clk_sdram_fb, clk_sdram_fb_buf;
  MMCME2_BASE #(
    .CLKFBOUT_MULT_F(10.000),
    .CLKIN1_PERIOD(10.416),
    .CLKOUT0_DIVIDE_F(10.0),
    .CLKOUT0_PHASE(-108.0)
  ) u_sdram_phase (
    .CLKOUT0(clk_sdram_raw),
    .CLKFBOUT(clk_sdram_fb),
    .LOCKED(),
    .CLKIN1(clk96),
    .PWRDWN(1'b0),
    .RST(~pll_locked),
    .CLKFBIN(clk_sdram_fb_buf)
  );
  BUFG bufg_sdram_fb (.I(clk_sdram_fb), .O(clk_sdram_fb_buf));
  BUFG bufg_sdram    (.I(clk_sdram_raw), .O(sdram_clock));"""

old_host = """  always @(posedge clk48) begin
    mem_done_r <= 1'b0;
    if (rst48) begin
      core_running <= 1'b0;
      ioctl_rom_r  <= 1'b0;
      mem_done_r   <= 1'b0;
    end else if (host_mem_enable && !mem_done_r) begin
      mem_done_r <= 1'b1;
      if (host_mem_write) begin
        case (host_mem_address[31:28])
          4'h0: begin
            case (host_mem_address[7:0])
              8'h00: core_running <= host_mem_dataWrite[0];
              8'h04: ioctl_rom_r  <= host_mem_dataWrite[0];
              8'h08: dipsw_reg    <= host_mem_dataWrite;
              8'h0C: status_reg   <= host_mem_dataWrite;
            endcase
          end
          4'h1: begin
            ioctl_addr_r <= host_mem_address[25:0];
            ioctl_dout_r <= host_mem_dataWrite[7:0];
            wr_toggle_48 <= ~wr_toggle_48;
          end
        endcase
      end else begin
        mem_rdata_r <= {31'd0, core_running};
      end
    end
  end

  always @(posedge clk96) begin
    wr_sync_96 <= {wr_sync_96[1:0], wr_toggle_48};
  end

  assign host_mem_done            = mem_done_r;
  assign host_mem_dataRead        = mem_rdata_r;
  assign host_commandHost_busy    = 1'b0;
  assign host_commandHost_done    = host_commandHost_request;
  assign host_commandHost_error   = 1'b0;
  assign host_commandCore_request = 1'b0;"""

new_host = """  // Game Bub HostV0 官方规范：2=StatusSetup, 3=StatusCoreHalt, 4=StatusCoreRun
  reg [2:0]  host_status_r   = 3'd2;
  reg [31:0] cmd_mem [0:15]; // 0xF000_0000 ~ 0xF000_003C 命令参数与结果寄存器组
  reg [31:0] user_reg_0      = 32'd0;
  reg [31:0] user_reg_2000   = 32'd0;

  // CommandChannel 标准 request -> busy -> done 握手状态机
  reg [1:0]  cmd_state       = 2'd0; // 0=IDLE, 1=BUSY, 2=DONE
  reg        cmd_busy_r      = 1'b0;
  reg        cmd_done_r      = 1'b0;
  reg        cmd_err_r       = 1'b0;
  integer    ci;

  // 32-bit Word -> 4x 8-bit Byte 拆包状态机
  reg [3:0]  unpack_step     = 4'd0;
  reg [23:0] unpack_addr     = 24'd0;
  reg [31:0] unpack_data     = 32'd0;

  always @(posedge clk48) begin
    if (rst48) begin
      core_running    <= 1'b0;
      host_status_r   <= 3'd2; // StatusSetup
      ioctl_rom_r     <= 1'b0;
      mem_done_r      <= 1'b0;
      cmd_state       <= 2'd0;
      cmd_busy_r      <= 1'b0;
      cmd_done_r      <= 1'b0;
      cmd_err_r       <= 1'b0;
      unpack_step     <= 4'd0;
      user_reg_0      <= 32'd0;
      user_reg_2000   <= 32'd0;
      for (ci = 0; ci < 16; ci = ci + 1) cmd_mem[ci] <= 32'd0;
    end else begin
      mem_done_r <= 1'b0;

      // 1. 32-bit ROM 字拆成 4 个连续字节写入 jtcps1
      if (unpack_step != 4'd0) begin
        case (unpack_step)
          4'd1: begin
            ioctl_addr_r <= unpack_addr + 24'd0;
            ioctl_dout_r <= unpack_data[7:0];
            wr_toggle_48 <= ~wr_toggle_48;
            unpack_step  <= 4'd2;
          end
          4'd2: unpack_step <= 4'd3;
          4'd3: begin
            ioctl_addr_r <= unpack_addr + 24'd1;
            ioctl_dout_r <= unpack_data[15:8];
            wr_toggle_48 <= ~wr_toggle_48;
            unpack_step  <= 4'd4;
          end
          4'd4: unpack_step <= 4'd5;
          4'd5: begin
            ioctl_addr_r <= unpack_addr + 24'd2;
            ioctl_dout_r <= unpack_data[23:16];
            wr_toggle_48 <= ~wr_toggle_48;
            unpack_step  <= 4'd6;
          end
          4'd6: unpack_step <= 4'd7;
          4'd7: begin
            ioctl_addr_r <= unpack_addr + 24'd3;
            ioctl_dout_r <= unpack_data[31:24];
            wr_toggle_48 <= ~wr_toggle_48;
            unpack_step  <= 4'd8;
          end
          4'd8: begin
            mem_done_r   <= 1'b1;
            unpack_step  <= 4'd0;
          end
          default: unpack_step <= 4'd0;
        endcase
      end else if (host_mem_enable && !mem_done_r) begin
        if (host_mem_write) begin
          if (host_mem_address[31:28] == 4'h1) begin
            // 0x1000_0000: ROM 数据突发写入
            ioctl_rom_r <= 1'b1;
            unpack_addr <= host_mem_address[23:0];
            unpack_data <= host_mem_dataWrite;
            unpack_step <= 4'd1;
          end else if (host_mem_address[31:12] == 20'hF0000) begin
            // 0xF000_0000: Host -> Core 命令与参数区
            mem_done_r <= 1'b1;
            cmd_mem[host_mem_address[5:2]] <= host_mem_dataWrite;
          end else begin
            // 0x0000_0000 / 0x0000_2000: settings.json 菜单设置寄存器
            mem_done_r <= 1'b1;
            if (host_mem_address[15:0] == 16'h0000) begin
              user_reg_0 <= host_mem_dataWrite;
              status_reg <= host_mem_dataWrite;
            end else if (host_mem_address[15:0] == 16'h2000) begin
              user_reg_2000 <= host_mem_dataWrite;
              if (host_mem_dataWrite[0]) begin
                core_running <= 1'b0;
              end
            end else if (host_mem_address[7:0] == 8'h08) begin
              dipsw_reg <= host_mem_dataWrite;
            end else if (host_mem_address[7:0] == 8'h0C) begin
              status_reg <= host_mem_dataWrite;
            end
          end
        end else begin
          // 读操作
          mem_done_r <= 1'b1;
          if (host_mem_address[31:12] == 20'hF0000) begin
            mem_rdata_r <= cmd_mem[host_mem_address[5:2]];
          end else if (host_mem_address[15:0] == 16'h0000) begin
            mem_rdata_r <= user_reg_0;
          end else if (host_mem_address[15:0] == 16'h2000) begin
            mem_rdata_r <= user_reg_2000;
          end else begin
            mem_rdata_r <= {29'd0, host_status_r};
          end
        end
      end

      // 2. Host -> Core 命令通道状态机 (严格遵循官方 Opcode 与 0xF000_0000 返回值)
      case (cmd_state)
        2'd0: begin // IDLE
          cmd_busy_r <= 1'b0;
          cmd_done_r <= 1'b0;
          cmd_err_r  <= 1'b0;
          if (host_commandHost_request) begin
            cmd_busy_r <= 1'b1;
            cmd_state  <= 2'd1;
          end
        end
        2'd1: begin // BUSY: 执行 0xF000_0000 中的命令并将结果写回 0xF000_0000
          case (cmd_mem[0][15:0])
            16'h0000: begin // GetStatus: 返回当前状态到 0xF000_0000
              cmd_mem[0] <= {29'd0, host_status_r};
            end
            16'h0100: begin // CoreRun: 解除核心复位并进入 StatusCoreRun(4)
              ioctl_rom_r   <= 1'b0;
              core_running  <= 1'b1;
              host_status_r <= 3'd4;
            end
            16'h0101: begin // CoreHalt: 暂停核心并进入 StatusCoreHalt(3)
              core_running  <= 1'b0;
              host_status_r <= 3'd3;
            end
            16'h0102: begin // SetupComplete: 设置完成，进入 StatusCoreHalt(3)
              ioctl_rom_r   <= 1'b0;
              core_running  <= 1'b0;
              host_status_r <= 3'd3;
            end
            16'h0200: begin // NotifyFocus
              // 保持当前状态
            end
            16'h0300: begin // FileWriteStart: 进入 ROM 下载模式
              ioctl_rom_r <= 1'b1;
            end
            16'h0301: begin // FileWriteEnd: 结束 ROM 下载模式
              ioctl_rom_r <= 1'b0;
            end
            16'h0302: begin // FileReadStart
              cmd_mem[0] <= 32'd0;
            end
            16'h0303: begin // FileReadEnd
            end
            default: begin
            end
          endcase
          cmd_busy_r <= 1'b0;
          cmd_done_r <= 1'b1;
          cmd_state  <= 2'd2;
        end
        2'd2: begin // DONE: 保持 done 为高直到 Host 撤销 request
          if (!host_commandHost_request) begin
            cmd_done_r <= 1'b0;
            cmd_state  <= 2'd0;
          end
        end
        default: cmd_state <= 2'd0;
      endcase
    end
  end

  always @(posedge clk96) begin
    wr_sync_96 <= {wr_sync_96[1:0], wr_toggle_48};
  end

  assign host_mem_done            = mem_done_r;
  assign host_mem_dataRead        = mem_rdata_r;
  assign host_commandHost_busy    = cmd_busy_r;
  assign host_commandHost_done    = cmd_done_r;
  assign host_commandHost_error   = cmd_err_r;
  assign host_commandCore_request = 1'b0;"""

assert old_mmcm in code, "MMCM block not found!"
assert old_host in code, "Host block not found!"
code = code.replace(old_mmcm, new_mmcm, 1).replace(old_host, new_host, 1)
with open("rtl/cps_gamebub_top.sv", "w") as f:
    f.write(code)
print("PATCH_V10_OK")
