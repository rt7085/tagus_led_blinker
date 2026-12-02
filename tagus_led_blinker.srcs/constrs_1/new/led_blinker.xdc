####################################################################################################################
#                                               CLOCK 100MHz                                                       #
####################################################################################################################
set_property PACKAGE_PIN W19 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

####################################################################################################################
#                                               RESET - SW2                                                        #
####################################################################################################################
set_property PACKAGE_PIN P17 [get_ports reset]
set_property IOSTANDARD LVCMOS33 [get_ports reset]
set_property PULLTYPE PULLDOWN [get_ports reset]

set_property PACKAGE_PIN W20 [get_ports pcie_perstn]
set_property IOSTANDARD LVCMOS33 [get_ports pcie_perstn]

set_property PACKAGE_PIN F6 [get_ports pcie_refclk_clk_p]
set_property PACKAGE_PIN E6 [get_ports pcie_refclk_clk_n]


set_property LOC GTPE2_CHANNEL_X0Y4 [get_cells {led_blinker_i/xdma_0/inst/led_blinker_xdma_0_0_pcie2_to_pcie3_wrapper_i/pcie2_ip_i/inst/inst/gt_top_i/pipe_wrapper_i/pipe_lane[0].gt_wrapper_i/gtp_channel.gtpe2_channel_i}]
set_property PACKAGE_PIN A8 [get_ports pcie_rxn]
set_property PACKAGE_PIN B8 [get_ports pcie_rxp]
set_property PACKAGE_PIN A4 [get_ports pcie_txn]
set_property PACKAGE_PIN B4 [get_ports pcie_txp]

set_property BITSTREAM.CONFIG.CONFIGRATE 66 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]



## Clock timing Constraints

# The clk_wiz_0 generates a clock in it clk_in1 pin automatically which causes a redefinition methodology critical warning
#create_clock -period 10.000 -name clk -waveform {0.000 5.000} [get_ports clk]

#create_clock -period 10.000 -name pcie_refclk -waveform {0.000 5.000} [get_ports pcie_rxp]

# 1. PCIe Reference Clock (100 MHz) - verify port name matches your refclk port
create_clock -period 10.000 -name pcie_refclk -waveform {0.000 5.000} [get_ports pcie_rxp]

# 2. 12.288 MHz TDM Bit Clock (32-bit * 8 ch * 48 kHz)
create_clock -period 81.380 -name tdm_bclk [get_ports bclk_0]

# 3. Input delays for Frame Sync and Serial Data (launched on falling edge of bclk)
set_input_delay -clock [get_clocks tdm_bclk] -clock_fall -min 2.0 [get_ports {fsync_0 sdata_in_0[*]}]
set_input_delay -clock [get_clocks tdm_bclk] -clock_fall -max 10.0 [get_ports {fsync_0 sdata_in_0[*]}]
 
# 4. Isolate the 3 asynchronous clock domains (PCIe, 100 MHz MicroBlaze/AXI, and TDM)
set_clock_groups -asynchronous \
  -group [get_clocks -include_generated_clocks pcie_refclk] \
  -group [get_clocks -of_objects [get_pins led_blinker_i/microblaze_0/Clk]] \
  -group [get_clocks tdm_bclk]

#set_clock_groups -asynchronous -group [get_clocks clk_out2_led_blinker_clk_wiz_0] -group [get_clocks clk_pll_i]


# Asynchronous reset timing constraints

set_false_path -from [get_ports reset]
set_false_path -from [get_ports pcie_perstn]

set_false_path -from [get_clocks -filter {NAME =~ *clk_out1*}] -to [get_clocks userclk1]
set_false_path -from [get_clocks userclk1] -to [get_clocks -filter {NAME =~ *clk_out1*}]

set_false_path -from [get_clocks *clk_125mhz_mux_x0y0*] -to [get_clocks -filter {NAME =~ *clk_out1*}]
set_false_path -from [get_clocks -filter {NAME =~ *clk_out1*}] -to [get_clocks *clk_125mhz_mux_x0y0*]

set_false_path -from [get_clocks *clk_250mhz_mux_x0y0*] -to [get_clocks -filter {NAME =~ *clk_out1*}]
set_false_path -from [get_clocks -filter {NAME =~ *clk_out1*}] -to [get_clocks *clk_250mhz_mux_x0y0*]

#Main reset constraints

set_input_delay -clock [get_clocks clk] 0.000 [get_ports reset]
set_false_path -from [get_ports reset]


#UART asynchronous timing contraints

# 1. Define the input delay constraint (assuming a 10ns clock period as an example)
set_input_delay -clock [get_clocks clk] -max 2.000 [get_ports usb_uart_rxd]
set_input_delay -clock [get_clocks clk] -min 1.000 [get_ports usb_uart_rxd]

# 2. Tell Vivado to treat it as an asynchronous path (Prevents unnecessary timing optimizations)
set_false_path -from [get_ports usb_uart_rxd]

# 2. Apply the output delay constraint to the UART TXD port
set_output_delay -clock [get_clocks clk] -max 2.000 [get_ports usb_uart_txd]
set_output_delay -clock [get_clocks clk] -min -0.500 [get_ports usb_uart_txd]

set_false_path -to [get_ports usb_uart_txd]


#PCIE xdma asynchrous timing contraints

# Define a nominal input delay so Vivado stops complaining about the missing constraint
set_input_delay -clock [get_clocks pcie_refclk] 0.000 [get_ports pcie_perstn]

# Tell Vivado's timing engine to treat the path as a false path (asynchronous)
set_false_path -from [get_ports pcie_perstn]

# DDR3 aynchronous contraints


# 2. Set dummy output delays to satisfy the Vivado DRC requirement
set_output_delay -clock [get_clocks clk] -max 2.000 [get_ports ddr3_sdram_reset_n]
set_output_delay -clock [get_clocks clk] -min 0.000 [get_ports ddr3_sdram_reset_n]

# 3. Mark the path as a false path so Vivado skips timing optimization on this async reset
set_false_path -to [get_ports ddr3_sdram_reset_n]

#GPIO asynchronous contraints
set_output_delay -clock [get_clocks clk] -min 0.000 [get_ports {rgb_led_tri_o[*]}]
set_output_delay -clock [get_clocks clk] -max 2.000 [get_ports {rgb_led_tri_o[*]}]

set_property PACKAGE_PIN AB20 [get_ports EEPROM_IIC_0_scl_io]
set_property PACKAGE_PIN V17 [get_ports EEPROM_IIC_0_sda_io]
set_property IOSTANDARD LVCMOS33 [get_ports EEPROM_IIC_0_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports EEPROM_IIC_0_sda_io]
set_property DRIVE 12 [get_ports EEPROM_IIC_0_sda_io]
set_property SLEW SLOW [get_ports EEPROM_IIC_0_scl_io]

set_property PACKAGE_PIN P20 [get_ports {SFP1_TX_FLT[0]}]
set_property PACKAGE_PIN V22 [get_ports {SFP1_TX_DSBL[0]}]
set_property DRIVE 12 [get_ports {SFP1_TX_DSBL[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP1_TX_DSBL[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP1_MOD_ABS[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP1_RX_LOS[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP1_TX_FLT[0]}]
set_property PACKAGE_PIN AB21 [get_ports {SFP1_RX_LOS[0]}]
set_property PACKAGE_PIN T20 [get_ports {SFP1_MOD_ABS[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports SFP1_IIC_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports SFP1_IIC_sda_io]
set_property PACKAGE_PIN AA18 [get_ports SFP1_IIC_sda_io]
set_property PACKAGE_PIN AB18 [get_ports SFP1_IIC_scl_io]

set_property PACKAGE_PIN R17 [get_ports {SFP2_RX_LOS[0]}]
set_property PACKAGE_PIN R16 [get_ports {SFP2_MOD_ABS[0]}]
set_property PACKAGE_PIN U20 [get_ports {SFP2_TX_FLT[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP2_MOD_ABS[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP2_RX_LOS[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP2_TX_FLT[0]}]
set_property PACKAGE_PIN U18 [get_ports SFP2_IIC_scl_io]
set_property PACKAGE_PIN U17 [get_ports SFP2_IIC_sda_io]
set_property IOSTANDARD LVCMOS33 [get_ports SFP2_IIC_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports SFP2_IIC_sda_io]

set_property PACKAGE_PIN P15 [get_ports {SFP2_TX_DSBL[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {SFP2_TX_DSBL[0]}]
set_property SLEW SLOW [get_ports {SFP2_TX_DSBL[0]}]
set_property SLEW SLOW [get_ports {SFP1_TX_DSBL[0]}]

set_property PULLTYPE PULLUP [get_ports {SFP1_TX_DSBL[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP2_TX_DSBL[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP1_MOD_ABS[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP1_RX_LOS[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP1_TX_FLT[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP2_MOD_ABS[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP2_RX_LOS[0]}]
set_property PULLTYPE PULLUP [get_ports {SFP2_TX_FLT[0]}]


set_property PACKAGE_PIN N13 [get_ports FMC_IIC_scl_io]
set_property PACKAGE_PIN N14 [get_ports FMC_IIC_sda_io]
set_property IOSTANDARD LVCMOS33 [get_ports FMC_IIC_scl_io]
set_property IOSTANDARD LVCMOS33 [get_ports FMC_IIC_sda_io]
set_property PACKAGE_PIN A16 [get_ports {CS2000_LOCK[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {CS2000_LOCK[0]}]

set_property OFFCHIP_TERM NONE [get_ports EEPROM_IIC_0_scl_io]
set_property OFFCHIP_TERM NONE [get_ports EEPROM_IIC_0_sda_io]
set_property OFFCHIP_TERM NONE [get_ports FMC_IIC_scl_io]
set_property OFFCHIP_TERM NONE [get_ports FMC_IIC_sda_io]
set_property OFFCHIP_TERM NONE [get_ports SFP1_IIC_scl_io]
set_property OFFCHIP_TERM NONE [get_ports SFP1_IIC_sda_io]
set_property OFFCHIP_TERM NONE [get_ports SFP2_IIC_scl_io]
set_property OFFCHIP_TERM NONE [get_ports SFP2_IIC_sda_io]
set_property OFFCHIP_TERM NONE [get_ports usb_uart_txd]
set_property OFFCHIP_TERM NONE [get_ports SFP1_TX_DSBL[0]]
set_property OFFCHIP_TERM NONE [get_ports SFP2_TX_DSBL[0]]
set_property OFFCHIP_TERM NONE [get_ports rgb_led_tri_o[2]]
set_property OFFCHIP_TERM NONE [get_ports rgb_led_tri_o[1]]
set_property OFFCHIP_TERM NONE [get_ports rgb_led_tri_o[0]]
set_property IOSTANDARD LVCMOS33 [get_ports bclk_0]
set_property PACKAGE_PIN D17 [get_ports bclk_0]
set_property PACKAGE_PIN D19 [get_ports {sdata_in_0[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sdata_in_0[0]}]
set_property PACKAGE_PIN E19 [get_ports fsync_0]
set_property IOSTANDARD LVCMOS33 [get_ports fsync_0]
