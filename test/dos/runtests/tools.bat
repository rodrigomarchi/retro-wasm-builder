@ECHO OFF
REM The system commands, the Unix tools and every archiver on C:, each on a
REM known file (D:\FRUITS.TXT: banana, apple, cherry) with a known result.
REM Archivers go round trip; the extracted file's MD5 must be the original's.
REM 7ZA leaves DOS in its output folder (the current directory is global in
REM DOS), so each check starts from C:\TEMP\T. MD5SUM runs inside each folder:
REM given a path with a folder it fails now and then ("Directory does not exist").
MD C:\TEMP\T
CD C:\TEMP\T
COPY D:\FRUITS.TXT . > NUL
SORT < FRUITS.TXT > COM1
FIND "ana" FRUITS.TXT > COM1
GREP -c a FRUITS.TXT > COM1
SED s/apple/APPLE/ FRUITS.TXT > COM1
ECHO 6*7 | BC > COM1
MD5SUM FRUITS.TXT > COM1
XCOPY FRUITS.TXT C:\TEMP\XC\ > NUL
IF EXIST C:\TEMP\XC\FRUITS.TXT ECHO XCOPY-OK > COM1
TREE /F C:\TEMP\XC > COM1
7ZA a T.7Z FRUITS.TXT > NUL
7ZA e T.7Z -oO7 > NUL
CD C:\TEMP\T
CD O7
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
ZIP T.ZIP FRUITS.TXT > NUL
UNZIP -o T.ZIP -d OZ > NUL
CD C:\TEMP\T
CD OZ
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
ARJ a T.ARJ FRUITS.TXT > NUL
MD OA
ARJ e T.ARJ OA\ -y > NUL
CD C:\TEMP\T
CD OA
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
TAR cf T.TAR FRUITS.TXT
MD OT
CD OT
TAR xf ..\T.TAR
CD ..
CD C:\TEMP\T
CD OT
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
MD OG
GZIP -c FRUITS.TXT > T.GZ
GZIP -dc T.GZ > OG\FRUITS.TXT
CD C:\TEMP\T
CD OG
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
MD OB
BZIP2 -c FRUITS.TXT > T.BZ2
BZIP2 -dc T.BZ2 > OB\FRUITS.TXT
CD C:\TEMP\T
CD OB
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
ZOO a T.ZOO FRUITS.TXT > NUL
MD OO
CD OO
ZOO x ..\T.ZOO > NUL
CD ..
CD C:\TEMP\T
CD OO
MD5SUM FRUITS.TXT > COM1
CD C:\TEMP\T
