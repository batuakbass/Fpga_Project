# ==============================================================================
# EE2003 Group S2.G12 - run all testbenches (9 unit + 1 full system).
# Run AFTER create_project.tcl, with the project open:
#   source scripts/run_all_tests.tcl
# Each testbench prints "ALL TESTS PASSED" or "FAIL: ..." in the Tcl console.
# ==============================================================================

set_property -name {xsim.elaborate.mt_level} -value {off} -objects [get_filesets sim_1]

set tbs {
    tb_input_ffs
    tb_counters
    tb_sensor_path
    tb_gas_main_fsm
    tb_pwm_fan
    tb_buzzer_driver
    tb_seg7_driver
    tb_lcd16x2_ctrl
    tb_xadc_interface
    tb_gas_detector_top
}

foreach tb $tbs {
    puts "\n================ $tb ================"
    catch {close_sim -force}
    set_property top $tb [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation -simset sim_1 -mode behavioral
    run all
    close_sim -force
}
puts "\nDone (10 testbenches). Search the log above for 'FAIL' or 'ALL TESTS PASSED'."
