STAGE ?=

help:
	@echo "make help: prints this message"
	@echo "make clean: Removes build directories and files"
	@echo "make fm: Runs lec.tcl script"

clean:
	@find . -maxdepth 1 ! -name '.' ! -name '*.tcl' ! -name 'Makefile' -exec rm -rf {} +

fm:
	STAGE=$(STAGE) fm_shell -file lec.tcl | tee -i fm_log_${STAGE}.txt

