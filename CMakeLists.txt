# The C core on its own: its tests and the offline tools. The application is built by SwiftPM (Package.swift).
cmake_minimum_required(VERSION 3.16)
project(ionotty C)
set(CMAKE_C_STANDARD 11)

add_library(rttycore STATIC core/rtty_dec.c core/front.c core/spectrum.c core/words.c core/cty.c core/tx.c core/zoomfft.c)
target_include_directories(rttycore PUBLIC core)
target_link_libraries(rttycore PUBLIC m)

enable_testing()
add_executable(test_dec tests/test_dec.c)
target_link_libraries(test_dec rttycore)
add_test(NAME decoder COMMAND test_dec)
add_executable(test_tx tests/test_tx.c)
target_link_libraries(test_tx rttycore)
add_test(NAME transmitter COMMAND test_tx)
add_executable(test_db tests/test_db.c)
target_link_libraries(test_db rttycore)
add_test(NAME callsign_databases COMMAND test_db)

add_executable(mkwav tools/mkwav.c)
target_link_libraries(mkwav rttycore)
add_executable(decode_wav tools/decode_wav.c)
target_link_libraries(decode_wav rttycore)
