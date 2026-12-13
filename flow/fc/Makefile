help:
	@echo "make help: prints this message"
	@echo "make clean: Removes build directories and files"
	@echo "make fc: Runs fc.tcl script"

clean:
	@find . -maxdepth 1 ! -name '.' ! -name 'fc.tcl' ! -name 'fc_setup.tcl' ! -name 'fc_synth.tcl' ! -name 'fc_floor.tcl' ! -name 'fc_place.tcl' ! -name 'Makefile' ! -name 'outputs' -exec rm -rf {} +
fc:
	fc_shell -file fc.tcl | tee -i fc_log.txt

