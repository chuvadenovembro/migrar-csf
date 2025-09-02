#!/usr/bin/env bash
# Migração automatizada do CSF para a edição open-source GPL (v15.00)
# Baseado no guia: https://github.com/centminmod/configserver-scripts/blob/main/README-gpl-csf.md#-migration-guide
# Compatível com RHEL/AlmaLinux/CentOS 7/8/9+ (e genérico Debian/Ubuntu)
# Execução: bash migrar_csf.sh [opções]

###############################################################################
# ====================== OPÇÕES AJUSTÁVEIS PELO USUÁRIO =======================
# Desative ou ative o auto-update do CSF/OSS. Por padrão, DESLIGADO ("0").
# Altere aqui ou sobrescreva com --auto-updates=0|1
AUTO_UPDATES="0"
###############################################################################

set -euo pipefail

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
LIGHT_BLUE='\033[1;36m'
NC='\033[0m' # No Color

### ===== Defaults internos =====
CSF_SOURCE_URL_DEFAULT="https://github.com/waytotheweb/scripts/raw/refs/heads/main/csf.tgz"
BACKUP_BASE_DEFAULT="/root/csf-migration-backups"
LOG_FILE="/var/log/csf_migration_$(date +%Y%m%d_%H%M%S).log"

### ===== Flags/params =====
DRY_RUN=0
NO_RESTORE=0
CSF_SOURCE_URL="$CSF_SOURCE_URL_DEFAULT"
BACKUP_BASE="$BACKUP_BASE_DEFAULT"

usage() {
  cat <<EOF
Uso: $0 [opções]

Opções:
  --dry-run               Mostra o que será feito sem aplicar mudanças
  --no-restore            NÃO restaurar as configs do backup (instala "limpo")
  --source-url URL        URL do csf.tgz (padrão: $CSF_SOURCE_URL_DEFAULT)
  --backup-dir DIR        Pasta base dos backups (padrão: $BACKUP_BASE_DEFAULT)
  --auto-updates=0|1      Sobrescreve a variável AUTO_UPDATES definida no topo
  -h, --help              Esta ajuda

Exemplos:
  $0
  $0 --source-url "https://meu-espelho.local/csf.tgz"
  $0 --no-restore
  $0 --dry-run
  $0 --auto-updates=1
EOF
}

log()      { echo -e "[$(date +%F\ %T)] $*" | tee -a "$LOG_FILE"; }
log_info() { echo -e "${LIGHT_BLUE}[INFO]${NC} [$(date +%F\ %T)] $*" | tee -a "$LOG_FILE"; }
log_ok()   { echo -e "${GREEN}[OK]${NC} [$(date +%F\ %T)] $*" | tee -a "$LOG_FILE"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} [$(date +%F\ %T)] $*" | tee -a "$LOG_FILE"; }
log_err()  { echo -e "${RED}[ERROR]${NC} [$(date +%F\ %T)] $*" | tee -a "$LOG_FILE"; }
run()      { if [[ "$DRY_RUN" -eq 1 ]]; then log_info "[DRY-RUN] $*"; else log_info "[RUN] $*"; eval "$@" 2>&1 | tee -a "$LOG_FILE"; fi }
exists()   { command -v "$1" >/dev/null 2>&1; }

# Parse de argumentos
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --no-restore) NO_RESTORE=1; shift ;;
    --source-url) CSF_SOURCE_URL="${2:-$CSF_SOURCE_URL_DEFAULT}"; shift 2 ;;
    --backup-dir) BACKUP_BASE="${2:-$BACKUP_BASE_DEFAULT}"; shift 2 ;;
    --auto-updates=*)
      AUTO_UPDATES="${1#*=}"
      if [[ "$AUTO_UPDATES" != "0" && "$AUTO_UPDATES" != "1" ]]; then
        echo "Valor inválido para --auto-updates (use 0 ou 1)"; exit 2
      fi
      shift
      ;;
    -h|--help) usage; exit 0 ;;
    *) shift ;;
  esac
done

if [[ $EUID -ne 0 ]]; then
  log_err "Este script precisa ser executado como root."
  exit 1
fi

echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}           MIGRAÇÃO CSF PARA VERSÃO GPL (v15.00)           ${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
log_info "Log em: $LOG_FILE"
log_info "URL fonte do csf.tgz: $CSF_SOURCE_URL"
log_info "Backup base: $BACKUP_BASE"
log_info "AUTO_UPDATES desejado: \"$AUTO_UPDATES\""
[[ "$DRY_RUN" -eq 1 ]] && log_warn "Modo DRY-RUN Ativado"

### ===== Detecta painel e init =====
PANEL="generic"
[[ -e "/usr/local/cpanel/version" ]] && PANEL="cpanel"
[[ -e "/usr/local/directadmin/directadmin" ]] && PANEL="directadmin"
[[ -e "/usr/local/interworx" ]] && PANEL="interworx"
[[ -e "/usr/local/cwpsrv" ]] && PANEL="cwp"
[[ -e "/usr/local/vesta" ]] && PANEL="vesta"
[[ -e "/usr/local/CyberCP" ]] && PANEL="cyberpanel"
log_info "Painel detectado: ${LIGHT_BLUE}$PANEL${NC}"

if pidof systemd >/dev/null 2>&1; then INIT="systemd"; else INIT="sysv"; fi
log_info "Sistema de init detectado: ${LIGHT_BLUE}$INIT${NC}"

### ===== Backup =====
TS="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="$BACKUP_BASE/backup_$TS"
mkdir -p "$BACKUP_DIR"

backup_path_if_exists() {
  local src="$1"
  if [[ -e "$src" ]]; then
    # Garante diretório destino antes de criar o tar
    local dst="$BACKUP_DIR$(echo "$src" | sed 's#/$##').tgz"
    run "mkdir -p '$(dirname "$dst")'"
    run "tar -C / -czf '$dst' '${src#/}'"
  else
    log_warn "$src não existe, pulando backup."
  fi
}

log_info "Fazendo backup da configuração atual do CSF..."
backup_path_if_exists "/etc/csf"
backup_path_if_exists "/usr/local/csf"
log_ok "Backups salvos em: ${LIGHT_BLUE}$BACKUP_DIR${NC}"

### ===== Parada segura do CSF/LFD =====
if exists csf; then
  run "csf -x || true"   # desabilitar regras
fi
if [[ "$INIT" == "systemd" ]]; then
  run "systemctl stop lfd || true"
else
  run "service lfd stop || true"
fi

### ===== Download/instalação =====
WORKDIR="/usr/src"
CSF_TGZ="$WORKDIR/csf.tgz"
INSTALL_DIR="$WORKDIR/csf"

run "mkdir -p '$WORKDIR'"
run "rm -f '$CSF_TGZ'"
run "rm -rf '$INSTALL_DIR'"

# Pré-requisitos básicos
if ! exists wget; then run "yum -y install wget || dnf -y install wget || apt -y install wget"; fi
if ! exists tar; then  run "yum -y install tar  || dnf -y install tar  || apt -y install tar"; fi
if ! exists perl; then run "yum -y install perl || dnf -y install perl || apt -y install perl"; fi

log_info "Baixando CSF GPL v15.00 de: ${LIGHT_BLUE}$CSF_SOURCE_URL${NC}..."
if run "wget -O '$CSF_TGZ' '$CSF_SOURCE_URL'"; then
  log_ok "Download concluído com sucesso"
else
  log_err "Falha no download do CSF. Verifique a URL e conectividade."
  exit 1
fi

log_info "Extraindo arquivo csf.tgz..."
if run "tar -C '$WORKDIR' -xzf '$CSF_TGZ'"; then
  log_ok "Extração concluída com sucesso"
else
  log_err "Falha na extração do arquivo CSF."
  exit 1
fi

log_info "Executando instalador do CSF..."
case "$PANEL" in
  cpanel)      INSTALL_SH="install.cpanel.sh" ;;
  directadmin) INSTALL_SH="install.directadmin.sh" ;;
  interworx)   INSTALL_SH="install.interworx.sh" ;;
  cwp)         INSTALL_SH="install.cwp.sh" ;;
  vesta)       INSTALL_SH="install.vesta.sh" ;;
  cyberpanel)  INSTALL_SH="install.cyberpanel.sh" ;;
  *)           INSTALL_SH="install.sh" ;;
esac

if [[ "$DRY_RUN" -eq 1 ]]; then
  log_info "[DRY-RUN] sh '$INSTALL_DIR/$INSTALL_SH'"
else
  if ( cd "$INSTALL_DIR" && sh "$INSTALL_SH" 2>&1 | tee -a "$LOG_FILE" ); then
    log_ok "Instalação do CSF concluída com sucesso"
  else
    log_err "Falha na instalação do CSF. Verifique o log para detalhes."
    exit 1
  fi
fi

### ===== Restaura configs (opcional) =====
if [[ "$NO_RESTORE" -eq 0 ]]; then
  log_info "Restaurando arquivos de configuração do backup..."
  declare -a CFGS=(
    "etc/csf/csf.conf"
    "etc/csf/csf.allow"
    "etc/csf/csf.deny"
    "etc/csf/csf.ignore"
    "etc/csf/csf.pignore"
    "etc/csf/regex.custom.pm"
    "etc/csf/ui/ui.allow"
    "etc/csf/ui/ui.ignore"
    "etc/csf/ui/ui.minipass"
    "etc/csf/lfd.ignore"
    "etc/csf/lfd.logignore"
    "etc/csf/lfd.conf"
  )
  for item in "${CFGS[@]}"; do
    B_TAR="$BACKUP_DIR/$(dirname "/$item").tgz"
    if [[ -f "$B_TAR" ]] && tar -tzf "$B_TAR" "$item" >/dev/null 2>&1; then
      run "tar -xzf '$B_TAR' -C / '$item'"
    fi
  done
  log_ok "Configurações restauradas do backup"
else
  log_warn "NO_RESTORE=1 — não restaurando configs do backup (instalação limpa)."
fi

### ===== Impõe AUTO_UPDATES no /etc/csf/csf.conf (no topo) =====
CSF_CONF="/etc/csf/csf.conf"
if [[ -f "$CSF_CONF" ]]; then
  log_info "Configurando AUTO_UPDATES = \"$AUTO_UPDATES\" no csf.conf..."
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log_info "[DRY-RUN] (inserir/substituir) AUTO_UPDATES = \"$AUTO_UPDATES\" em $CSF_CONF"
  else
    if grep -q '^AUTO_UPDATES' "$CSF_CONF"; then
      sed -i "s/^AUTO_UPDATES *=.*$/AUTO_UPDATES = \"$AUTO_UPDATES\"/" "$CSF_CONF"
      log_ok "AUTO_UPDATES atualizado para \"$AUTO_UPDATES\" (desabilitando atualizações automáticas)"
    else
      sed -i "1iAUTO_UPDATES = \"$AUTO_UPDATES\"" "$CSF_CONF"
      log_ok "AUTO_UPDATES configurado para \"$AUTO_UPDATES\" (desabilitando atualizações automáticas)"
    fi
  fi
else
  log_err "$CSF_CONF não encontrado após instalação!"
  exit 1
fi

### ===== Reinicializa CSF/LFD =====
log_info "Reinicializando CSF e LFD..."
if exists csf; then
  if run "csf -r || csf -e"; then
    log_ok "CSF reiniciado com sucesso"
  else
    log_err "Falha ao reiniciar CSF"
  fi
fi

if [[ "$INIT" == "systemd" ]]; then
  if run "systemctl restart lfd || systemctl start lfd"; then
    log_ok "Serviço LFD reiniciado com sucesso"
  else
    log_err "Falha ao reiniciar o serviço LFD"
  fi
else
  if run "service lfd restart || service lfd start"; then
    log_ok "Serviço LFD reiniciado com sucesso"
  else
    log_err "Falha ao reiniciar o serviço LFD"
  fi
fi

### ===== Validação final =====
echo -e "\n${LIGHT_BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${LIGHT_BLUE}                    VALIDAÇÃO FINAL                        ${NC}"
echo -e "${LIGHT_BLUE}═══════════════════════════════════════════════════════════${NC}"

ERRORS_FOUND=0

if exists csf; then
  log_info "Verificando versão do CSF instalada..."
  if [[ "$DRY_RUN" -eq 1 ]]; then
    # No modo DRY-RUN, simula que a versão 15.x seria instalada
    CSF_VERSION="csf: v15.00 (DirectAdmin GPL)"
    echo -e "${GREEN}✓ CSF Versão: $CSF_VERSION (simulado)${NC}"
    log_ok "CSF versão 15.x seria instalado com sucesso"
  else
    CSF_VERSION=$(csf -v 2>/dev/null | head -n1 || echo "Versão não encontrada")
    if [[ "$CSF_VERSION" == *"15."* ]]; then
      echo -e "${GREEN}✓ CSF Versão: $CSF_VERSION${NC}"
      log_ok "CSF versão 15.x instalado com sucesso"
    else
      echo -e "${RED}✗ CSF Versão: $CSF_VERSION${NC}"
      log_err "Versão do CSF não é 15.x - possível problema na instalação"
      ERRORS_FOUND=1
    fi
  fi
  
  log_info "Verificando regras do firewall..."
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "${GREEN}✓ Regras do firewall: OK (simulado)${NC}"
    log_ok "Regras do firewall seriam carregadas corretamente"
  else
    if csf -l >/dev/null 2>&1; then
      echo -e "${GREEN}✓ Regras do firewall: OK${NC}"
      log_ok "Regras do firewall carregadas corretamente"
    else
      echo -e "${RED}✗ Regras do firewall: ERRO${NC}"
      log_err "Problema ao carregar regras do firewall"
      ERRORS_FOUND=1
    fi
  fi
  
  log_info "Verificando status do LFD..."
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "${GREEN}✓ Serviço LFD: Ativo (simulado)${NC}"
    log_ok "Serviço LFD estaria rodando"
  else
    if [[ "$INIT" == "systemd" ]]; then
      if systemctl is-active lfd >/dev/null 2>&1; then
        echo -e "${GREEN}✓ Serviço LFD: Ativo${NC}"
        log_ok "Serviço LFD está rodando"
      else
        echo -e "${RED}✗ Serviço LFD: Inativo${NC}"
        log_err "Serviço LFD não está rodando"
        ERRORS_FOUND=1
      fi
    else
      if service lfd status >/dev/null 2>&1; then
        echo -e "${GREEN}✓ Serviço LFD: Ativo${NC}"
        log_ok "Serviço LFD está rodando"
      else
        echo -e "${RED}✗ Serviço LFD: Inativo${NC}"
        log_err "Serviço LFD não está rodando"
        ERRORS_FOUND=1
      fi
    fi
  fi
  
  log_info "Executando teste de módulos Perl..."
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "${GREEN}✓ Módulos Perl: OK (simulado)${NC}"
    log_ok "Todos os módulos Perl necessários estariam disponíveis"
  else
    if perl /usr/local/csf/bin/csftest.pl >/dev/null 2>&1; then
      echo -e "${GREEN}✓ Módulos Perl: OK${NC}"
      log_ok "Todos os módulos Perl necessários estão disponíveis"
    else
      echo -e "${YELLOW}⚠ Módulos Perl: Alguns módulos podem estar ausentes${NC}"
      log_warn "Execute 'perl /usr/local/csf/bin/csftest.pl' para detalhes"
    fi
  fi
else
  echo -e "${RED}✗ CSF não encontrado após instalação!${NC}"
  log_err "CSF não encontrado no sistema - instalação falhou"
  ERRORS_FOUND=1
fi

echo -e "\n${GREEN}═══════════════════════════════════════════════════════════${NC}"
if [[ $ERRORS_FOUND -eq 0 ]]; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "${GREEN}              ✅ SIMULAÇÃO CONCLUÍDA COM SUCESSO! ✅        ${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
    log_ok "Simulação da migração para CSF GPL v15.00 concluída com sucesso!"
    echo -e "${GREEN}\n🔥 CSF GPL v15.00 seria instalado e funcionando perfeitamente!${NC}"
    echo -e "${LIGHT_BLUE}📁 Backups seriam salvos em: $BACKUP_DIR${NC}"
    echo -e "${LIGHT_BLUE}📋 Log seria detalhado em: $LOG_FILE${NC}"
    echo -e "${YELLOW}\n💡 Execute sem --dry-run para realizar a migração real.${NC}\n"
  else
    echo -e "${GREEN}              ✅ MIGRAÇÃO CONCLUÍDA COM SUCESSO! ✅          ${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
    log_ok "Migração para CSF GPL v15.00 concluída com sucesso!"
    echo -e "${GREEN}\n🔥 CSF GPL v15.00 está instalado e funcionando!${NC}"
    echo -e "${LIGHT_BLUE}📁 Backups salvos em: $BACKUP_DIR${NC}"
    echo -e "${LIGHT_BLUE}📋 Log detalhado em: $LOG_FILE${NC}\n"
  fi
else
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "${RED}              ⚠️  SIMULAÇÃO COM PROBLEMAS! ⚠️             ${NC}"
    echo -e "${RED}═══════════════════════════════════════════════════════════${NC}"
    log_err "Simulação detectou $ERRORS_FOUND possível(is) problema(s)"
    echo -e "${RED}\n❌ Verifique os problemas identificados acima.${NC}"
    echo -e "${YELLOW}💡 Resolva os problemas antes de executar a migração real.${NC}\n"
  else
    echo -e "${RED}              ⚠️  MIGRAÇÃO COM PROBLEMAS! ⚠️               ${NC}"
    echo -e "${RED}═══════════════════════════════════════════════════════════${NC}"
    log_err "Migração concluída mas com $ERRORS_FOUND erro(s) encontrado(s)"
    echo -e "${RED}\n❌ Verifique os erros acima e consulte o log para mais detalhes.${NC}"
    echo -e "${LIGHT_BLUE}📁 Backups disponíveis em: $BACKUP_DIR${NC}"
    echo -e "${LIGHT_BLUE}📋 Log detalhado em: $LOG_FILE${NC}\n"
    exit 1
  fi
fi
