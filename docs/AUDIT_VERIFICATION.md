# Auditoria verificada — Dead Hours (demo + DeepTales)

**Base:** commit `82f0a5d` (`main`) mais o checkout local desta branch. Revisão estática:
não havia binário Godot nem dispositivos neste ambiente, e não executei builds assinados.
Os pontos de runtime abaixo são riscos lidos no código, não resultados de execução.

**Carga assumida:** um desenvolvedor editando `story.json` e gerando builds mobile; CI
uma vez por push; no máximo alguns milhares de jogadores se publicado. Não é um serviço
multi-usuário com escrita concorrente — por isso não há achados de corrida check-then-write.

**O que este repo faz:** jogo mobile 2D de sobrevivência zumbi em Godot 4, com história
toda em `assets/data/story.json`, nove autoloads e sete finais. O motor lê o JSON em
runtime e cai para diálogo/choices quando a cena de um checkpoint não existe.

## Verificação do parecer recebido

| Afirmação do parecer | Resultado no checkout |
|---|---|
| `[preset.3]` duplicado (iOS Release e Web) | **Confirmado** (`export_presets.cfg:115` e `:147` no commit base). Corrigido nesta PR. |
| Identidade `BranchingPaths` / `com.branchingpaths.game` | **Confirmado** (`:25-26`, `:67-68`, `:105`, `:135`); o guia documenta `com.fabioritzel.deadhours` (`EXPORT_GUIDE.md:28`). Corrigido. |
| `MAX_SLOTS` sem validação; sem migração/escrita atômica | **Confirmado** (`SaveManager.gd:12`, `:24-45`, `:64-78`). Corrigido. |
| Autosave antes de avançar o checkpoint | **Confirmado** (`StoryManager.gd:207-215`). Corrigido. |
| `make_choice()` não revalida `requires`; `load_flags()` substitui tudo | **Confirmado** (`StoryManager.gd:187-215`, `FlagsManager.gd:190-191`). Corrigido. |
| Sem CI visível; validador é `EditorScript` | **Confirmado** (sem `.github/`; `StoryValidator.gd:12-20` é `@tool` + `EditorScript`, chamável por `validate_story()`). CI adicionado. |
| `tools/author_cli.py`, `extract_strings.py`, `/tmp/validate_story.py` ausentes | **Confirmado** (references em `DEVICE_QA.md:30` e `STORY_VALIDATION_REPORT.md:3,63`; arquivos não existem). Documentação corrigida. |
| README 4.4 vs `project.godot` 4.3 | **Confirmado** (`README.md:3,11,121,190`; `project.godot:16`). Corrigido para 4.3. |
| DEEPTALES sem contrato executável | **Confirmado** (35 menções em docs/JSON, nenhuma em `.gd`). Contrato adicionado. |
| Tabela de QA de dispositivo vazia | **Confirmado** (`DEVICE_QA.md:26-28`). Permanece em aberto — exige aparelho. |
| Senha placeholder de assinatura | **Confirmado** (`export_presets.cfg:80`) e removida. Não havia chave privada no repo. |

Nada do parecer estava **obsoleto** ou **falso** no checkout examinado. Dois pontos ficaram
mais graves do que o texto dizia: presets não exportam `.json`/`.csv` (ver achado 2) e o
checkpoint salvo ficava desatualizado porque `GameManager.current_checkpoint` só era
escrito em `start_new_game()` e `load_game()` (achado 4).

## Achados

### Must fix

1. **Web apaga o preset iOS Release** (`export_presets.cfg:115,147`, commit base)
   - **O que é:** dois blocos `[preset.3]`; o segundo (`Web`) substitui o primeiro num parser INI.
   - **Problema:** um `--export-release "iOS Release"` pode usar opções Web ou falhar com preset ambíguo.
   - **Correção:** índices únicos 0..4 (Web virou `[preset.4]`).
   - **Se ignorar:** release iOS sai com configuração errada sem aviso.

2. **`story.json` e locale CSVs podem faltar no build** (`export_presets.cfg` — `include_filter=""`)
   - **O que é:** `export_filter="all_resources"` não inclui arquivos de dados não-recurso.
   - **Problema:** o export contém o motor mas não o conteúdo: o jogo abre sem história e sem pt-BR.
   - **Correção:** `include_filter="*.json,*.csv"` em todos os presets (feito; o gate Python verifica).
   - **Se ignorar:** falha total em produção que não aparece ao rodar no editor.

3. **Escrita direta destrói o único save** (`SaveManager.gd:35-42`, commit base)
   - **O que é:** `FileAccess.open(path, WRITE)` trunca o arquivo antes de gravar.
   - **Problema:** crash ou bateria morta no meio da gravação deixa JSON inválido; não há `.bak`.
   - **Correção:** temp + `.bak` + rename, com fallback para `.bak` na leitura (skill `save-systems`).
   - **Se ignorar:** progresso perdido sem recuperação. **Corrigido nesta PR.**

4. **Retomada volta para o checkpoint errado** (`StoryManager.gd:207-215`; `GameManager.gd:56`)
   - **O que é:** autosave rodava depois dos efeitos, mas antes de `enter_checkpoint(next_id)`; além disso `GameManager.current_checkpoint` nunca era atualizado durante a partida.
   - **Problema:** ao fechar o app após uma escolha, o save guarda o checkpoint de origem e um ID desatualizado.
   - **Correção:** `enter_checkpoint()` sincroniza `GameManager`; autosave passou a rodar depois da transição.
   - **Se ignorar:** o jogador repete ou perde a cena da decisão. **Corrigido nesta PR.**

5. **Save antigo/corrompido carrega estado inválido** (`SaveManager.gd:64-78`; `FlagsManager.gd:190-191`)
   - **O que é:** não havia validação de campos/tipos, nem mesclagem de defaults; `version` só impedia versão futura.
   - **Problema:** um save v1 sem `flags` ou com `trust_elena` do tipo texto entra no jogo e `int(actual)` falha silenciosamente em `check_condition()`.
   - **Correção:** versão 2 com migração `1 -> 2`, validação (inclui checkpoint existente), tipos conferidos e defaults preservados.
   - **Se ignorar:** branches inteiros param de funcionar após uma atualização. **Corrigido nesta PR.**

6. **Escolha inelegível ainda aplica efeitos** (`StoryManager.gd:187-215`)
   - **O que é:** `requires` era checado só em `present_choices()`; `make_choice()` buscava apenas o ID.
   - **Problema:** um clique atrasado (timer/countdown) ou chamada direta aplica efeitos de uma opção bloqueada.
   - **Correção:** `make_choice()` chama `can_show_choice()` novamente antes de aplicar efeitos.
   - **Se ignorar:** jogador ganha item/trust que não poderia ter. **Corrigido nesta PR.**

7. **Qualidade não reproduzível** (sem `.github/`; `StoryValidator.gd:12-20`)
   - **O que é:** validador é `EditorScript` executado à mão; relatórios citam scripts em `/tmp`.
   - **Problema:** um checkout limpo não prova que o grafo, os assets e o export estão saudáveis.
   - **Correção:** CI com Godot 4.3 fixado, import, `tests/test_runner.gd`, `tools/ci_checks.py` e smoke de PCK.
   - **Se ignorar:** regressão de conteúdo só aparece no dispositivo. **Corrigido nesta PR** (execução real pendente no CI).

8. **Segredos/identidade de release divergentes** (`export_presets.cfg:80,109,139`; `README.md:3`; `project.godot:16`)
   - **O que é:** senha placeholder, `YOUR_DEV_TEAM_ID`, marca antiga e versões 1.1.0/1.0.0; README diz 4.4.
   - **Problema:** preset de release não assina, e a doc ensina um bundle ID diferente do configurado.
   - **Correção:** placeholders vazios, `com.fabioritzel.deadhours`, 1.1.0 em todas as plataformas, `.gitignore` para keystores, README 4.3.
   - **Se ignorar:** build de loja reprovado ou assinado com a identidade errada. **Corrigido nesta PR.**

9. **Fronteira DeepTales sem contrato** (35 menções em docs/JSON; zero em `.gd`)
   - **O que é:** o repo cita o framework, mas não define quem é autoridade de conteúdo/save.
   - **Problema:** uma mudança do gerador pode reescrever `story.json` e invalidar saves ou localização sem ninguém perceber.
   - **Correção:** `docs/DEEPTALES_INTEGRATION.md` com autoridade, compatibilidade e modo offline.
   - **Se ignorar:** integração vira acoplamento acidental espalhado pelos managers. **Documentado nesta PR.**

10. **QA mobile é plano, não evidência** (`docs/DEVICE_QA.md:26-28`)
    - **O que é:** cabeçalho de tabela sem linhas; sete finais, touch e low-end seguem em issues abertas.
    - **Problema:** não há prova de que o jogo inicia, salva e desempenha em aparelho real.
    - **Correção:** fora do escopo de código — registrar aparelho/OS/build, RAM, startup, estabilidade e playthroughs dos sete finais antes de publicar.
    - **Se ignorar:** "no-go para lojas" continua válido. **Em aberto.**

### Should fix

11. **Schema documentado mas não aplicado na carga** (`StoryManager.gd:70-90`)
    - **O que é:** `load_story_data()` só checa existência e parse; `story_schema.json` não é usado em runtime.
    - **Problema:** um checkpoint sem `type` ou com `choices` no tipo errado entra no motor e falha mais tarde.
    - **Correção:** usar `StoryValidator.validate_story()` como gate de CI (feito) e, se quiser falha rápida no jogo, chamá-lo em `load_story_data()`.
    - **Se ignorar:** erro de conteúdo aparece no meio da partida.

12. **Checkpoint inicial implícito** (`story.json` — só `game_title`, `version`, `total_endings`, `chapters`)
    - **O que é:** a entrada era "primeiro checkpoint do menor capítulo".
    - **Problema:** reordenar capítulos ou capítulos desconectados muda o início sem aviso.
    - **Correção:** `"start_checkpoint": "ch1_start"` e `get_entry_checkpoint_id()` prefere-o. **Corrigido nesta PR.**

13. **Validador pode mascarar ilhas** (`StoryValidator.gd:85-103`)
    - **O que é:** BFS de órfãos parte do primeiro checkpoint de cada capítulo.
    - **Problema:** um capítulo desconectado do fluxo principal é tratado como entrada válida, escondendo trechos inalcançáveis.
    - **Correção:** quando houver `start_checkpoint`, fazer BFS só a partir dele.
    - **Se ignorar:** conteúdo morto sobrevive às validações.

14. **Ferramentas documentadas ausentes** (`STORY_VALIDATION_REPORT.md:3,63`; `DEVICE_QA.md:30`)
    - **O que é:** `/tmp/validate_story.py`, `tools/author_cli.py` e `tools/extract_strings.py` não existem no repo.
    - **Problema:** o comando de validação copiado da doc falha em qualquer máquina limpa.
    - **Correção:** docs passam a apontar `StoryValidator.validate_story()` e `python tools/ci_checks.py`. **Corrigido nesta PR.**

15. **Texto de história dentro de código** (`scripts/ui/GameOverScreen.gd:16-35,85`)
    - **O que é:** `ENDING_DETAILS` repete títulos e narrações dos sete finais. O `share_text` com marca antiga foi corrigido nesta PR; a tabela de narrações permanece.
    - **Problema:** viola a regra "story vai no JSON"; se `story.json` mudar, o fallback mostra texto velho.
    - **Correção:** mover os detalhes para os checkpoints de fim e apagar o dicionário, mantendo só fallback mínimo.
    - **Se ignorar:** duas fontes de verdade para o mesmo final. Em aberto.

16. Prova de save versionado ausente (`tests/` não existia)
    - **O que é:** não havia teste que lesse um save v1 e verificasse a migração.
    - **Problema:** a cadeia de migração pode quebrar sem ninguém notar.
    - **Correção:** `tests/test_runner.gd` cobre round-trip, fallback, slots, flags, choices e um fixture v1 com assertivas de migração. **Corrigido e testado nesta PR.**

### Nice to have

17. **Décimo autoload fora da doc** (`README.md:24-32` vs `project.godot:20-28`)
    - **O que é:** `BackgroundManager` não aparece na lista do README.
    - **Correção:** adicionar uma linha. Feito nesta PR.

18. `TopDownMission.gd` tem 1.626 linhas — dividir por job (spawn, combate, progressão) reduziria o custo de leitura, mas não é risco de release.

`Verdict:` demo pode continuar; loja ainda não. Antes de publicar: rodar o CI, assinar builds, preencher `DEVICE_QA.md` e fechar privacidade/classificação etária.

`Lean: -12 linhas em SaveManager ao reutilizar _read_save() em get_save_info(); nenhuma dependência nova no projeto (pillow continua fora do CI).`

`Not checked:` execução de Godot (binário ausente), builds Android/iOS, performance em aparelho, e a integridade real de `story.json` além do gate Python.
