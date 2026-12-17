CC ?= gcc
CFLAGS ?= -Wall -Wextra -std=c11

hello: main.c
	$(CC) $(CFLAGS) -o $@ $<

run: hello
	./hello

clean:
	rm -f hello

.PHONY: run clean
