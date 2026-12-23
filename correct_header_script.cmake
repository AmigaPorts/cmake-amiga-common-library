# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Corrects a header made by sfdc, for amiga_sfd().
file(READ "${INPUT}" text)

# sfdc names a company as the owner.
if(NOT NOTICE STREQUAL "")
	string(REPLACE "**       All Rights Reserved\n" "**   ${NOTICE}\n" text "${text}")
	if(text MATCHES "Amiga, Inc|All Rights Reserved")
		message(FATAL_ERROR "${INPUT} has a copyright notice that is not yours")
	endif()
endif()

# The project's own changes: the script changes the variable "text".
if(NOT EDIT STREQUAL "")
	include("${EDIT}")
endif()

# A 64-bit result comes in d0 and d1. The macros of inline/macros.h also say that d1 has
# something else, so the compiler may take the wrong one.
if(text MATCHES "[^A-Za-z0-9_](LP[0-9][A-Z0-9]*\\(0x[0-9a-f]*, *((unsigned |signed )?long long|u?int64_t|U?QUAD|double|DOUBLE)( int)?,[^,]*)")
	message(FATAL_ERROR "${INPUT}: a 64-bit result needs a macro of your own: ${CMAKE_MATCH_1}")
endif()

file(WRITE "${OUTPUT}" "${text}")
