CC = gcc
CFLAGS ?= -O2 -g
RUNNER ?=
SOURCES := src/main.S src/game.S src/render.S src/lcd.S src/gpio.S src/arcade.S src/scores.S

.PHONY: all check clean
all: snake

snake: $(SOURCES) src/common.inc
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o $@ $(SOURCES) $(LDLIBS)

snake-check: tests/game-check.S src/game.S src/common.inc
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -Isrc -o $@ tests/game-check.S $(LDLIBS)

check: snake-check
	$(RUNNER) ./snake-check

clean:
	rm -f snake snake-check
