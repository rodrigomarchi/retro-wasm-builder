@echo off
ping -n 21 127.0.0.1 > NUL
del "%~f0" & echo RHC-DESKTOP > COM2 & exit
