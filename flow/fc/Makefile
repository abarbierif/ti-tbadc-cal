FROM ?= 

help:
	@echo "make help: prints this message"
	@echo "make clean: Removes build directories and files"
	@echo "make fc FROM=<place,cts,route>: Runs fc.tcl script"

clean:
	@find . -maxdepth 1 ! -name '.' ! -name 'fc*.tcl' ! -name '*.saif' ! -name 'Makefile' ! -name 'outputs' -exec rm -rf {} +
fc:
	FROM=$(FROM) fc_shell -file fc.tcl | tee -i fc_log_$(FROM).txt
