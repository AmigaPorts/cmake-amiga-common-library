# Copyright © 2026 Simon Dick
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Looks in a linker map for what must not be in a library, for amiga_library().
file(STRINGS "${MAP}" found REGEX "${FORBID}")
if(found)
	file(REMOVE "${LIBRARY}")
	list(JOIN found "\n" found)
	message(FATAL_ERROR "This must not be linked into ${LIBRARY}:\n${found}")
endif()
