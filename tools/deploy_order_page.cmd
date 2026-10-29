@echo off
rem Deploys the customer order page (web/order-page, without src/) to
rem Cloudflare Pages production (project pally-order). Needs wrangler in
rem E:\tools\wrangler and a one-time `wrangler login`.
setlocal
set DIST=%TEMP%\pally-order-dist
if exist "%DIST%" rmdir /s /q "%DIST%"
mkdir "%DIST%"
pushd "%~dp0..\web\order-page"
copy /y _headers "%DIST%" >nul
copy /y _redirects "%DIST%" >nul
copy /y app.js "%DIST%" >nul
copy /y config.js "%DIST%" >nul
copy /y index.html "%DIST%" >nul
copy /y styles.css "%DIST%" >nul
popd
set WRANGLER_SEND_METRICS=false
call E:\tools\wrangler\node_modules\.bin\wrangler pages deploy "%DIST%" --project-name pally-order --branch main --commit-dirty=true
