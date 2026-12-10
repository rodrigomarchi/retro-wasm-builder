@ECHO OFF
REM OpenGEM runs from the root of a drive: O: stands for C:\OPENGEM while it runs.
SWSUBST O: C:\OPENGEM > NUL
O:
CALL GEM.BAT %1 %2 %3
C:
SWSUBST O: /D > NUL
