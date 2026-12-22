module saif_dump;
  initial begin
    $set_toggle_region(tt_um_ti_tbadc_cal);
    $toggle_start;
  end
  final begin
    $toggle_stop;
    $toggle_report("activity.saif", 1.0e-9, "tt_um_ti_tbadc_cal");
  end
endmodule
