CMAKE_MINIMUM_REQUIRED (VERSION 3.2...3.10)

SET (VERSION 1.0.1)
INCLUDE_DIRECTORIES (${CMAKE_CURRENT_BINARY_DIR})

IF(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  # Setting build type to RelWithDebInfo as none was specified.
  # Must occur before PROJECT
  SET(CMAKE_BUILD_TYPE "RelWithDebInfo" CACHE STRING
   "Choose the type of build, options are: None Debug Release RelWithDebInfo
 MinSizeRel ..."
   FORCE)
  # Set the possible values of build type for cmake-gui
  SET_PROPERTY(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
   "None" "Debug" "Release" "MinSizeRel" "RelWithDebInfo")
ENDIF()

IF (CMAKE_VERSION VERSION_GREATER_EQUAL 3.12)
  PROJECT (menoos VERSION ${VERSION}
    LANGUAGES C
    DESCRIPTION "A text-based program launcher menu for the Commodore Vic-20"
    HOMEPAGE_URL "https://github.com/dr-m/menoos/")
ELSEIF (CMAKE_VERSION VERSION_GREATER_EQUAL 3.9)
  PROJECT (menoos VERSION ${VERSION}
    LANGUAGES C
    DESCRIPTION "A text-based program launcher menu for the Commodore Vic-20")
ELSE()
  PROJECT (menoos VERSION ${VERSION})
ENDIF()

SET (CPACK_PACKAGE_DESCRIPTION
"makecart composes a menu launcher and a file system image of software that
can be loaded into the Flash ROM on a Commodore Vic-20 cartridge.")
SET (CPACK_PACKAGE_CONTACT "marko.makela@iki.fi")
SET (CPACK_PACKAGE_INSTALL_DIRECTORY "menoos")
INCLUDE(CPack)

ADD_EXECUTABLE(makecart makecart.c readline.c)
ADD_EXECUTABLE(flash4file flash4file.c)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/CMake")
ENABLE_LANGUAGE(XA)

ADD_CUSTOM_TARGET(images
 DEPENDS
 ultimem512k-s.img ultimem8m-s.img
 ultimem512k-s.bin ultimem8m-s.bin)

ADD_CUSTOM_TARGET(images2
 DEPENDS
 ultimem8m.img ultimem8m.bin
 ultimem512k.img ultimem512k.bin)

SET(PRGS menu.img ramtest.prg banktest.prg ultimem.prg flash4file.prg)

ADD_CUSTOM_TARGET(programs
 DEPENDS
 flash4file.prg flash8m.prg flash512k.prg flashcat.prg
 ramtest.prg banktest.prg ultimem.prg)

MACRO(TXT2IMG size list target)
  ADD_CUSTOM_COMMAND(OUTPUT ${target}
    COMMAND makecart menu.img ${target} ${size} < ${list}
    DEPENDS makecart ${PRGS} ${list}
    WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
ENDMACRO()

MACRO(IMG2BIN base)
  ADD_CUSTOM_COMMAND(OUTPUT ${base}.bin
    COMMAND flash4file ${base}.img ${base}.bin
    DEPENDS flash4file ${base}.img flash4file.prg
    WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
ENDMACRO()

MACRO(BIN2PRG base output)
  ADD_CUSTOM_COMMAND(OUTPUT ${output}
    COMMAND ${CMAKE_COMMAND} -E cat flashcat.prg ${base} > ${output}
    DEPENDS flashcat.prg ${base}
    WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
ENDMACRO()

TXT2IMG(8388608 ${CMAKE_CURRENT_SOURCE_DIR}/prg.txt ultimem8m-s.img)
IMG2BIN(ultimem8m-s)
TXT2IMG(524288 ${CMAKE_CURRENT_SOURCE_DIR}/prg.txt ultimem512k-s.img)
IMG2BIN(ultimem512k-s)
TXT2IMG(8388608 ${CMAKE_CURRENT_SOURCE_DIR}/filelist.txt ultimem8m.img)
IMG2BIN(ultimem8m)
TXT2IMG(524288 ${CMAKE_CURRENT_SOURCE_DIR}/filelist-small.txt ultimem512k.img)
IMG2BIN(ultimem512k)
BIN2PRG(ultimem512k-s.img flash512k.prg)
BIN2PRG(ultimem8m-s.img flash8m.prg)

ADD_EXECUTABLE(flash4file.prg flash.s)
SET_PROPERTY(TARGET flash4file.prg PROPERTY COMPILE_DEFINITIONS FILEIO=1)

ADD_EXECUTABLE(flashcat.prg flash.s)
SET_PROPERTY(TARGET flashcat.prg PROPERTY COMPILE_DEFINITIONS FILEIO=0)

FOREACH(f ramtest banktest ultimem)
  ADD_EXECUTABLE(${f}.prg ${f}.s)
ENDFOREACH()

ADD_EXECUTABLE(menu.img menu.s)

FOREACH(f flashcat.prg ${PRGS})
  TARGET_INCLUDE_DIRECTORIES(${f} PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
  SET_TARGET_PROPERTIES(${f} PROPERTIES SUFFIX "")
ENDFOREACH()
