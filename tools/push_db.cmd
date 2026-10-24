@echo off
rem Double-click to push new database migrations to Supabase.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0push_db.ps1"
echo.
pause
