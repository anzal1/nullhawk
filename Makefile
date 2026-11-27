# Thin shortcuts for the make-inclined. The real entrypoint is bin/nullhawk.
.PHONY: init doctor hunt

init:
	./install.sh

doctor:
	bin/nullhawk doctor

# make hunt LANE=recon TASK="Map app.example.com" TARGET=app.example.com
LANE ?= recon
hunt:
	bin/nullhawk hunt $(LANE) "$(TASK)" $(if $(TARGET),--target $(TARGET))
