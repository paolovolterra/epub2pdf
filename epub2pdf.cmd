@echo off
rem Windows launcher: add this folder to PATH, then run "epub2pdf book.epub".
where py >nul 2>nul
if errorlevel 1 (python "%~dp0epub2pdf.py" %*) else (py -3 "%~dp0epub2pdf.py" %*)
