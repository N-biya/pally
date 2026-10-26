@echo off
rem Double-click: push DB migrations, then deploy the order-page functions.
cd /d "%~dp0.."
call "%~dp0push_db.cmd"
set CLI=E:\tools\supabase-cli\node_modules\.bin\supabase.cmd
for %%F in (public-menu public-order public-proof order-status purge-requests) do (
  echo Deploying %%F...
  call %CLI% functions deploy %%F --use-api --no-verify-jwt
)
echo.
echo Done. Now set secrets once (see docs): TURNSTILE_SECRET, RATE_LIMIT_SALT, CRON_SECRET, ORDER_PAGE_ORIGINS
pause
