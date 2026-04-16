@echo off
REM Script de inicialização para Dashboard Health Check
REM Executa o script PowerShell com permissões elevadas

echo ============================================
echo Iniciando Dashboard Hospital Evangélico
echo com Health Check Inteligente
echo ============================================
echo.

REM Verifica se está executando como administrador
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo Solicitando privilégios de administrador...
    powershell -Command "Start-Process PowerShell -ArgumentList '-ExecutionPolicy Bypass -File \"%~dp0DashboardHealthCheck.ps1\"' -Verb RunAs"
) else (
    echo Executando com privilégios de administrador...
    powershell -ExecutionPolicy Bypass -File "%~dp0DashboardHealthCheck.ps1"
)

echo.
echo Script iniciado. Verifique os logs em C:\Logs\DashboardHealthCheck
pause
