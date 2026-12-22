# ============================================================
# Phase 7: synthesis, implementation, reports and bitstream.
# Open the project first (or run after create_project.tcl), then:
#   source scripts/build_bitstream.tcl
# ============================================================
set root [file normalize [pwd]]
file mkdir $root/reports

reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "Synthesis failed" }

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "Implementation failed" }

open_run impl_1
report_utilization    -file $root/reports/utilization_impl.rpt
report_timing_summary -file $root/reports/timing_summary_impl.rpt -warn_on_violation
report_power          -file $root/reports/power_impl.rpt
report_clock_utilization -file $root/reports/clock_util_impl.rpt

set wns [get_property STATS.WNS [current_design]]
puts "Worst negative slack (setup): $wns ns   (>= 0 means timing is met)"
puts "Bitstream: [glob -nocomplain $root/Parameterized_UART_Core.runs/impl_1/*.bit]"
