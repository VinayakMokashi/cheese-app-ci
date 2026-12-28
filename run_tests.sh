#!/usr/bin/env bash
# README Part 3 in one command, everything in Docker as in CI:
#   1. build the image;
#   2. run the unit and integration tests, then measure coverage over both;
#   3. start the API server and run the system tests against it, then stop the server.
# Run it from any bash, Git Bash on Windows included:   bash run_tests.sh
# Exit code 0 means every test passed. System tests that were skipped (no server reachable) count as a failure.
set -u
export MSYS_NO_PATHCONV=1   # Git Bash on Windows would otherwise rewrite paths in docker commands
cd "$(dirname "$0")" || exit 1
IMAGE=cheese-app-api:local
failed=0

step() {  # print a command, run it, and remember a failure
    echo
    echo "\$ $*"
    "$@" || { echo "[failed, exit code $?]"; failed=1; }
}
stop_server() { docker rm -f api-server >/dev/null 2>&1 || true; }
trap stop_server EXIT

step docker build -t "$IMAGE" .
step docker run --rm "$IMAGE" pytest tests/unit/ tests/integration/ -v
# The README measures tests/unit/ alone (14%): those never call the endpoints in service.py.
step docker run --rm "$IMAGE" pytest tests/unit/ tests/integration/ -q --cov=api --cov-report=term

stop_server
step docker run -d --name api-server -p 9000:9000 -e DEV=1 "$IMAGE"
for _ in $(seq 1 30); do
    curl -fsS http://localhost:9000/health >/dev/null 2>&1 && break
    sleep 1
done
if curl -fsS http://localhost:9000/health >/dev/null 2>&1; then
    echo
    echo "\$ docker run --rm --network host $IMAGE pytest tests/system/ -v"
    out="$(docker run --rm --network host "$IMAGE" pytest tests/system/ -v 2>&1)"
    code=$?
    echo "$out"
    if [ "$code" -ne 0 ]; then
        echo "[failed, exit code $code]"
        failed=1
    elif echo "$out" | grep -q " skipped"; then
        echo "[failed: system tests were skipped, so the test container could not reach the server at localhost:9000]"
        failed=1
    fi
else
    echo "[failed: the API server did not answer on http://localhost:9000/health; its log:]"
    docker logs api-server 2>&1 | tail -20
    failed=1
fi

echo
if [ "$failed" -eq 0 ]; then echo "All tests passed."; else echo "Some steps failed: see above."; fi
exit "$failed"
