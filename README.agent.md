# Agent Environment Setup Guide

This project was bootstrapped with [agent-dev-environment](https://github.com/charojo/agent-dev-environment).

---

## ✅ Already Done

The project scaffold includes:
- `.venv/` - Python virtual environment
- `.agent/workflows/` - AI assistant workflows
- `pyproject.toml` - Python project configuration

---

## ⚡ Next Step: Customize Your Setup

```bash
./agent_env/bin/configure.py --interactive
```

This wizard lets you:
- Enable **Python** with pytest, ruff (linting), coverage
- Enable **TypeScript/Web** with npm, Vite, Playwright
- Enable **Documentation** with Doxygen, TypeDoc, Pandoc

**CLI alternatives:**
```bash
./agent_env/bin/configure.py --enable-lang python
./agent_env/bin/configure.py --enable-feature web
./agent_env/bin/configure.py --enable-feature docs
```

---

## Development Workflow

```bash
# Validate code quality
./agent_env/bin/validate.sh

# Full validation with tests
./agent_env/bin/validate.sh --full

# Sync environment after config changes
./agent_env/bin/ADE_ensure_env.sh
```

---

## Keeping agent_env Updated

```bash
cd agent_env && git pull origin main && cd ..
git add agent_env && git commit -m "update: agent_env"
```

---

## After Cloning This Repo

```bash
git submodule update --init --recursive
./agent_env/bin/ADE_ensure_env.sh
```
