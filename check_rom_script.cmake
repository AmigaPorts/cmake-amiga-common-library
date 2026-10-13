# Copyright © 2026 Marlon Beijer <marlon@amigadev.com>
# https://github.com/mbeijer
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.
execute_process(COMMAND "${OBJDUMP}" -h "${MODULE}"
	RESULT_VARIABLE result OUTPUT_VARIABLE sections ERROR_VARIABLE error)

if(NOT result EQUAL 0)
	message(FATAL_ERROR "Cannot inspect ${MODULE}: ${error}")
endif()

string(REPLACE "\n" ";" sections "${sections}")

foreach(section IN LISTS sections)
	if(section MATCHES "[ \t]\\.(data|bss)[ \t]+([0-9a-fA-F]+)[ \t]")
		if(NOT CMAKE_MATCH_2 MATCHES "^0+$")
			message(FATAL_ERROR "Writable section in ROM module ${MODULE}: ${section}")
		endif()
	endif()
endforeach()