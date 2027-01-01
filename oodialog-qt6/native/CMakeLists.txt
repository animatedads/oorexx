# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project. All rights reserved.
# Made available under the terms of the Common Public License v1.0
# (CPLv1.0.txt; https://www.oorexx.org/license.html).
# oodqt: the Qt6 renderer library behind ooDialog's oodWeb.cls.
# Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-14.
#   cmake -S native -B build -DOOREXX_PREFIX=/usr     (where include/oorexxapi.h and lib/librexx.so are)
cmake_minimum_required(VERSION 3.16)
project(oodqt CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC OFF)
set(CMAKE_SKIP_RPATH ON)     # no build machine paths in the library: it is found by LD_LIBRARY_PATH (the kit, the tests)
set(OOREXX_PREFIX "/usr" CACHE PATH "ooRexx install prefix")
find_package(Qt6 REQUIRED COMPONENTS Widgets PrintSupport)   # PrintSupport: the standby printer's printer dialog (v0.12.0)
find_path(OOREXX_INCLUDE oorexxapi.h HINTS ${OOREXX_PREFIX}/include ${OOREXX_PREFIX}/include/ooRexx REQUIRED)
find_library(OOREXX_LIB rexx HINTS ${OOREXX_PREFIX}/lib ${OOREXX_PREFIX}/lib64 REQUIRED)
find_library(OOREXXAPI_LIB rexxapi HINTS ${OOREXX_PREFIX}/lib ${OOREXX_PREFIX}/lib64 REQUIRED)
add_library(oodqt SHARED oodqt.cpp)
target_include_directories(oodqt PRIVATE ${OOREXX_INCLUDE})
target_link_libraries(oodqt PRIVATE Qt6::Widgets Qt6::PrintSupport ${OOREXX_LIB} ${OOREXXAPI_LIB} ${CMAKE_DL_LIBS})
target_link_options(oodqt PRIVATE "-Wl,-z,nodelete")   # v0.46.0: a sound thread held by its device may outlive the package
