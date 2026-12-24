#-------------------------------------------------------------------------------
# Vivado Tcl Build Script: 16-bit Floating-Point Calculator (Nexys A7-100T)
# Usage:
#   vivado -mode batch -source scripts/build_project.tcl
#-------------------------------------------------------------------------------

set script_dir [file dirname [file normalize [info script]]]
set repo_root  [file normalize "$script_dir/.."]
set proj_dir   "$repo_root/vivado_proj"
set proj_name  "fpu_calc"
set part_name  "xc7a100tcsg324-1"

puts "INFO: Creating Vivado project in $proj_dir for $part_name"
create_project -force $proj_name $proj_dir -part $part_name

# Add VHDL sources
set src_files [glob -nocomplain "$repo_root/src/*.vhd"]
add_files -norecurse $src_files
set_property top nexys_a7_top [current_fileset]

# Add constraints
add_files -fileset constrs_1 -norecurse [list "$repo_root/constraints/nexys_a7_100t.xdc"]

# Add simulation testbenches
set tb_files [glob -nocomplain "$repo_root/tb/*.vhd"]
add_files -fileset sim_1 -norecurse $tb_files
set_property top tb_nexys_a7_top [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# Run Synthesis
puts "INFO: Launching Synthesis..."
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    error "ERROR: Synthesis failed!"
}

# Run Implementation & Bitstream
puts "INFO: Launching Implementation and Bitstream..."
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "ERROR: Implementation/Bitstream failed!"
}

# Open implemented design and generate checks
open_run impl_1
report_timing_summary -file "$proj_dir/timing_summary.rpt"
report_utilization    -file "$proj_dir/utilization.rpt"
report_drc            -file "$proj_dir/drc.rpt"

set wns [get_property STATS.WNS [get_runs impl_1]]
set whs [get_property STATS.WHS [get_runs impl_1]]
puts "=== IMPLEMENTATION SUMMARY ==="
puts "WNS (Setup): $wns ns"
puts "WHS (Hold) : $whs ns"
puts "Bitstream  : $proj_dir/${proj_name}.runs/impl_1/nexys_a7_top.bit"

close_project
