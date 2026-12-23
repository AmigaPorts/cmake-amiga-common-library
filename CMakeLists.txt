# Copyright © 2023-2026 Marlon Beijer <marlon@amigadev.com>
# https://github.com/mbeijer
#
# This Source Code Form is subject to the terms of the
# Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed
# with this file, You can obtain one at http://mozilla.org/MPL/2.0/.

list(APPEND CMAKE_MODULE_PATH ${CMAKE_CURRENT_LIST_DIR})
include(get_verstring)
include(add_project_info)
include(add_aminet_readme_generator)
include(sfdc)
include(bin2h)
include(extract_lha_file)
include(check_rom)
include(amiga_library)
include(amiga_test)
