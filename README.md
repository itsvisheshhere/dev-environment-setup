# Developer environment setup

A Bash installer for machines with APT, DNF or Homebrew. Preview a minimal setup with `./devsetup.sh --minimal --dry-run`. Remove `--dry-run` to install Git, curl and Python 3.

## Full setup

Run `./devsetup.sh --full --dry-run` to review the default plan. Running without flags performs the full installation.

- Adds Node.js, Docker and Rust via rustup. The Rust installer runs a remote script from sh.rustup.rs.
- Creates a Python environment in the current directory at `.venv` with FastAPI, Uvicorn, PyMongo and Pydantic.
- On Homebrew systems, installs and starts MongoDB Community. Linux users must provide MongoDB separately.

Linux installations use sudo and may need the distribution's Python venv package. Check individual installation messages for failures.
