CC := gcc
CFLAGS := -std=c11 -O3 -march=native -fno-math-errno -fno-trapping-math -fPIC -Wall -Wextra -Werror
LDFLAGS := -shared -lfftw3f -lm

TARGET := libclean_voice_pvad.so
INSTALL_DIR := $(HOME)/.local/lib/ladspa

.PHONY: all install clean

all: $(TARGET)

$(TARGET): pvad_ladspa.c
	$(CC) $(CFLAGS) $< $(LDFLAGS) -o $@

install: $(TARGET)
	install -d -m 755 "$(INSTALL_DIR)"
	install -m 755 "$(TARGET)" "$(INSTALL_DIR)/$(TARGET)"

clean:
	rm -f $(TARGET) *.o
