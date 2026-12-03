#!/usr/bin/env bash
# Build engine + chay test (khong can thiet bi)
set -e
CXX=${CXX:-g++}
OUT=build
mkdir -p $OUT
$CXX -std=c++17 -O2 -Wall -Wextra -Icore/include \
     core/src/*.cpp core/tests/test_core.cpp -o $OUT/test_core
$OUT/test_core
