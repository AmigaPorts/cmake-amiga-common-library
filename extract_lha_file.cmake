# Copyright © 2026 Marlon Beijer <marlon@amigadev.com>
# https://github.com/mbeijer
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

function(extract_lha_file target archive file outpath outputfile)

	find_program(LHA lha REQUIRED)

	add_custom_command(
			OUTPUT ${outpath}/${outputfile}
			COMMAND ${LHA} -x ${archive} ${file} -w ${outpath} -i
			DEPENDS ${archive}
			COMMENT "Extracting ${file} from ${archive} to ${outpath}/${outputfile}."
			WORKING_DIRECTORY ${outpath}
			VERBATIM
	)

endfunction(extract_lha_file)