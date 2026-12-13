# PLPOS

PLPOS is a lightweight Lua desktop environment for OpenComputers. It provides
a window manager, file browser, text editor, calculator, terminal, paint
program, games, hardware tools, and system setup and recovery utilities.

## Requirements

- OpenComputers with a GPU, screen, and writable filesystem
- A Lua runtime compatible with OpenComputers
- An internet card for network installation, updates, and chat features

## Install

Run `install.lua` from an existing OpenComputers environment and select the
target filesystem. The installer copies the files listed in `files.txt`.
Installation preserves unrelated files already present on the target.

The boot filesystem should contain `init.lua` and an `/apps` directory. PLPOS
discovers applications from `/apps` at startup.
