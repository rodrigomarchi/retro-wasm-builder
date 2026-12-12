@ECHO OFF
REM The program launcher (PGME), with a menu per category of the PC's programs.
CALL PGM %1 %2 %3
REM PGM is a batch: CALL comes back to this one. PGME leaves its own folder
REM current: back to the root, where MENU was typed.
C:
CD \
