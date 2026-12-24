ASM      = sjasmplus
SOURCE   = jouludemo.asm
TARGET   = jouludemo.rom
KINOKSET = jouludemo-kinokset.rom

# openMSX:n sijainti: Windowsissa oletusasennuspolku, muualla PATHista.
# Vaihda komentoriviltä, esim. make run OPENMSX=/polku/openmsx
ifeq ($(OS),Windows_NT)
OPENMSX ?= C:/Program Files/openMSX/openmsx
else
OPENMSX ?= openmsx
endif
OPENMSX_FLAGS ?= -machine C-BIOS_MSX1

.PHONY: all run run-kinokset clean

all: $(TARGET) $(KINOKSET)

$(TARGET): $(SOURCE)
	$(ASM) --raw=$@ $<

# Sama lähdekoodi, mutta lumi valuu kinoksiksi
$(KINOKSET): $(SOURCE)
	$(ASM) -DKINOKSET --raw=$@ $<

run: $(TARGET)
	"$(OPENMSX)" $(OPENMSX_FLAGS) -cart $<

run-kinokset: $(KINOKSET)
	"$(OPENMSX)" $(OPENMSX_FLAGS) -cart $<

clean:
	rm -f $(TARGET) $(KINOKSET)
