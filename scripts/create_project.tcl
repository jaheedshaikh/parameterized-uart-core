# ============================================================
# Run from the project root in the Vivado Tcl console:
#   cd <path>/Parameterized_UART_Core      (folder containing rtl, sim, scripts)
#   source scripts/create_project.tcl
# Creates Parameterized_UART_Core.xpr in this folder.
# ============================================================
set root [file normalize [pwd]]
create_project Parameterized_UART_Core $root -part xc7z020clg400-1 -force

# ---- design sources ----
add_files -fileset sources_1 [glob $root/rtl/*.v]
add_files -fileset sources_1 $root/rtl/uart_config.vh
set_property file_type {Verilog Header} [get_files uart_config.vh]
set_property is_global_include true [get_files uart_config.vh]
set_property top uart_board_top [get_filesets sources_1]

# ---- clocking wizard: 125 MHz in, 100 MHz out, active-high reset, locked ----
if {[catch {
    create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_wiz_0
    set_property -dict [list \
        CONFIG.PRIM_IN_FREQ {125.000} \
        CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {100.000} \
        CONFIG.USE_RESET {true} \
        CONFIG.RESET_TYPE {ACTIVE_HIGH} \
        CONFIG.USE_LOCKED {true}] [get_ips clk_wiz_0]
    generate_target all [get_files clk_wiz_0.xci]
} err]} {
    puts "WARNING: could not create clk_wiz_0 from script ($err)."
    puts "         Create it in the IP Catalog: Clocking Wizard, name clk_wiz_0, input 125 MHz,"
    puts "         clk_out1 100 MHz, Reset Type Active High, locked enabled."
}

# ---- simulation sources ----
add_files -fileset sim_1 [glob $root/sim/*.v]
set_property top uart_top_tb [get_filesets sim_1]     ;# change to baud_tb, tx_tb, rx_tb, echo_tb as needed
set_property -name {xsim.simulate.runtime} -value {-all} -objects [get_filesets sim_1]

# ---- constraints ----
add_files -fileset constrs_1 $root/constraints/pynq_z2_uart.xdc

update_compile_order -fileset sources_1
puts "Project created. Simulation tops: baud_tb tx_tb rx_tb uart_top_tb echo_tb"
