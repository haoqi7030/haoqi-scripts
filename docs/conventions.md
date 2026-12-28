# haoqi-scripts 仓库约定（草案 v0.1）

> 状态：草案，尚未提交。适用于仓库当前阶段（只有 `README.md`、无任何脚本）。
> 目标：轻量、可直接执行、不依赖额外平台。凡是本文给出的规则，都应能用一条命令或一次人工核对验证。

## 0. 当前阶段的原则

1. **先有脚本，再有结构**：目录按实际脚本增长逐步出现，不提前铺空目录、不建 monorepo 工具链。
2. **零构建**：脚本即产物，克隆后可执行，不需要编译、打包、发布流程。
3. **单一入口**：本地校验只记一个命令 `make check`，其余细节由它调用。
4. **能删就删**：约定本身保持短，超过一屏的规则先问"不加会不会出事"。

当前阶段明确**不做**：打包发布、覆盖率门禁、Docker 化、多语言插件体系、自研 CI 框架。

## 1. 目录与脚本组织

目标结构（脚本数 < 5 时可只用 `scripts/` 一级，不建二级域目录）：

```
.
├── README.md              # 脚本索引表（见 1.3）
├── Makefile               # 唯一校验入口
├── .gitignore
├── requirements.txt       # 运行期第三方 Python 依赖（可为空/不存在）
├── requirements-dev.txt   # 开发期依赖：ruff、pytest、shellcheck-py、bats
├── scripts/
│   ├── sync-labels.sh     # 脚本数 < 5：直接放 scripts/
│   └── <domain>/          # 脚本数 >= 5 或出现 2 个以上业务域后再分层
│       └── <verb>-<object>.sh
├── lib/
│   ├── shell/common.sh    # 被 >= 2 个脚本复用的 Shell 函数
│   └── python/<pkg>/      # 被 >= 2 个脚本复用的 Python 模块
└── tests/
    ├── smoke-help.sh      # 全脚本 --help 冒烟（必备）
    ├── test_<name>.py     # Python 脚本测试
    └── <name>.bats        # Shell 脚本测试
```

规则：

- **一级目录只允许**：`scripts/`、`lib/`、`tests/`，其余为根目录文件。新增一级目录需在 PR 描述里说明理由。
- **一个脚本一个文件，可独立复制运行**：不依赖仓库内相对路径之外的东西；确需共享的公共逻辑放 `lib/`。
- **禁止过早抽象**：同一段逻辑被第 2 个脚本用到时才抽到 `lib/`；第 1 次直接内联。
- **同一功能只保留一种实现**：不允许 `fetch-data.sh` 与 `fetch_data.py` 并存实现同一件事。
- 脚本内的路径引用一律基于自身位置解析，不依赖调用者的 cwd：
  ```bash
  readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  ```
- 禁止提交凭据、`.env`、真实环境私有数据；需要密钥时只读环境变量，并在仓库提供 `.env.example`。

### 1.3 README 索引（强制）

每新增/删除/改名一个脚本，同一次 PR 内更新 `README.md` 的索引表，一行一个脚本：

| 脚本 | 用途 | 示例 |
| --- | --- | --- |
| `scripts/sync-labels.sh` | 同步仓库 label 配置 | `scripts/sync-labels.sh --dry-run owner/repo` |

## 2. 文件与脚本命名

| 对象 | 规则 | 示例 |
| --- | --- | --- |
| 目录 | kebab-case | `scripts/gh-sync/` |
| Shell 脚本 | kebab-case + `.sh`，动词开头 | `sync-labels.sh`、`gen-report.sh` |
| Python 脚本 | snake_case + `.py`，动词开头 | `sync_labels.py` |
| 共享 Shell 库 | kebab-case，**无**执行位 | `lib/shell/common.sh` |
| Python 测试 | `test_<脚本名下划线化>.py` | `tests/test_sync_labels.py` |
| Shell 测试 | `<脚本名>.bats` | `tests/sync-labels.bats` |

- 动词从固定集合里选：`sync` / `fetch` / `gen` / `check` / `rotate` / `clean` / `report`。出现集合外的动词，在 PR 里说明。
- 名称表达"做什么"，不表达版本或状态：禁止 `v2`、`final`、`new`、`tmp`、`test1`、`-bak`。
- 名称 ≤ 32 字符，只用 `a-z0-9-`（`.sh`）或 `a-z0-9_`（`.py`）。
- 脚本必须可执行（`chmod +x`），库文件不加执行位——用 `git ls-files -s` 可核对模式为 `100755` / `100644`。

## 3. `--help` 与退出码

### 3.1 每个脚本必须支持 `-h` / `--help`

- `--help` **不产生任何副作用**（不写文件、不访问网络、不读必需环境变量），退出码 **0**。
- 输出到 **stdout**；帮助内容结构固定为以下段落（缺项可省，顺序不乱）：

```
Usage: scripts/gh-sync/sync-labels.sh [OPTIONS] <owner/repo>

一句话说明脚本做什么。

Arguments:
  <owner/repo>        目标仓库，形如 owner/repo

Options:
  -n, --dry-run       只打印将执行的动作，不修改任何远端状态
  -h, --help          显示本帮助
  -V, --version       显示版本

Environment:
  GITHUB_TOKEN        必需，需要 repo 读权限

Dependencies:
  curl >= 7.0, jq >= 1.6

Examples:
  scripts/gh-sync/sync-labels.sh --dry-run owner/repo
```

- 缺少必需参数时：把 `Usage:` 段打印到 **stderr**，退出码 **2**。
- 破坏性/写操作的脚本必须提供 `--dry-run`，且 `--dry-run` 走完全部只读逻辑（能暴露参数错误）。

### 3.2 输出通道

- **stdout 只放结果数据**（可被管道消费：JSON、CSV、ID 列表）。
- **日志、进度、警告一律 stderr**（`printf ... >&2`）。
- 人类可读的最终摘要可以到 stderr，禁止把日志混进 stdout。

### 3.3 退出码（全仓库统一）

| 码 | 含义 | 使用场景 |
| --- | --- | --- |
| `0` | 成功 | 正常结束 |
| `1` | 通用失败 | 未分类的运行期错误（默认值） |
| `2` | 用法错误 | 参数缺失/非法、未知选项 |
| `3` | 依赖缺失 | 找不到必需命令、Python 模块、环境变量 |
| `4` | 输入/校验失败 | 数据格式不对、目标不存在、校验和不符 |
| `130` | 被中断 | 捕获 SIGINT 后自行退出 |

- `126` / `127` 由 shell 保留，脚本不得主动返回；`>4` 的业务自定义码禁止使用。
- Shell 脚本统一 `set -euo pipefail`；Python 脚本用 `sys.exit(<上表常量>)`，不裸 `raise` 到顶层。
- 错误信息格式：`error: <对象>: <原因>`，一行，写 stderr。

## 4. 依赖声明方式

### 4.1 Python

- **优先标准库**。引入第三方库需在 PR 里说明"标准库为什么不行"。
- 运行期依赖写入根目录 `requirements.txt`，一行一个、给下界、不写死到补丁版本：
  ```
  requests>=2.31
  ```
- 无第三方依赖时不创建空的 `requirements.txt`。
- 脚本内用 **PEP 723 内联注释**声明自身所需依赖，保证单文件可复制运行：
  ```python
  # /// script
  # requires-python = ">=3.10"
  # dependencies = ["requests>=2.31"]
  # ///
  ```
- 目标版本：Python **>= 3.10**（用到更高版本特性时在 `--help` 的 `Dependencies` 段注明）。
- 需要被 import 的代码放 `lib/python/<pkg>/`，脚本通过 `sys.path.insert(0, ...)` 或 `PYTHONPATH` 引入，不做安装、不写 `setup.py`。

### 4.2 Shell

- 统一 `#!/usr/bin/env bash` + `set -euo pipefail`，**不写 sh/zsh 脚本**。
- 兼容 **bash 3.2**（macOS 默认），除非在 `--help` 中显式声明 `Requires bash >= 4.0`。
- 外部命令在脚本顶部集中声明并前置检查，缺失时退出码 `3`：
  ```bash
  REQUIRED_CMDS=(curl jq)
  for c in "${REQUIRED_CMDS[@]}"; do
    command -v "$c" >/dev/null 2>&1 || { printf 'error: 依赖缺失: %s\n' "$c" >&2; exit 3; }
  done
  ```
- 不引入任何 Shell 包管理器；`shellcheck` / `shfmt` 属开发期依赖，写进 `requirements-dev.txt` 或 README 的一行安装说明。
- 需要 GNU 专有选项（`sed -i`、`date -d`、`readlink -f`）时，改用可移植写法，或在 `--help` 的 `Dependencies` 段注明"仅 Linux"。

## 5. 测试与本地校验

### 5.1 单一入口

所有人（含 agent）在提交前只跑：

```bash
make check
```

`Makefile` 目标（仓库内已按此实现；`scripts/`、`lib/` 尚未建立时 lint/fmt 自动跳过）：

```make
SHELL := bash
PY    ?= python3

.PHONY: check lint smoke test fmt dev-setup

check: lint smoke test

lint:
	@files="$$(find scripts lib -name '*.sh' 2>/dev/null || true)"; \
	if [ -n "$$files" ]; then shellcheck -x $$files; else echo "lint: 暂无 Shell 脚本"; fi
	$(PY) -m ruff check .

smoke:
	bash tests/smoke-help.sh

test:
	@if compgen -G "tests/test_*.py" >/dev/null; then $(PY) -m pytest -q tests; \
	else echo "test: 暂无 Python 测试（--help 冒烟已覆盖）"; fi

fmt:
	@files="$$(find scripts lib -name '*.sh' 2>/dev/null || true)"; \
	if [ -n "$$files" ]; then shfmt -w -i 2 -ci $$files; else echo "fmt: 暂无 Shell 脚本"; fi
	$(PY) -m ruff format .

dev-setup:
	$(PY) -m pip install -r requirements-dev.txt
```

`requirements-dev.txt` 至少包含：

```
ruff
pytest
shellcheck-py
```

### 5.2 必备冒烟测试

`tests/smoke-help.sh` 是**唯一强制测试**：遍历所有脚本执行 `--help`，要求退出码 `0`。任何脚本进主分支前必须通过它，因此"新增脚本没写测试"仍有一层兜底。

```bash
#!/usr/bin/env bash
# 遍历 scripts/ 下所有脚本执行 --help，要求退出码 0。见 docs/conventions.md 第 5.2 节。
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0
while IFS= read -r f; do
  case "$f" in
    *.py) cmd=(python3 "$f") ;;
    *)    cmd=("$f") ;;
  esac
  if ! "${cmd[@]}" --help >/dev/null 2>&1; then
    printf 'FAIL --help: %s\n' "${f#"$root"/}" >&2
    fail=1
  fi
done < <(find "$root/scripts" -type f \( -name '*.sh' -o -name '*.py' \) 2>/dev/null | sort)
if [ "$fail" -eq 0 ]; then
  echo "smoke: OK"
fi
exit "$fail"
```

### 5.3 测试要求

- **有新逻辑就必须有测试**：改动的脚本要在 `tests/` 有对应用例；纯改帮助文本、注释可豁免，需在 PR 描述说明。
- 测试必须**离线、无副作用**：不访问真实远端、不写仓库外路径；网络与文件系统用假数据或临时目录（`mktemp -d` + `trap 'rm -rf "$TMP"' EXIT`）。
- 断言失败要能一眼看出原因：比较完整输出，不只判断退出码。
- 不做覆盖率门禁（当前阶段）。

### 5.4 提交前自查清单

- [ ] `make check` 全绿
- [ ] 新脚本的 `--help` 有 `Usage/Arguments/Options/Environment/Dependencies/Examples` 中适用段落
- [ ] `--help` 无副作用、退出码 0；缺参数退出码 2
- [ ] 新脚本已加入 `README.md` 索引表
- [ ] 无新增凭据、`.env`、真实数据、大体积产物（`git diff --cached --stat` 自查）
- [ ] 文件权限正确（脚本 `100755`）

## 6. 提交信息

采用 Conventional Commits 子集：

```
<type>(<scope>): <subject>
```

- `type` 只能取：`feat` `fix` `docs` `test` `refactor` `perf` `build` `ci` `chore`。
- `scope`：脚本所在域目录名或脚本名关键词（如 `sync-labels`、`lib`、`ci`）；可省略。
- `subject`：≤ 50 字符，祈使句，结尾不加句号；中英文均可，**同一 PR 内保持一种语言**。
- 正文（可选）：说明"为什么"，每行 ≤ 72 字符；破坏性变更用 `BREAKING CHANGE:` 段说明。
- 一个提交只做一件事：格式化/重命名必须与逻辑改动分开提交。

示例：

```
feat(sync-labels): 支持 --dry-run 预演远端差异

fix(gen-report): 修正 jq 在空数组时的退出码

docs: 补充 README 脚本索引表
```

## 7. 分支与 PR

### 7.1 分支

- `main` 为唯一长期分支，**受保护、禁止直接 push**。
- 分支名：`<type>/<scope>-<短描述>`，kebab-case，≤ 40 字符，与将要提交的 type 一致：
  `feat/sync-labels-dry-run`、`fix/gen-report-empty-array`、`docs/conventions`。
- 长期分支只保留 `main`；合并后删除源分支。
- 自动化/agent 生成的分支（如 `trae/agent-*`）同样受上述规则约束，且不得绕过 PR 直接合入 `main`。

### 7.2 PR 要求

标题与提交信息同格式（squash 合并后作为最终提交标题）。描述必须包含四段：

```markdown
## 变更点
- 新增 scripts/gh-sync/sync-labels.sh

## 影响范围
- 新增脚本，不影响既有脚本；README 索引表已更新

## 如何验证
    make check
    scripts/gh-sync/sync-labels.sh --help
    scripts/gh-sync/sync-labels.sh --dry-run owner/repo

## 风险与回滚
- 只读 + --dry-run 默认安全；回滚：revert 本 PR
```

- 合入门槛：`make check` 通过 + **至少 1 名 reviewer 批准** + 无未解决讨论。
- 合并方式：**Squash merge**，删除源分支；不做 merge commit、不做 rebase-and-merge。
- 小步快跑：单个 PR 建议 ≤ 400 行 diff，超了先拆。
- PR 模板落地时放在 `.github/pull_request_template.md`，内容即上面四段。

## 8. 约定自身的落地与演进

- 本约定落库于 `docs/conventions.md`，同 PR 内一并提交：`Makefile`、`tests/smoke-help.sh`、`.gitignore`、`.github/pull_request_template.md`、`requirements-dev.txt`。
- `.gitignore` 起始内容：`.venv/`、`__pycache__/`、`*.pyc`、`.env`、`*.log`、`out/`、`.DS_Store`、`.idea/`、`.vscode/`。
- 规则变更走 `docs:` 或 `chore:` PR，并在描述里写清"改了什么、为什么现在改"。
- 只有连续两次因同一问题被 review 拦下时，才新增成为规则——避免规则先于问题生长。
