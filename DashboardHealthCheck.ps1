<#
.SYNOPSIS
    Script de automação para Dashboard Hospital Evangélico com Health Check
.DESCRIPTION
    Este script abre a dashboard em modo kiosk e monitora continuamente a conexão.
    Em caso de falha, tenta reconectar automaticamente sem necessidade de reboot.
.NOTES
    Autor: Automação Hospital Evangélico
    Versão: 1.0 - Com Health Check Inteligente
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$DashboardUrl = "http://2311prd.cloudmv.com.br:80/Painel_PRD/ACCOUNT/LOGIN_NEW.ASPX?chave=Lz60TZqzQj4P7ExDB1t4dkSLB3xGGyOfs0c9XJvPapiU2K5uKS7NSjMpfsj1W5My5Je2PHZHXtXmkqz1BfYuww%3d%3d",
    
    [Parameter(Mandatory=$false)]
    [string]$ChromePath = "C:\Program Files\Google\Chrome\Application\chrome.exe",
    
    [Parameter(Mandatory=$false)]
    [int]$HealthCheckIntervalSeconds = 60,
    
    [Parameter(Mandatory=$false)]
    [int]$MaxReconnectAttempts = 3,
    
    [Parameter(Mandatory=$false)]
    [int]$ReconnectDelaySeconds = 10,
    
    [Parameter(Mandatory=$false)]
    [string]$LogPath = "C:\Logs\DashboardHealthCheck"
)

# Configurações
$ProcessName = "chrome"
$WindowTitle = "Painel Dashboard"

# Função para criar diretório de log se não existir
function Initialize-Logging {
    if (-not (Test-Path $LogPath)) {
        New-Item -ItemType Directory -Path $LogPath -Force | Out-Null
    }
}

# Função de logging com timestamp
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$Level] $Message"
    $logFile = Join-Path $LogPath "Dashboard_$(Get-Date -Format 'yyyy-MM-dd').log"
    
    # Escreve no console
    switch ($Level) {
        "ERROR" { Write-Host $logEntry -ForegroundColor Red }
        "WARNING" { Write-Host $logEntry -ForegroundColor Yellow }
        "SUCCESS" { Write-Host $logEntry -ForegroundColor Green }
        default { Write-Host $logEntry }
    }
    
    # Escreve no arquivo
    Add-Content -Path $logFile -Value $logEntry
}

# Função para verificar se o Chrome está em execução
function Test-ChromeRunning {
    $process = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | 
               Where-Object { $_.MainWindowTitle -like "*Painel*" -or $_.CommandLine -like "*$DashboardUrl*" }
    return $null -ne $process
}

# Função para obter o processo do Chrome da dashboard
function Get-DashboardProcess {
    return Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | 
           Where-Object { $_.CommandLine -like "*$DashboardUrl*" }
}

# Função de Health Check - Verifica se a dashboard está responsiva
function Test-DashboardHealth {
    try {
        # Tenta fazer uma requisição HTTP para verificar se o servidor responde
        $response = Invoke-WebRequest -Uri $DashboardUrl -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
        return $response.StatusCode -eq 200
    }
    catch {
        Write-Log "Health Check falhou: $($_.Exception.Message)" "WARNING"
        return $false
    }
}

# Função para fechar todos os processos do Chrome relacionados à dashboard
function Close-DashboardChrome {
    Write-Log "Fechando instâncias do Chrome da dashboard..."
    $processes = Get-DashboardProcess
    if ($processes) {
        foreach ($process in $processes) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
        }
        Write-Log "Processos do Chrome fechados com sucesso" "SUCCESS"
    }
    else {
        Write-Log "Nenhum processo do Chrome encontrado" "INFO"
    }
}

# Função para abrir a dashboard em modo kiosk
function Open-DashboardKiosk {
    Write-Log "Iniciando Chrome em modo kiosk..."
    
    # Verifica se o Chrome existe
    if (-not (Test-Path $ChromePath)) {
        Write-Log "Chrome não encontrado em: $ChromePath" "ERROR"
        return $false
    }
    
    # Argumentos para modo kiosk
    $arguments = @(
        "--kiosk",
        "--disable-session-crashed-bubble",
        "--disable-features=TranslateUI",
        "--disable-component-extensions-with-background-pages",
        "--disable-background-networking",
        "--disable-sync",
        "--disable-translate",
        "--metrics-recording-only",
        "--no-first-run",
        "--safebrowsing-disable-auto-update",
        $DashboardUrl
    )
    
    try {
        Start-Process -FilePath $ChromePath -ArgumentList $arguments -WindowStyle Normal
        Start-Sleep -Seconds 5
        
        # Verifica se o processo foi criado
        if (Test-ChromeRunning) {
            Write-Log "Dashboard aberta com sucesso em modo kiosk" "SUCCESS"
            return $true
        }
        else {
            Write-Log "Falha ao iniciar o Chrome" "ERROR"
            return $false
        }
    }
    catch {
        Write-Log "Erro ao abrir dashboard: $($_.Exception.Message)" "ERROR"
        return $false
    }
}

# Função principal de recuperação
function Recover-Dashboard {
    param(
        [int]$Attempt = 1
    )
    
    Write-Log "Tentativa de recuperação $Attempt de $MaxReconnectAttempts" "WARNING"
    
    # Fecha processos existentes
    Close-DashboardChrome
    
    # Aguarda antes de reabrir
    Start-Sleep -Seconds $ReconnectDelaySeconds
    
    # Tenta reabrir
    $success = Open-DashboardKiosk
    
    if (-not $success -and $Attempt -lt $MaxReconnectAttempts) {
        Write-Log "Falha na tentativa $Attempt. Aguardando antes de próxima tentativa..." "WARNING"
        Start-Sleep -Seconds $ReconnectDelaySeconds
        Recover-Dashboard -Attempt ($Attempt + 1)
    }
    elseif (-not $success) {
        Write-Log "Todas as tentativas de recuperação falharam. Reiniciando em 60 segundos..." "ERROR"
        Start-Sleep -Seconds 60
        Recover-Dashboard -Attempt 1
    }
    else {
        Write-Log "Recuperação bem-sucedida!" "SUCCESS"
    }
}

# Função para limpar processos órfãos
function Clear-OrphanedProcesses {
    Write-Log "Verificando processos órfãos..."
    $allChrome = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue
    $dashboardChrome = Get-DashboardProcess
    
    if ($allChrome -and -not $dashboardChrome) {
        Write-Log "Encontrado(s) processo(s) Chrome órfão(s). Limpando..." "WARNING"
        $allChrome | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
    }
}

# Função principal de monitoramento contínuo
function Start-HealthMonitoring {
    Write-Log "=" * 60
    Write-Log "Iniciando monitoramento da Dashboard Hospital Evangélico"
    Write-Log "URL: $DashboardUrl"
    Write-Log "Intervalo de Health Check: $HealthCheckIntervalSeconds segundos"
    Write-Log "Máximo de tentativas de reconexão: $MaxReconnectAttempts"
    Write-Log "=" * 60
    
    $consecutiveFailures = 0
    $maxConsecutiveFailures = 3
    
    while ($true) {
        try {
            # Verifica se o Chrome está rodando
            $chromeRunning = Test-ChromeRunning
            
            if (-not $chromeRunning) {
                Write-Log "Chrome não está em execução! Iniciando recuperação..." "ERROR"
                Recover-Dashboard -Attempt 1
                $consecutiveFailures = 0
                Start-Sleep -Seconds $HealthCheckIntervalSeconds
                continue
            }
            
            # Executa health check
            $healthOk = Test-DashboardHealth
            
            if ($healthOk) {
                Write-Log "Health Check OK - Dashboard responsiva" "SUCCESS"
                $consecutiveFailures = 0
            }
            else {
                $consecutiveFailures++
                Write-Log "Health Check FALHOU ($consecutiveFailures/$maxConsecutiveFailures)" "WARNING"
                
                if ($consecutiveFailures -ge $maxConsecutiveFailures) {
                    Write-Log "Múltiplas falhas consecutivas detectadas. Iniciando recuperação..." "ERROR"
                    Recover-Dashboard -Attempt 1
                    $consecutiveFailures = 0
                }
            }
        }
        catch {
            Write-Log "Erro inesperado no loop de monitoramento: $($_.Exception.Message)" "ERROR"
            $consecutiveFailures++
            
            if ($consecutiveFailures -ge $maxConsecutiveFailures) {
                Recover-Dashboard -Attempt 1
                $consecutiveFailures = 0
            }
        }
        
        # Aguarda próximo check
        Write-Log "Aguardando $HealthCheckIntervalSeconds segundos para próximo health check..."
        Start-Sleep -Seconds $HealthCheckIntervalSeconds
    }
}

# =====================
# EXECUÇÃO PRINCIPAL
# =====================

try {
    # Inicializa logging
    Initialize-Logging
    
    Write-Log "Script iniciado. PID: $PID"
    
    # Limpa processos órfãos antes de começar
    Clear-OrphanedProcesses
    
    # Abre a dashboard pela primeira vez
    $initialOpen = Open-DashboardKiosk
    
    if (-not $initialOpen) {
        Write-Log "Falha na abertura inicial. Tentando recuperação..." "ERROR"
        Recover-Dashboard -Attempt 1
    }
    
    # Inicia monitoramento contínuo
    Start-HealthMonitoring
}
catch {
    Write-Log "Erro crítico no script: $($_.Exception.Message)" "ERROR"
    Write-Log "Detalhes: $($_.Exception.StackTrace)" "ERROR"
    
    # Tenta uma última recuperação
    Recover-Dashboard -Attempt 1
    
    throw
}
