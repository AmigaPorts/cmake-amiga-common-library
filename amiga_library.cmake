# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Builds shared libraries and the programs that use them. README.md describes the
# functions. The project's toolchain file must have M68K_CPU, M68K_FPU and M68K_CRT set
# to "custom", because the targets here have their own flags for these.

# Compiler and linker flags for a CPU. The code for a 68020 also runs on a 68040 and a
# 68060, which lack some of its instructions, such as the 64-bit multiply.
function(amiga_cpu_flags OUTPUT CPU)
	if(CPU STREQUAL "68020")
		set(flags -m68020-60)
	elseif(CPU MATCHES "^680[0-6]0$")
		set(flags -m${CPU})
	else()
		message(FATAL_ERROR "Unknown CPU \"${CPU}\"")
	endif()
	set(${OUTPUT} ${flags} -msoft-float PARENT_SCOPE)
endfunction(amiga_cpu_flags)

function(_amiga_check_arguments FUNCTION)
	if(arg_UNPARSED_ARGUMENTS)
		message(FATAL_ERROR "${FUNCTION}: unknown arguments: ${arg_UNPARSED_ARGUMENTS}")
	endif()
	foreach(name IN LISTS ARGN)
		if(NOT DEFINED arg_${name})
			message(FATAL_ERROR "${FUNCTION}: ${name} is missing")
		endif()
	endforeach()
	foreach(var M68K_CPU M68K_FPU M68K_CRT)
		if(NOT "${${var}}" STREQUAL "custom")
			message(FATAL_ERROR "${FUNCTION}: configure with -D${var}=custom")
		endif()
	endforeach()
endfunction(_amiga_check_arguments)

# amiga_sfd(TARGET SFD file [NOTICE text] [EDIT script] [AUTODOC file]
#           [AUTODOC_OPTIONS option...])
function(amiga_sfd TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "" "SFD;NOTICE;EDIT;AUTODOC" "AUTODOC_OPTIONS")
	_amiga_check_arguments(amiga_sfd SFD)

	get_filename_component(bin ${CMAKE_C_COMPILER} DIRECTORY)
	find_program(SFDC sfdc HINTS ${bin} REQUIRED)
	# sfdc() runs it by name.
	execute_process(COMMAND sfdc RESULT_VARIABLE result OUTPUT_QUIET ERROR_QUIET)
	if(NOT result MATCHES "^[0-9]+$")
		message(FATAL_ERROR "amiga_sfd: sfdc must be in PATH: add ${bin}")
	endif()

	get_filename_component(sfd ${arg_SFD} ABSOLUTE)
	get_filename_component(name ${sfd} NAME_WLE)
	string(REGEX REPLACE "_lib$" "" name ${name})
	file(RELATIVE_PATH relative ${CMAKE_CURRENT_SOURCE_DIR} ${sfd})
	set(out ${CMAKE_CURRENT_BINARY_DIR}/gen)
	set(own ${out}/${name})
	set(files)

	# sfdc's function table has two entries for ==alias and none for ==reserve and gaps
	# from ==bias, so that the functions after them would get the wrong place.
	set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${sfd})
	file(STRINGS ${sfd} directives REGEX "^==(alias|reserve|bias)")
	if(NOT directives MATCHES "^==bias[ \t]+30[ \t]*$")
		message(FATAL_ERROR "amiga_sfd: ${sfd} must have \"==bias 30\" once, and no ==alias or ==reserve")
	endif()
	file(MAKE_DIRECTORY ${out}/clib ${out}/inline ${out}/proto ${own})

	# The headers for programs: sfdc() writes them to include/, and the corrected ones
	# go to gen/.
	sfdc(${relative} ${TARGET}_headers)
	if(arg_EDIT)
		get_filename_component(arg_EDIT ${arg_EDIT} ABSOLUTE)
	endif()
	set(script ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/correct_header_script.cmake)
	foreach(header clib/${name}_protos.h inline/${name}.h proto/${name}.h)
		set(input ${CMAKE_CURRENT_BINARY_DIR}/include/${header})
		add_custom_command(
			OUTPUT ${out}/${header}
			COMMAND ${CMAKE_COMMAND} "-DINPUT=${input}" "-DOUTPUT=${out}/${header}"
				"-DNOTICE=${arg_NOTICE}" "-DEDIT=${arg_EDIT}" -P ${script}
			DEPENDS ${input} ${script} ${arg_EDIT}
			VERBATIM
		)
		list(APPEND files ${out}/${header})
	endforeach()

	# The library's side: functions that take registers, and their table.
	foreach(pair gates.c/gatestubs gateproto.h/gateproto functable.inc/functable)
		string(REPLACE "/" ";" pair ${pair})
		list(GET pair 0 file)
		list(GET pair 1 mode)
		add_custom_command(
			OUTPUT ${own}/${file}
			COMMAND ${SFDC} -q --target=m68k-amigaos --mode=${mode} --gateprefix=gate_
				--libarg=none -o ${own}/${file} ${sfd}
			DEPENDS ${sfd}
			VERBATIM
		)
		list(APPEND files ${own}/${file})
	endforeach()

	if(arg_AUTODOC)
		find_package(Python3 REQUIRED COMPONENTS Interpreter)
		get_filename_component(text ${arg_AUTODOC} ABSOLUTE)
		set(script ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/make_autodoc.py)
		add_custom_command(
			OUTPUT ${out}/${name}.doc
			COMMAND ${Python3_EXECUTABLE} ${script} ${sfd} ${text} ${out}/${name}.doc
				${arg_AUTODOC_OPTIONS}
			DEPENDS ${script} ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/read_sfd.py ${sfd} ${text}
			VERBATIM
		)
		list(APPEND files ${out}/${name}.doc)
	endif()

	add_custom_target(${TARGET} ALL DEPENDS ${files})
	# With make, two targets at once would run the commands that they share.
	add_dependencies(${TARGET} ${TARGET}_headers)
	set_target_properties(${TARGET} PROPERTIES
		AMIGA_SFD ${sfd}
		AMIGA_NAME ${name}
		AMIGA_DIRECTORY ${out}
		AMIGA_AUTODOC "${arg_AUTODOC}"
	)
endfunction(amiga_sfd)

# For amiga_objects() and amiga_program(): the directory with the headers of SFD.
function(_amiga_use_sfd TARGET)
	foreach(sfd IN LISTS ARGN)
		get_target_property(directory ${sfd} AMIGA_DIRECTORY)
		get_target_property(name ${sfd} AMIGA_NAME)
		target_include_directories(${TARGET} PRIVATE ${directory} ${directory}/${name})
		add_dependencies(${TARGET} ${sfd})
	endforeach()
endfunction(_amiga_use_sfd)

# amiga_objects(TARGET CPU cpu [INIT] SOURCES file... [SFD target...] [INCLUDES dir...]
#               [OPTIONS option...])
function(amiga_objects TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "INIT" "CPU" "SOURCES;SFD;INCLUDES;OPTIONS")
	_amiga_check_arguments(amiga_objects CPU SOURCES)

	amiga_cpu_flags(flags ${arg_CPU})
	if(arg_INIT)
		set(flags -m68000)
		if(NOT arg_CPU STREQUAL "68000")
			list(APPEND flags -DNEEDS_${arg_CPU})
		endif()
	endif()
	add_library(${TARGET} OBJECT ${arg_SOURCES})
	target_include_directories(${TARGET} PRIVATE ${arg_INCLUDES})
	target_compile_options(${TARGET} PRIVATE -O2 -fomit-frame-pointer -Wall -Wextra ${flags} ${arg_OPTIONS})
	_amiga_use_sfd(${TARGET} ${arg_SFD})
endfunction(amiga_objects)

function(_amiga_set_output TARGET FILE)
	get_filename_component(directory ${FILE} DIRECTORY)
	get_filename_component(name ${FILE} NAME)
	set_target_properties(${TARGET} PROPERTIES
		OUTPUT_NAME ${name}
		RUNTIME_OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/${directory}
	)
endfunction(_amiga_set_output)

# amiga_library(TARGET CPU cpu OUTPUT file OBJECTS target... [FORBID regex...]
#               [NO_TOOLCHAIN_FLOAT])
function(amiga_library TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "NO_TOOLCHAIN_FLOAT" "CPU;OUTPUT" "OBJECTS;FORBID")
	_amiga_check_arguments(amiga_library CPU OUTPUT OBJECTS)

	# newlib's malloc() and what needs its startup code.
	list(APPEND arg_FORBID "libc_a-(malloc|impure|[a-z]*exit)")
	if(arg_NO_TOOLCHAIN_FLOAT)
		list(APPEND arg_FORBID "mathieee" "libgcc\\.a\\([^)]*([sd]f|fpu)")
	endif()
	list(JOIN arg_FORBID "|" forbid)

	amiga_cpu_flags(flags ${arg_CPU})
	list(TRANSFORM arg_OBJECTS REPLACE "(.+)" "$<TARGET_OBJECTS:\\1>")
	add_executable(${TARGET} ${arg_OBJECTS})
	_amiga_set_output(${TARGET} ${arg_OUTPUT})
	set_target_properties(${TARGET} PROPERTIES LINKER_LANGUAGE C)
	set(map ${CMAKE_CURRENT_BINARY_DIR}/${arg_OUTPUT}.map)
	target_link_options(${TARGET} PRIVATE ${flags} -nostartfiles -Wl,-Map,${map})
	target_link_libraries(${TARGET} PRIVATE -lgcc -lc -lgcc)
	add_custom_command(TARGET ${TARGET} POST_BUILD
		COMMAND ${CMAKE_COMMAND} "-DMAP=${map}" "-DLIBRARY=$<TARGET_FILE:${TARGET}>"
			"-DFORBID=${forbid}" -P ${CMAKE_CURRENT_FUNCTION_LIST_DIR}/check_map_script.cmake
		VERBATIM
	)
endfunction(amiga_library)

# amiga_program(TARGET CPU cpu OUTPUT file SOURCES file... [SFD target...]
#               [INCLUDES dir...] [OPTIONS option...])
function(amiga_program TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "" "CPU;OUTPUT" "SOURCES;SFD;INCLUDES;OPTIONS")
	_amiga_check_arguments(amiga_program CPU OUTPUT SOURCES)

	amiga_cpu_flags(flags ${arg_CPU})
	add_executable(${TARGET} ${arg_SOURCES})
	_amiga_set_output(${TARGET} ${arg_OUTPUT})
	target_include_directories(${TARGET} PRIVATE ${arg_INCLUDES})
	target_compile_options(${TARGET} PRIVATE -O2 ${flags} -Wall -Wextra ${arg_OPTIONS})
	target_link_options(${TARGET} PRIVATE ${flags})
	_amiga_use_sfd(${TARGET} ${arg_SFD})
endfunction(amiga_program)

# ---- The release archive ----

# amiga_install(TARGET DESTINATION dir [STRIP])
function(amiga_install TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "STRIP" "DESTINATION" "")
	_amiga_check_arguments(amiga_install DESTINATION)

	set(file $<TARGET_FILE:${TARGET}>)
	set(depends ${TARGET})
	if(arg_STRIP)
		get_target_property(name ${TARGET} OUTPUT_NAME)
		if(NOT name)
			set(name ${TARGET})
		endif()
		set(directory ${CMAKE_CURRENT_BINARY_DIR}/stripped/${TARGET})
		set(file ${directory}/${name})
		add_custom_command(
			OUTPUT ${file}
			COMMAND ${CMAKE_COMMAND} -E make_directory ${directory}
			COMMAND ${CMAKE_STRIP} -o ${file} $<TARGET_FILE:${TARGET}>
			DEPENDS ${TARGET}
			VERBATIM
		)
		add_custom_target(${TARGET}_stripped ALL DEPENDS ${file})
		set(depends ${TARGET}_stripped)
	endif()
	install(PROGRAMS ${file} DESTINATION ${arg_DESTINATION})
	set_property(GLOBAL APPEND PROPERTY AMIGA_INSTALLED ${depends})
endfunction(amiga_install)

# amiga_install_sdk(SFD_TARGET): the headers, the SFD and the autodoc, in Developer/.
function(amiga_install_sdk TARGET)
	get_target_property(sfd ${TARGET} AMIGA_SFD)
	get_target_property(name ${TARGET} AMIGA_NAME)
	get_target_property(out ${TARGET} AMIGA_DIRECTORY)
	get_target_property(autodoc ${TARGET} AMIGA_AUTODOC)
	install(FILES ${out}/clib/${name}_protos.h DESTINATION Developer/include/clib)
	install(FILES ${out}/inline/${name}.h DESTINATION Developer/include/inline)
	install(FILES ${out}/proto/${name}.h DESTINATION Developer/include/proto)
	install(FILES ${sfd} DESTINATION Developer/sfd)
	if(autodoc)
		install(FILES ${out}/${name}.doc DESTINATION Developer/autodocs)
	endif()
	set_property(GLOBAL APPEND PROPERTY AMIGA_INSTALLED ${TARGET})
endfunction(amiga_install_sdk)

# amiga_archive(TARGET NAME name README file [DEPENDS target...]): packs what the project installs, as
# dist/name.lha with the directory name/ in it, and puts the Aminet readme beside it.
function(amiga_archive TARGET)
	cmake_parse_arguments(PARSE_ARGV 1 arg "" "NAME;README" "DEPENDS")
	_amiga_check_arguments(amiga_archive NAME README)

	find_program(LHA lha REQUIRED)
	get_filename_component(readme ${arg_README} ABSOLUTE)
	set(dist ${CMAKE_CURRENT_BINARY_DIR}/dist)
	add_custom_target(${TARGET}
		COMMAND ${CMAKE_COMMAND} -E rm -rf ${dist}
		COMMAND ${CMAKE_COMMAND} --install ${CMAKE_CURRENT_BINARY_DIR} --prefix ${dist}/${arg_NAME}
		COMMAND ${CMAKE_COMMAND} -E copy ${readme} ${dist}/${arg_NAME}.readme
		COMMAND ${CMAKE_COMMAND} -E chdir ${dist} ${LHA} aq ${arg_NAME}.lha ${arg_NAME}
		COMMAND ${LHA} l ${dist}/${arg_NAME}.lha
		VERBATIM
	)
	get_property(installed GLOBAL PROPERTY AMIGA_INSTALLED)
	if(installed OR arg_DEPENDS)
		add_dependencies(${TARGET} ${installed} ${arg_DEPENDS})
	endif()
endfunction(amiga_archive)

# amiga_unpack_archive(ARCHIVE OUTPUT): unpacks a release archive when CMake runs, for a
# project that tests it. OUTPUT is set to the directory in it.
function(amiga_unpack_archive ARCHIVE OUTPUT)
	find_program(LHA lha REQUIRED)
	get_filename_component(ARCHIVE ${ARCHIVE} ABSOLUTE)
	get_filename_component(name ${ARCHIVE} NAME_WLE)
	set(directory ${CMAKE_CURRENT_BINARY_DIR}/${name})
	set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${ARCHIVE})
	file(REMOVE_RECURSE ${directory})
	execute_process(COMMAND ${LHA} xq ${ARCHIVE} WORKING_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}
		RESULT_VARIABLE result)
	if(NOT result EQUAL 0 OR NOT IS_DIRECTORY ${directory})
		message(FATAL_ERROR "Cannot unpack ${ARCHIVE}: ${result}")
	endif()
	set(${OUTPUT} ${directory} PARENT_SCOPE)
endfunction(amiga_unpack_archive)
