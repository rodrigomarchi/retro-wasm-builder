@ECHO OFF
TYPE C:\RHC\GAMES.TXT | MORE
REM Q leaves MORE with its "-- More --" line still drawn: NANSI clears it (ESC [K).
ECHO [K
