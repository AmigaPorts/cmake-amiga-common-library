# Copyright © 2026 Marlon Beijer <marlon@amigadev.com>
# https://github.com/mbeijer
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.
function(check_rom TARGET MODULE)

	add_custom_command(TARGET ${TARGET} POST_BUILD
			COMMAND ${CMAKE_COMMAND} "-DOBJDUMP=${CMAKE_OBJDUMP}"
			"-DMODULE=$<TARGET_FILE:${MODULE}>" -P "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/check_rom_script.cmake"
			VERBATIM)

endfunction(check_rom)