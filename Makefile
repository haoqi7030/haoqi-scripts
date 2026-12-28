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
