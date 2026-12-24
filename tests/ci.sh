set -euo pipefail
lua5.1 tests/status.lua .
lua5.1 tests/controls.lua .
lua5.1 tests/display.lua .
