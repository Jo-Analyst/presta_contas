# CRAS Contas — Prestação de Contas por Setor

Aplicativo de gestão financeira para unidades de assistência social (CRAS),
para registro, controle e prestação de contas de recursos por setor.

Desenvolvido por **Joelmir Rogério Carvalho** — versão `0.1.0`.

Plataformas: **Android** e **Windows**.

---

## Funcionalidades

### Painel (Dashboard)
- Totais de entradas e saídas do período com destaque visual.
- Gráficos por setor e por fonte de recurso.
- Atalhos rápidos para "Mês atual" e "Ano atual" (destacados quando o filtro
  corresponde ao período corrente).
- Filtros por data (período personalizado ou mês/ano).

### Lançamentos
- Registro de **ENTRADA** e **SAÍDA** com valor em Real (estilo bancário).
- Vínculo obrigatório com **setor** e **fonte de recurso**.
- Campos: data do movimento, descrição, documento, favorecido, categoria,
  observação.
- **Anexos**: múltiplos comprovantes por lançamento (imagem PNG/JPG/WEBP ou
  PDF), com hash SHA-256 e armazenamento em pasta própria por lançamento.
- **Validação de saldo**: uma SAÍDA só é permitida se houver saldo suficiente
  no par `(setor_id, fonte_id)` — entradas de um setor não liberam saídas de
  outro, mesmo na mesma fonte.
- Busca por descrição, favorecido, documento, categoria, setor ou fonte.

### Cadastros
- **Setores** (nome, sigla, responsável, matrícula, ativo/inativo).
- **Fontes de recurso** (nome, código, descrição, ativo/inativo).
- Exclusão bloqueada quando existem lançamentos vinculados (`ON DELETE
  RESTRICT`), com mensagem orientando inativar o registro.

### Relatórios PDF
- Relatório de prestação de contas filtrado por período, setor e fonte.
- Datas em `dd/MM/yyyy` e emissão com horário `dd/MM/yyyy HH:mm:ss`.
- Visualização embutida (`PdfPreview` sem barra de ações).
- Ações: **Imprimir** (diálogo de impressão nativo) e **Compartilhar / Salvar**
  (folha de compartilhamento do sistema — WhatsApp, Bluetooth, e-mail, nuvem —
  com fallback para salvar em qualquer pasta, incluindo unidades de rede).

### Configurações
- **Aparência**: tema Claro, Escuro ou Sistema (`SegmentedButton`),
  persistido no SQLite.
- Configuração institucional editável (órgão, unidade, município/UF e CNPJ
  com máscara), persistida na tabela `instituicao_config` do SQLite e usada
  no cabeçalho dos relatórios PDF.
- Backup e restauração do banco de dados.
- Trilha de auditoria (registro de alterações em setores, fontes e
  lançamentos).
- Card **Sobre** com descrição, versão e desenvolvedor.

---

## Stack

| Camada | Tecnologia |
|---|---|
| Framework | Flutter (Material 3, `useMaterial3: true`, locale `pt_BR`) |
| Estado | `signals_flutter` (signals reativos) |
| Injeção de dependência | `get_it` |
| Banco de dados | `sqflite` (Android) / `sqflite_common_ffi` (Windows), SQLite |
| Dinheiro | `valor_centavos` `INTEGER` (centavos, sem ponto flutuante) |
| PDF | `pdf` + `printing` |
| Arquivos | `file_picker`, `crypto` (SHA-256) |
| Janela (Windows) | `window_manager` |
| Empacotamento | `flutter_launcher_icons`, `msix` |

## Regras de negócio

1. **Datas**: exibição e PDF em `dd/MM/yyyy`; armazenamento ISO `yyyy-MM-dd`.
2. **Valores**: entrada bancária da direita para a esquerda com separador de
   milhar `.` e decimal `,` (`BrlCurrencyInputFormatter`); persistidos como
   centavos inteiros (`valor_centavos > 0`).
3. **Saldo de saída**: calculado por `(setor_id, fonte_id)` como
   `entradas − saídas`; na edição, o próprio lançamento é ignorado.
4. **Integridade**: exclusão de setor/fonte com lançamentos vinculados é
   bloqueada pelo banco (`ON DELETE RESTRICT`) e pela camada de repository.
5. **Tema**: escolha do usuário persistida na tabela `configuracoes` e
   aplicada reativamente via `Signal<ThemeMode>`.
6. **Auditoria**: operações relevantes registradas em `auditoria_logs`.

---

## Estrutura do projeto

```
lib/
├── main.dart                     # bootstrap: DI, tema, window_manager (Windows)
├── app.dart                      # MaterialApp reativo (SignalBuilder)
├── controllers/                  # controllers com signals (estado da UI)
├── core/
│   ├── config/                   # configuração do app
│   ├── database/                 # database_helper + migrações versionadas
│   ├── di/                       # service_locator (get_it)
│   ├── errors/                   # exceções de domínio
│   ├── theme/                    # AppTheme light/dark
│   └── utils/                    # moeda, datas, plataforma
├── models/                       # entidades e DTOs
├── pages/                        # telas e dialogs
├── repositories/                 # acesso ao SQLite
├── services/                     # PDF, backup, arquivos
└── widgets/                      # componentes reutilizáveis
```

## Banco de dados (SQLite, versão 3)

| Tabela | Conteúdo |
|---|---|
| `setores` | Setores com responsável e matrícula |
| `fontes` | Fontes de recurso |
| `lancamentos` | Movimentos (entrada/saída), `valor_centavos`, FKs `RESTRICT` |
| `comprovantes` | Anexos por lançamento (`ON DELETE CASCADE`), SHA-256 |
| `auditoria_logs` | Trilha de auditoria |
| `configuracoes` | Preferências chave/valor (ex.: tema) |

Migrações não destrutivas em `database_migrations.dart`
(v1 → v2 → v3). Em instalação limpa, setores e fontes iniciais do CRAS são
inseridos via `seedInitialData` (PAIF, SCFV, CadÚnico, Benefícios Eventuais,
ADM e fontes FNAS-PBF, FEAS, FMAS-MUN, IGD-PBF).

## Como executar

```bash
flutter pub get
flutter run            # debug
flutter run -d windows   # Windows desktop
flutter run -d <device>  # Android
```

## Build de release

```bash
# Android APK
flutter build apk
# saída: build/app/outputs/flutter-apk/app-release.apk

# Windows MSIX
flutter build windows
dart run msix:create
# saída: build/windows/x64/runner/Release/presta_contas.msix
```

## Testes

```bash
flutter test
```

Cobrem migrações do banco, regras de saldo por setor+fonte, relatórios PDF e
o `BrlCurrencyInputFormatter`.

## Notas

- O app funciona **offline** — todo o banco é local.
- Backup/restauração disponível em Configurações.
- Requer espaço em disco suficiente para builds Android (Gradle + caches).
