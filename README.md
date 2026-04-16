# Projeto "Automação Simplificada" Hospital Evangélico

Inicialmente foi feita uma automação via "AutoHotKey", porém há dois tipos de paineis;
Um onde é aberto o Soul MV (Que necessita de automação) localizado no Pronto Atendimento e outro é exibido apenas uma Dashboard (Que não necessita de automação) que é exibida nos postos,
este segundo utilizamos uma tatica simples via agendador de tarefas, que vou chamar de "Simplificado" é este que iremos utilizar aqui, este passo a passo é um guia para quem estiver atuando na unidade.

---

## 🚀 NOVA VERSÃO COM HEALTH CHECK INTELIGENTE

Foi desenvolvida uma versão melhorada com **monitoramento contínuo** e **recuperação automática**, eliminando a necessidade de reboots agendados a cada 8 horas.

### ✨ Principais Melhorias

| Versão Antiga | Nova Versão com Health Check |
|--------------|------------------------------|
| Reboot a cada 8h forçado | Recuperação automática apenas quando necessário |
| Sem monitoramento | Health Check a cada 60 segundos |
| Perda de conexão até o reboot | Reconexão inteligente em caso de falha |
| Logs manuais | Logs automáticos com timestamp |
| Sem tratamento de erros | Múltiplas tentativas de recuperação |

### 📁 Arquivos Incluídos

- `DashboardHealthCheck.ps1` - Script principal com health check
- `config.json` - Configurações personalizáveis
- `Start-Dashboard.bat` - Launcher com elevação de privilégios

---

## 🛠️ Instalação da Nova Versão

### 1. Auto-Login do Windows

Necessário fazer o 'auto-login' via registro ou utilizando [Autologon v3.10](https://learn.microsoft.com/pt-br/sysinternals/downloads/autologon) nas estações.

Caso prefira criar a .bat, coloque o seguinte codigo e execute como administrador para inserir no registro, se atente a substituir o dominio/login/senha:

```batch
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v AutoAdminLogon /t REG_SZ /d 1 /f
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v DefaultDomainName /t REG_SZ /d SEU_DOMINIO_SE_HOUVER /f
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v DefaultUserName /t REG_SZ /d SEU_LOGIN /f
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v DefaultPassword /t REG_SZ /d SUA_SENHA /f
```

### 2. Copiar Arquivos para a Estação

Copie os seguintes arquivos para `C:\Dashboard\`:

```
C:\Dashboard\
├── DashboardHealthCheck.ps1
├── config.json
└── Start-Dashboard.bat
```

### 3. Personalizar Configurações (Opcional)

Edite o arquivo `config.json` para ajustar:

```json
{
    "DashboardUrl": "http://2311prd.cloudmv.com.br:80/Painel_PRD/ACCOUNT/LOGIN_NEW.ASPX?chave=...",
    "ChromePath": "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe",
    "HealthCheckIntervalSeconds": 60,
    "MaxReconnectAttempts": 3,
    "ReconnectDelaySeconds": 10,
    "LogPath": "C:\\Logs\\DashboardHealthCheck"
}
```

### 4. Criar Tarefa no Agendador

No gerenciador de Tarefas do Windows (`taskschd.msc`), crie um agendamento:

1. **Ação**: Iniciar programa
2. **Programa/script**: `powershell.exe`
3. **Argumentos**: `-ExecutionPolicy Bypass -File "C:\Dashboard\Start-Dashboard.bat"`
4. **Gatilho**: Ao fazer logon
5. **Configurações avançadas**:
   - ✅ Executar com privilégios mais altos
   - ✅ Executar mesmo se usuário não estiver logado
   - ✅ Iniciar somente se conectado à rede

![Agendador](https://i.ibb.co/pjypB6Hc/Apos-Logon.jpg)

### 5. Remover Reboots Agendados (Opcional)

Com o novo sistema de health check, **não é mais necessário** o reboot a cada 8 horas. Você pode remover a tarefa de reboot antigo.

---

## 📊 Como Funciona o Health Check

### Fluxo de Monitoramento

```
1. Script inicia → Abre Chrome em modo kiosk
2. Aguarda 60 segundos
3. Verifica se processo Chrome está rodando
4. Testa conectividade com dashboard (HTTP request)
5. Se OK → Continua monitorando
6. Se FALHOU → Conta falhas consecutivas
7. 3 falhas consecutivas → Inicia recuperação:
   - Fecha processos órfãos
   - Aguarda 10 segundos
   - Reabre dashboard (até 3 tentativas)
8. Retorna ao passo 2
```

### Logs

Os logs são salvos em `C:\Logs\DashboardHealthCheck\` com formato:

```
[2025-01-15 10:30:45] [INFO] Script iniciado. PID: 12345
[2025-01-15 10:31:45] [SUCCESS] Health Check OK - Dashboard responsiva
[2025-01-15 10:32:45] [WARNING] Health Check FALHOU (1/3)
[2025-01-15 10:33:45] [WARNING] Health Check FALHOU (2/3)
[2025-01-15 10:34:45] [ERROR] Múltiplas falhas consecutivas detectadas. Iniciando recuperação...
[2025-01-15 10:34:46] [SUCCESS] Recuperação bem-sucedida!
```

---

## 🔧 Parâmetros Avançados

O script PowerShell aceita parâmetros personalizados:

```powershell
.\DashboardHealthCheck.ps1 `
    -DashboardUrl "http://seu-dashboard" `
    -HealthCheckIntervalSeconds 30 `
    -MaxReconnectAttempts 5 `
    -LogPath "D:\Logs"
```

---

## 🆘 Solução de Problemas

### O Chrome não abre
- Verifique se o caminho do Chrome está correto em `config.json`
- Execute o script manualmente para testar: `powershell -ExecutionPolicy Bypass -File C:\Dashboard\DashboardHealthCheck.ps1`

### Health Check falha constantemente
- Verifique conectividade de rede
- Teste acesso manual à dashboard
- Ajuste timeout em `Invoke-WebRequest` no script

### Logs não são criados
- Verifique permissões de escrita em `C:\Logs\`
- Execute como administrador

---

## 📝 Versão Antiga (Método Simplificado)

Caso prefira manter o método antigo sem health check:

1. Crie um atalho abrindo o Chrome em modo kiosk:
   ```
   "C:\Program Files\Google\Chrome\Application\chrome.exe" http://2311prd.cloudmv.com.br:80/Painel_PRD/ACCOUNT/LOGIN_NEW.ASPX?chave=... --kiosk
   ```

2. Crie um `.bat` chamando o atalho:
   ```batch
   @echo off
   start "" "C:\PainelMV.lnk"
   exit
   ```

3. Agende para executar após logon

4. Mantenha reboot a cada 8h para evitar perda de conexão

![Reboot](https://i.ibb.co/Q37wqJdS/Reboot.jpg)

---

## 📞 Suporte

Para dúvidas ou problemas, consulte os logs em `C:\Logs\DashboardHealthCheck\` e entre em contato com a equipe de TI.

