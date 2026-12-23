# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Runs a command that must return RC:  cmake -DRC=20 -P expect_script.cmake -- COMMAND...
set(command)
set(found OFF)
math(EXPR last "${CMAKE_ARGC} - 1")
foreach(i RANGE ${last})
	if(found)
		list(APPEND command "${CMAKE_ARGV${i}}")
	elseif("${CMAKE_ARGV${i}}" STREQUAL "--")
		set(found ON)
	endif()
endforeach()
execute_process(COMMAND ${command} RESULT_VARIABLE result)
if(NOT "${result}" STREQUAL "${RC}")
	message(FATAL_ERROR "returned ${result}, not ${RC}")
endif()
