@echo off
setlocal
cd /d "%~dp0"
if not exist "node_modules\lucide\dist\umd\lucide.min.js" goto install
if exist "node_modules\firebase-admin\package.json" goto launch
:install
  call npm.cmd ci --ignore-scripts --no-audit --no-fund
  if errorlevel 1 goto failed
:launch
node start-local.mjs %1
if errorlevel 1 goto failed
exit /b 0
:failed
echo GO LENTA could not start. Check Node.js 22.15+ and the messages above.
pause
exit /b 1
