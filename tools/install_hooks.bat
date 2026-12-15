@echo off
rem Run tests automatically before every commit (needed once per downloaded folder).
cd /d "%~dp0.."
git config core.hooksPath .githooks
if errorlevel 1 (
  echo FAILED. Check that Git is installed.
) else (
  echo OK. Tests will now run before every commit.
)
pause
