# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Tests that run under volamos, https://github.com/sidick/volamos. It is found when ctest
# runs, so that ctest can run outside the container that has the compiler.
set(VOLAMOS volamos CACHE STRING "The volamos command")
set(AMIGA_TEST_TIMEOUT 3000 CACHE STRING "Seconds that a test may take, also on slow machines")

# amiga_test(NAME CPU cpu LIBS dir [WORK dir] [VOLUMES NAME:dir...] [STACK bytes] [RC code]
#            [PLAIN] [DEPENDS test...] COMMAND program [argument...])
function(amiga_test NAME)
	cmake_parse_arguments(PARSE_ARGV 1 arg "PLAIN" "CPU;LIBS;WORK;STACK;RC" "VOLUMES;DEPENDS;COMMAND")
	_amiga_check_arguments(amiga_test CPU LIBS COMMAND)

	# These would not reach the program as they are here.
	if("${arg_COMMAND}" MATCHES "^;|;;|;$|\\\\;")
		message(FATAL_ERROR "amiga_test: ${NAME} has an empty argument or a semicolon")
	endif()
	if(NOT DEFINED arg_WORK)
		set(arg_WORK ${CMAKE_CURRENT_BINARY_DIR}/run/${NAME})
	endif()
	if(NOT DEFINED arg_STACK)
		set(arg_STACK 4096)
	endif()
	# The test runs in WORK, so a relative path would mean something else.
	list(GET arg_COMMAND 0 program)
	set(volumes ${arg_VOLUMES})
	list(TRANSFORM volumes REPLACE "^[^:]*:" "")
	foreach(path ${arg_WORK} ${arg_LIBS} ${program} ${volumes})
		if(NOT IS_ABSOLUTE ${path})
			message(FATAL_ERROR "amiga_test: ${NAME} needs a full path, not ${path}")
		endif()
	endforeach()
	file(MAKE_DIRECTORY ${arg_WORK})
	set(command ${VOLAMOS} --cpu ${arg_CPU} --stack ${arg_STACK} --libs-dir ${arg_LIBS})
	foreach(volume WORK:${arg_WORK} ${arg_VOLUMES})
		list(APPEND command -V ${volume})
	endforeach()
	list(APPEND command --cwd WORK:)
	if(NOT arg_PLAIN)
		list(APPEND command --sanitize --sanitize-lowmem --sanitize-wild --dirty-heap)
	endif()
	list(APPEND command ${arg_COMMAND})
	if(DEFINED arg_RC)
		set(command cmake -DRC=${arg_RC} -P ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/expect_script.cmake -- ${command})
	endif()
	add_test(NAME ${NAME} COMMAND ${command} WORKING_DIRECTORY ${arg_WORK})
	set_tests_properties(${NAME} PROPERTIES TIMEOUT ${AMIGA_TEST_TIMEOUT} DEPENDS "${arg_DEPENDS}")
endfunction(amiga_test)

# amiga_check_vectors(NAME SFD_TARGET CALLED_IN file [AFTER text] [FROZEN file]
#                     [EXCEPT regex])
function(amiga_check_vectors NAME TARGET)
	cmake_parse_arguments(PARSE_ARGV 2 arg "" "CALLED_IN;AFTER;FROZEN;EXCEPT" "")
	_amiga_check_arguments(amiga_check_vectors CALLED_IN)

	get_target_property(sfd ${TARGET} AMIGA_SFD)
	get_filename_component(file ${arg_CALLED_IN} ABSOLUTE)
	set(command python3 ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/check_vectors.py ${sfd} ${file})
	if(arg_AFTER)
		list(APPEND command "--after=${arg_AFTER}")
	endif()
	if(arg_FROZEN)
		get_filename_component(frozen ${arg_FROZEN} ABSOLUTE)
		list(APPEND command "--frozen=${frozen}")
	endif()
	if(arg_EXCEPT)
		list(APPEND command "--except=${arg_EXCEPT}")
	endif()
	add_test(NAME ${NAME} COMMAND ${command})
endfunction(amiga_check_vectors)
