# CSF Migration Script (v14.x → v15.x)

Automated migration script for upgrading CSF Firewall from version 14.x to the new GPL version 15.x.

## Overview

This script automates the migration process from CSF proprietary version (v14.x) to the open-source GPL version (v15.x), following the official migration guide from [configserver-scripts](https://github.com/centminmod/configserver-scripts/blob/main/README-gpl-csf.md#-migration-guide).

## Key Features

- ✅ **Automatic backup** of current CSF configuration
- ✅ **Safe migration** from v14.x to v15.x
- ✅ **Configuration preservation** (optional)
- ✅ **Control panel detection** (cPanel, DirectAdmin, etc.)
- ✅ **Comprehensive validation** after migration
- ✅ **Dry-run mode** for testing
- ⚠️ **AUTO_UPDATES disabled by default** (set to "0")

## Usage

```bash
# Basic migration
./migrar_csf.sh

# Test migration without changes
./migrar_csf.sh --dry-run

# Clean installation without restoring configs
./migrar_csf.sh --no-restore

# Enable auto-updates (not recommended)
./migrar_csf.sh --auto-updates=1
```

## Options

| Option | Description |
|--------|-------------|
| `--dry-run` | Show what would be done without making changes |
| `--no-restore` | Don't restore configs from backup (clean install) |
| `--source-url URL` | Custom URL for csf.tgz download |
| `--backup-dir DIR` | Custom backup directory |
| `--auto-updates=0\|1` | Override AUTO_UPDATES setting |
| `-h, --help` | Show help message |

## Important Notes

⚠️ **AUTO_UPDATES is set to "0" by default** - This disables automatic updates as recommended for the GPL version.

⚠️ **Root privileges required** - Script must be run as root.

⚠️ **Backup created automatically** - All configurations are backed up before migration.

## Compatibility

- ✅ RHEL/AlmaLinux/CentOS 7/8/9+
- ✅ Debian/Ubuntu
- ✅ cPanel, DirectAdmin, InterWorx, CWP, VestaCP, CyberPanel
- ✅ SystemD and SysV init systems

## Migration Process

1. Backup current CSF installation
2. Stop CSF and LFD services
3. Download CSF GPL v15.x
4. Install new version
5. Restore previous configurations (optional)
6. Configure AUTO_UPDATES=0
7. Restart services
8. Validate installation

## License

This script is provided as-is under MIT License. CSF Firewall itself is licensed under GPL v3.

---

# Script de Migração do CSF (v14.x → v15.x)

Script automatizado para migração do CSF Firewall da versão 14.x para a nova versão GPL 15.x.

## Visão Geral

Este script automatiza o processo de migração do CSF versão proprietária (v14.x) para a versão GPL open-source (v15.x), seguindo o guia oficial de migração do [configserver-scripts](https://github.com/centminmod/configserver-scripts/blob/main/README-gpl-csf.md#-migration-guide).

## Principais Recursos

- ✅ **Backup automático** da configuração atual do CSF
- ✅ **Migração segura** da v14.x para v15.x
- ✅ **Preservação de configurações** (opcional)
- ✅ **Detecção de painel de controle** (cPanel, DirectAdmin, etc.)
- ✅ **Validação abrangente** após migração
- ✅ **Modo de teste** para simulação
- ⚠️ **AUTO_UPDATES desabilitado por padrão** (definido como "0")

## Uso

```bash
# Migração básica
./migrar_csf.sh

# Testar migração sem fazer alterações
./migrar_csf.sh --dry-run

# Instalação limpa sem restaurar configs
./migrar_csf.sh --no-restore

# Habilitar auto-updates (não recomendado)
./migrar_csf.sh --auto-updates=1
```

## Opções

| Opção | Descrição |
|-------|-----------|
| `--dry-run` | Mostra o que seria feito sem fazer alterações |
| `--no-restore` | Não restaura configs do backup (instalação limpa) |
| `--source-url URL` | URL personalizada para download do csf.tgz |
| `--backup-dir DIR` | Diretório de backup personalizado |
| `--auto-updates=0\|1` | Sobrescreve configuração AUTO_UPDATES |
| `-h, --help` | Mostra mensagem de ajuda |

## Notas Importantes

⚠️ **AUTO_UPDATES definido como "0" por padrão** - Isto desabilita atualizações automáticas conforme recomendado para a versão GPL.

⚠️ **Privilégios de root necessários** - Script deve ser executado como root.

⚠️ **Backup criado automaticamente** - Todas as configurações são salvas antes da migração.

## Compatibilidade

- ✅ RHEL/AlmaLinux/CentOS 7/8/9+
- ✅ Debian/Ubuntu
- ✅ cPanel, DirectAdmin, InterWorx, CWP, VestaCP, CyberPanel
- ✅ Sistemas de init SystemD e SysV

## Processo de Migração

1. Backup da instalação atual do CSF
2. Parada dos serviços CSF e LFD
3. Download do CSF GPL v15.x
4. Instalação da nova versão
5. Restauração das configurações anteriores (opcional)
6. Configuração AUTO_UPDATES=0
7. Reinicialização dos serviços
8. Validação da instalação

## Licença

Este script é fornecido como está sob Licença MIT. O CSF Firewall em si é licenciado sob GPL v3.