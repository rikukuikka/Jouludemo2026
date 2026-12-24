ASM    = sjasmplus
SOURCE = jouludemo.asm
TARGET = jouludemo.rom

# openMSX:n sijainti: Windowsissa oletusasennuspolku, muualla PATHista.
# Vaihda komentoriviltä, esim. make run OPENMSX=/polku/openmsx
ifeq ($(OS),Windows_NT)
OPENMSX ?= C:/Program Files/openMSX/openmsx
else
OPENMSX ?= openmsx
endif
OPENMSX_FLAGS ?= -machine C-BIOS_MSX1

.PHONY: all run clean

all: $(TARGET)

$(TARGET): $(SOURCE)
	$(ASM) --raw=$@ $<

run: $(TARGET)
	"$(OPENMSX)" $(OPENMSX_FLAGS) -cart $<

clean:
	rm -f $(TARGET)
