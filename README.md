# Cheese App - CI Tutorial

> Based on the AC215 (Harvard) Lecture 9 CI tutorial ([dlops-io/cheese-app-ci-cd](https://github.com/dlops-io/cheese-app-ci-cd)). Added here: [fixes so the course's CI passes and uploads its coverage report, line endings that work in a Windows clone, and Part 3 in one command](#changes-in-this-version), [running notes](#running-notes) and [findings](#findings).

[![CI Pipeline](https://github.com/VinayakMokashi/cheese-app-ci/actions/workflows/ci.yml/badge.svg)](https://github.com/VinayakMokashi/cheese-app-ci/actions/workflows/ci.yml)

In this tutorial we will setup Continuous Integration (CI) for a containerized Python API application. We'll learn how to automate code quality checks, testing, and build pipelines.

## Prerequisites
* Have Docker installed
* Python 3.9+ installed locally
* Git installed
* GitHub account

## Tutorial: Adding CI to the Cheese App

This tutorial demonstrates how to add automation to a Python FastAPI application using:
* **Pre-commit hooks** for local code quality checks (linting/formatting)
* **Pytest** for automated testing (unit & integration tests)
* **GitHub Actions** for remote CI pipelines
* **Docker** for containerized development and testing

### Clone the repository
- Clone or download from your repository

### Project Structure
```
cheese-app-ci-cd/
├── .pre-commit-config.yaml          # Pre-commit hooks configuration
├── .github/
│   └── workflows/
│       └── ci.yml                   # Main CI pipeline
├── Dockerfile                       # Container definition
├── docker-shell.sh                  # Start interactive container
├── docker-entrypoint.sh             # Container entrypoint
├── pyproject.toml                   # Python dependencies
├── pytest.ini                       # Pytest configuration
├── src/
│   └── api-service/
│       └── api/
│           ├── __init__.py
│           ├── service.py           # FastAPI application
│           └── utils.py             # Utility functions (power)
└── tests/
    ├── unit/
    │   └── test_utils.py            # Unit tests for utils
    ├── integration/
    │   └── test_api.py              # Integration tests (TestClient)
    └── system/
        └── test_system_api.py       # System tests (real HTTP)
```

---

## Part 1: Understanding the Codebase

Let's start by exploring the structure and functionality of our application.

### Explore the Project Structure

The main API is in `src/api-service/api/service.py`. This file contains:
- A FastAPI application with CORS middleware
- Three endpoints: `/`, `/health`, and `/euclidean_distance/`
- Uses a utility function `power()` from `api/utils.py`

The tests are organized in three levels:
- `tests/unit/` - Test individual functions in isolation
- `tests/integration/` - Test API endpoints using FastAPI TestClient
- `tests/system/` - Test the complete running system with real HTTP requests

### Run the Application

Let's see the API in action by running it locally with Docker.

1. **Build and start the Docker container**
```bash
sh docker-shell.sh
```

This will start an interactive bash shell inside the container.

2. **Start the Development Server**

Within the container, run:
```bash
uvicorn api.service:app --host 0.0.0.0 --port 9000 --reload
```

3. **Test the API**

Open your browser to:
- `http://localhost:9000` - Welcome message
- `http://localhost:9000/health` - Health check endpoint
- `http://localhost:9000/euclidean_distance/?x=3&y=4` - Calculate Euclidean distance (returns 5.0)

Please exit and remove your container after this, before starting with the next Part.
---

## Part 2: Identifying Code Quality Issues

Before we automate quality checks, let's manually check what issues exist in our codebase.

### Run Linters to Find Issues

Let's see what formatting and style issues exist:

**Option A: Check with Docker**
```bash
# Build the image first
docker build -t cheese-app-api:local .

# Check code quality
docker run --rm cheese-app-api:local flake8 --max-line-length=120 api/

# Check formatting with diff
docker run --rm cheese-app-api:local black --check --diff api/

```

**Option B: Check Locally (if Python installed)**
```bash
pip install black flake8

# Check code quality with Flake8
flake8 src/api-service/api/

# Check formatting issues with detailed diff view
black --check --diff src/api-service/api/

```

You'll see formatting inconsistencies and style issues. This shows why automation is important!

---

## Part 3: Testing with Pytest

### Test Structure - The Testing Pyramid

**Unit Tests** (`tests/unit/test_utils.py`):
- Test utility functions in isolation
- Test the `power()` function with various inputs
- Fast execution, no dependencies
- Example: `power(2, 3)` should return `8`
- **Run inside container**

**Integration Tests** (`tests/integration/test_api.py`):
- Test API endpoints using FastAPI TestClient
- Verify routing, validation, and response serialization
- Test integration between FastAPI and business logic
- No real HTTP server needed (uses TestClient)
- Example: `GET /euclidean_distance/?x=3&y=4` should return `5.0`
- **Run inside container in CI/CD**

**System Tests** (`tests/system/test_system_api.py`):
- Test the complete running system as a black box
- Make real HTTP requests to live server at `localhost:9000`
- Test the full HTTP stack end-to-end
- Most realistic, but slowest tests
- Example: `curl http://localhost:9000/euclidean_distance/?x=3&y=4`
- **Run in CI/CD and locally using Docker with --network host**

### Run Tests

All tests run inside Docker containers to ensure consistency with the CI environment.

#### Option 1: Run Unit & Integration Tests (Recommended)

These tests don't require a running server and can be executed directly:

```bash
# Build the image first
docker build -t cheese-app-api:local .

# Run unit tests only
docker run --rm cheese-app-api:local pytest tests/unit/ -v

# Run integration tests only
docker run --rm cheese-app-api:local pytest tests/integration/ -v

# Run both unit and integration tests
docker run --rm cheese-app-api:local pytest tests/unit/ tests/integration/ -v

# Run with coverage
docker run --rm cheese-app-api:local pytest tests/unit/ --cov=api --cov-report=term
```

#### Option 2: Run System Tests

System tests require a live server because they make real HTTP requests to test the complete system end-to-end:

```bash
# Build image first
docker build -t cheese-app-api:local .

# Start the API server
docker run -d --name api-server -p 9000:9000 -e DEV=1 cheese-app-api:local

# Run system tests against the live server
docker run --rm --network host cheese-app-api:local pytest tests/system/ -v

# Clean up when done
docker stop api-server && docker rm api-server
```

**Note:** System tests will skip if the server isn't running at `http://localhost:9000`.

#### Option 3: Interactive Container Workflow

For development, you can run tests inside an interactive container:

```bash
# Start interactive container
sh docker-shell.sh
```

Within the container, run:
```bash
# Run unit tests
pytest tests/unit/ -v

# Run integration tests
pytest tests/integration/ -v

# Run both
pytest tests/unit/ tests/integration/ -v

# Run with coverage
pytest tests/unit/ --cov=api --cov-report=html
```

**Note:** For system tests in this workflow, you'll need to start the server in another terminal first (see Option 2).

---

## Part 4: Automating with Pre-commit Hooks

Pre-commit hooks run automatically before each commit to catch issues early.

### Install Pre-commit Framework

Outside the container:
```bash
pip install pre-commit
```

### Install the Hooks
```bash
# From the root directory
pre-commit install
```

This installs Git hooks that will run automatically before each commit.

### Run the Hooks

After installation, the hooks will run automatically every time you commit:
```bash
git commit -m "Your commit message"
# Pre-commit hooks will run automatically!
```

Alternatively, you can run the hooks manually without committing:
```bash
# Run on all files
pre-commit run --all-files

# Or run on staged files only
pre-commit run
```

### What Gets Checked?
- **trailing-whitespace**: Remove trailing spaces
- **end-of-file-fixer**: Ensure files end with newline
- **check-yaml**: Validate YAML syntax
- **black**: Auto-format Python code (120 char lines)
- **flake8**: Check Python code quality

---

## Part 5: GitHub Actions (Remote CI)

All CI tests run inside Docker containers using Python 3.11 (same as production), ensuring complete consistency between local development, CI, and production environments.

### CI Pipeline (`.github/workflows/ci.yml`)

The CI pipeline is defined in `.github/workflows/ci.yml` and runs automatically on every push and pull request to the `main` and `develop` branches.

#### Understanding the Pipeline Structure

The pipeline consists of **6 jobs** that run in parallel (except for dependencies):

1. **Build Job** (`build`):
   - Builds the Docker image once
   - Uses Docker Buildx for efficient caching
   - Tags the image with the Git commit SHA (`github.sha`) for uniqueness
   - Saves the image as a tar file and uploads it as an artifact
   - This ensures all other jobs use the exact same Docker image

2. **Lint and Format Job** (`lint-and-format`):
   - **Depends on**: `build` job
   - Downloads the Docker image from artifacts
   - Runs Black formatter check to ensure code formatting consistency
   - Runs Flake8 linter to check code quality and style issues
   - Uses `continue-on-error: true` for Flake8 to allow warnings without failing

3. **Unit Tests Job** (`unit-tests`):
   - **Depends on**: `build` job
   - Downloads the Docker image
   - Runs unit tests in isolation (no external dependencies)
   - Generates coverage reports (terminal, XML, and HTML formats)
   - Uploads coverage report as an artifact for later review

4. **Integration Tests Job** (`integration-tests`):
   - **Depends on**: `build` job
   - Downloads the Docker image
   - Tests API endpoints using FastAPI's TestClient
   - Verifies routing, validation, and response serialization

5. **System Tests Job** (`system-tests`):
   - **Depends on**: `build` job
   - Downloads the Docker image
   - Starts the API server in a container (`docker run -d`)
   - Waits for the server to be ready (health check with `curl`)
   - Runs system tests against the live server using `--network host`
   - Always shows server logs for debugging
   - Always stops and removes the server container (cleanup)

6. **Test Summary Job** (`test-summary`):
   - **Depends on**: All three test jobs
   - Runs even if tests fail (`if: always()`)
   - Checks the results of all test jobs
   - Prints a summary of which tests passed/failed
   - Fails the pipeline if any test job failed

#### Key CI/CD Concepts

**Artifact Sharing**: The Docker image is built once and shared across all jobs using GitHub's artifact system. This is more efficient than rebuilding the image for each job.

**Parallel Execution**: Jobs 2-5 run in parallel after the build completes, speeding up the pipeline.

**Conditional Execution**: The `if: always()` ensures cleanup steps run even if tests fail.

**Unique Image Tags**: Using `github.sha` ensures each commit gets a unique image tag, preventing conflicts.

**Network Modes**: System tests use `--network host` so the test container can access the server at `localhost:9000`.

### Push to GitHub
```bash
git add .
git commit -m "Add CI pipeline"
git push
```

### Watch GitHub Actions

1. Go to your GitHub repository
2. Click the "Actions" tab
3. See workflows running automatically
4. Green checkmark = success ✅
5. Red X = failure ❌

### CI Pipeline in Action

Here's what the pipeline looks like when running on GitHub:

![CI Pipeline Running on GitHub](assets/pipline.png)

The image shows all the jobs running in parallel after the build completes, demonstrating the efficient workflow structure.

---

## Part 6: Branch Protection (Optional)

### Configure Branch Rules

1. Go to **Settings** → **Branches** → **Add rule**
2. Branch name pattern: `main`
3. Enable:
   - ☑ Require a pull request before merging
   - ☑ Require status checks to pass before merging
   - Select: `lint-and-format`, `unit-tests`, `integration-tests`, `system-tests`
4. Save changes

### Test the Protection

```bash
# Create a new branch
git checkout -b feature/test-protection

# Make a change that breaks tests
echo "def broken(): assert False" >> tests/unit/test_utils.py

# Commit and push
git add .
git commit -m "Intentionally break tests"
git push origin feature/test-protection

# Create a pull request on GitHub
# You'll see: ❌ Tests must pass before merging!
```

---

## Part 7: Student Exercise - Add a New Endpoint with Full CI

1. **Add a new endpoint** to `src/api-service/api/service.py`:

```python
@app.get("/add/")
async def add_numbers(x: float = 0, y: float = 0):
    """Add two numbers"""
    return {"result": x + y}
```

2. **Write integration test** in `tests/integration/test_api.py`:

```python
def test_add_endpoint():
    response = client.get("/add/?x=10&y=20")
    assert response.status_code == 200
    assert response.json()["result"] == 30
```

3. **Test in Docker**:

Run tests using Docker (same format as CI pipeline):
```bash
# Build the image first
docker build -t cheese-app-api:local .

# Run all tests
docker run --rm cheese-app-api:local pytest tests/ -v

# Run specific test types
docker run --rm cheese-app-api:local pytest tests/unit/ -v
docker run --rm cheese-app-api:local pytest tests/integration/ -v
```

Check formatting and auto-format:
```bash
# Check formatting
docker run --rm cheese-app-api:local black --check --line-length 120 api/

# Auto-format code
docker run --rm -v $(pwd)/src/api-service:/app cheese-app-api:local black --line-length 120 api/
```

4. **Push to GitHub**:

```bash
git add .
git commit -m "Add addition endpoint with tests"
git push
```

5. **Watch CI pipeline run automatically**

---

## Quick Command Reference

### Docker-First Workflow (Recommended - Matches CI)
```bash
# Build Docker image
docker build -t cheese-app-api:local .

# Run tests (same commands used in CI)
docker run --rm cheese-app-api:local pytest tests/unit/ -v
docker run --rm cheese-app-api:local pytest tests/integration/ -v
docker run --rm cheese-app-api:local pytest tests/ -v

# Run system tests (requires running server)
# First, start server in one terminal:
docker run -d --name api-server -p 9000:9000 -e DEV=1 cheese-app-api:local
# Then run system tests:
docker run --rm --network host cheese-app-api:local pytest tests/system/ -v
# Stop server when done:
docker stop api-server && docker rm api-server

# Run linting (same commands used in CI)
docker run --rm cheese-app-api:local black --check --line-length 120 api/
docker run --rm cheese-app-api:local flake8 --max-line-length=120 api/

# Start development server
sh docker-shell.sh
# Inside container: uvicorn api.service:app --host 0.0.0.0 --port 9000 --reload
```

### Interactive Container Workflow
```bash
# Start interactive Docker container
sh docker-shell.sh

# Inside the container:
uvicorn api.service:app --host 0.0.0.0 --port 9000 --reload  # Start server
pytest tests/unit/ -v                                        # Run unit tests
pytest tests/integration/ -v                                 # Run integration tests
black --check api/                                           # Check formatting
black api/                                                   # Auto-format
```

### Run Locally Without Docker (Requires Python Installation)
```bash
# Code Quality Checks
python3 -m flake8 src/api-service/api/                     # Run linter
python3 -m black --check src/api-service/api/              # Check formatting
python3 -m black src/api-service/api/                      # Auto-format code

# Pre-commit Hooks
pip install pre-commit                                      # Install framework
pre-commit install                                          # Setup hooks
pre-commit run --all-files                                 # Run all checks

# Testing (requires PYTHONPATH setup)
PYTHONPATH=src/api-service pytest tests/unit/ -v          # Unit tests
PYTHONPATH=src/api-service pytest tests/integration/ -v   # Integration tests
```

---

## Troubleshooting

### Issue: Pre-commit hooks not running
```bash
pre-commit install
```

### Issue: Black formatting conflicts
```bash
# If Black and your editor disagree, trust Black:
python3 -m black src/api-service/api/

# To see what Black will change before applying:
python3 -m black --check --diff src/api-service/api/
```

### Issue: Tests fail locally
```bash
# Make sure you're in the project root
pytest tests/ -v

# Run with more verbose output:
pytest tests/ -vv --tb=long

# Run specific test file:
pytest tests/integration/test_api.py -v
```

### Issue: Docker build fails
```bash
docker build -t cheese-app-test . --no-cache
```

### Issue: Can't access API at localhost:9000
```bash
# Check if container is running
docker ps

# Check logs
docker logs <container-name>
```

### Issue: GitHub Actions failing
- Check the "Actions" tab for detailed logs
- Common issue: Missing dependencies in pyproject.toml
- Common issue: Wrong file paths in workflow
- Common issue: Black/Flake8 version mismatch between local and CI

---

## Docker Cleanup

### Make sure we do not have any running containers and clear up unused images
* Run `docker container ls`
* Stop any container that is running
* Run `docker system prune`
* Run `docker image ls`

---

## Changes in this version

Edited lines are marked `# CHANGED:`.

- **`src/api-service/api/utils.py`:** formatted by Black, as Part 4's pre-commit hook does: a space after the comma in `power(base, exponent)`, and two blank lines above `unused_function` instead of three. As downloaded, the code fails the lint job of the course's own CI (`black --check`), so a push gives a red run ([Finding 1](#findings)).
- **`run_tests.sh`** (new): Part 3 in one command, in Docker as in CI. It builds the image, runs the unit and integration tests and measures coverage over both, then starts the API server, runs the system tests against it and stops the server. It exits with 1 when any step fails, and also when the system tests were skipped because no server was reachable.
- **`.github/workflows/ci.yml`:** the step "Generate coverage report" first creates `coverage/` and makes it writable (`mkdir -p coverage && chmod a+w coverage`). Left to Docker, the folder is created for the mount as root, the image's user `app` cannot write the report into it, and the upload step finds nothing ([Finding 6](#findings)).
- **`.gitattributes`** (new): shell scripts keep LF line endings in every clone. In a Windows clone Git's default would give them CRLF, and `docker-entrypoint.sh` would fail in the container ([Finding 7](#findings)).

## Running notes

From a run on 2026-12-28 (Parts 3 and 4) and 2026-12-29 (Part 5), on Windows 11 with Docker Desktop and Git Bash.

- In Git Bash, put `MSYS_NO_PATHCONV=1` before `docker` commands that contain container paths, or Git Bash rewrites them. `run_tests.sh` sets it.
- **Part 3:** 11 unit, 10 integration and 5 system tests passed. The system tests reached the server through `--network host`, which works on Docker Desktop for Windows.
- **Part 4:** the first `pre-commit run --all-files` installed the hook environments (about 3 minutes). Every hook passed except Black, which fixed `utils.py` (this repository has the fix). After `pre-commit install`, each commit ran the hooks by itself:
  - a messy `add(a,b)` with trailing spaces was refused; the hooks fixed the file, and after `git add` the commit went in;
  - a function with an unused variable was refused by Flake8 (`F841`), which no hook can fix, until the line was deleted.
- **Part 5:** a push to `main` runs `.github/workflows/ci.yml` on GitHub Actions. The image is built once, then lint, unit, integration and system tests run as separate jobs. The badge at the top shows the latest run. Every job also warns that its actions target Node.js 20 and are run on Node.js 24 instead; the runs still pass.
- Not done here: Part 6 (branch protection, a repository setting) and Part 7 (the exercise).

## Findings

1. **The course repository fails its own CI.** Part 2 shows the formatting problems on purpose, and Part 4's hook fixes them, but the repository holds the code from before the fix. Pushed as downloaded, the lint job fails at `black --check`, while the tests pass.
2. **The README's coverage command measures only the unit tests:** `pytest tests/unit/ --cov=api` gives 14%, because the unit tests never call the endpoints in `service.py`. With the integration tests, coverage is 90% (`service.py` 94%).
3. **A green test run can hide skipped system tests.** They are skipped when no server answers at `localhost:9000`, and pytest still exits with 0. `run_tests.sh` counts that as a failure.
4. **The "messy" long line is short.** In `service.py`, the message "This is a very long line that exceeds 120 characters blah" sits on a line well under 120 characters, so Flake8 finds no long line.
5. **The dependencies are not pinned,** so each build installs the latest versions: pytest 9.2.0 and pytest-asyncio 1.5.0 in this run, with a `PytestDeprecationWarning` (`asyncio_default_fixture_loop_scope` is unset) on every run.
6. **The CI loses its coverage report inside a green run.** The step "Generate coverage report" mounts `coverage/`, which does not exist on the runner yet, so Docker creates it, owned by root. The image runs as user `app` (uid 1000), so pytest-cov stops with `PermissionError` (exit code 3) while writing the HTML report. The step has `continue-on-error: true`, so the job stays green, and the upload step only warns "No files were found with the provided path: coverage/". Created first, as here, the folder takes the report, and the run uploads it as the artifact `coverage-report-unit`.
7. **Without a `.gitattributes`, a Windows clone breaks the container.** Git for Windows' default (`core.autocrlf=true`) checks the files out with CRLF line endings. Bash in the container then stops on `docker-entrypoint.sh` (`$'\r': command not found`, then `syntax error: unexpected end of file`, exit 2), so no container of an image built from that clone runs. GitHub's Linux runners check out LF line endings, so the CI does not show it. The `.gitattributes` here keeps `*.sh` at LF.
