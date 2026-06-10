# CompraFacil

Lista de compras inteligente: planejamento, controle de gastos em tempo real, estoque doméstico e, futuramente, sincronização familiar com login Google.

## Setup (primeira vez)

Pré-requisito: [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) instalado (`flutter doctor` ok).

```bash
cd comprafacil

# 1. Gera a pasta android/ (não sobrescreve os arquivos existentes)
flutter create . --platforms android --org com.jucimar

# 2. Dependências
flutter pub get
# se houver conflito de versões:
# flutter pub upgrade --major-versions

# 3. Gera o código do banco (Drift)
dart run build_runner build --delete-conflicting-outputs

# 4. Rodar
flutter run
```

## Documentação

- `CLAUDE.md` — guia rápido + regras de arquitetura (leia antes de codar)
- `docs/ARQUITETURA.md` — camadas e plano de sincronização
- `docs/ROADMAP.md` — sprints e progresso
- `../PLANO_COMPRAFACIL.md` — plano completo do produto
