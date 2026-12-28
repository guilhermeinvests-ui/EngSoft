#!/bin/sh
# Launcher for this Play Framework 1.4.5 application.
#
# The original `play` command is a Python 2 script. Python 2 is no longer
# available in current base images, so this script reproduces exactly the
# java command that script builds (framework/pym/play/application.py,
# PlayApplication.java_cmd) and invokes the Play server directly:
#
#   java -javaagent:<play>/framework/play-1.4.5.jar [jvm args] \
#        -classpath conf:<play>/framework/play-1.4.5.jar:<module libs>:<play>/framework/lib/* \
#        -Dapplication.path=<app> -Dplay.id=<id> play.server.Server --http.port=<port>
#
# Usage:
#   scripts/play.sh run        # prod mode (framework id "prod"), port $HTTP_PORT (default 9000)
#   scripts/play.sh dev        # dev mode (no framework id), JPDA on $JPDA_PORT (default 8000)
#   scripts/play.sh test       # framework id "test": boot and serve /@tests in the browser
#   scripts/play.sh auto-test  # framework id "test": boot, run all tests headlessly, exit with result
#
# Environment:
#   PLAY_HOME           Play 1.4.5 installation (default /opt/play-1.4.5)
#   JAVA_HOME           JDK 8 home (default: java from PATH)
#   HTTP_PORT           HTTP port (default 9000)
#   APPLICATION_SECRET  Play application.secret (a local-dev default is used if unset)
set -eu

APP_HOME=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PLAY_HOME=${PLAY_HOME:-/opt/play-1.4.5}
HTTP_PORT=${HTTP_PORT:-9000}
JPDA_PORT=${JPDA_PORT:-8000}
export APPLICATION_SECRET=${APPLICATION_SECRET:-engsoft-local-dev-secret-change-me}

if [ -n "${JAVA_HOME:-}" ]; then
    JAVA="$JAVA_HOME/bin/java"
else
    JAVA=java
fi

PLAY_JAR="$PLAY_HOME/framework/play-1.4.5.jar"
if [ ! -f "$PLAY_JAR" ]; then
    echo "Play 1.4.5 not found at $PLAY_HOME (set PLAY_HOME)" >&2
    exit 1
fi

# Classpath, same order as PlayApplication.getClasspath():
# conf, play jar, app lib jars, module lib jars, framework lib jars.
build_classpath() {
    cp="$APP_HOME/conf:$PLAY_JAR"
    if [ -d "$APP_HOME/lib" ]; then
        for jar in "$APP_HOME"/lib/*.jar; do
            [ -f "$jar" ] && cp="$cp:$jar"
        done
    fi
    # $1 = space-separated module names whose lib jars go on the classpath
    for module in $1; do
        for jar in "$PLAY_HOME/modules/$module"/lib/*.jar; do
            [ -f "$jar" ] && cp="$cp:$jar"
        done
    done
    for jar in "$PLAY_HOME"/framework/lib/*.jar; do
        cp="$cp:$jar"
    done
    printf '%s' "$cp"
}

# $1 = framework id, $2 = modules, remaining args = extra JVM args
server_cmd() {
    id=$1
    modules=$2
    shift 2
    exec "$JAVA" -javaagent:"$PLAY_JAR" "$@" -noverify -Dfile.encoding=utf-8 \
        -classpath "$(build_classpath "$modules")" \
        -Dapplication.path="$APP_HOME" -Dplay.id="$id" \
        play.server.Server --http.port="$HTTP_PORT"
}

command=${1:-run}
case "$command" in
    run)
        # %prod.application.mode=prod in conf/application.conf
        exec "$JAVA" -javaagent:"$PLAY_JAR" -server -noverify -Dfile.encoding=utf-8 \
            -classpath "$(build_classpath '')" \
            -Dapplication.path="$APP_HOME" -Dplay.id=prod \
            play.server.Server --http.port="$HTTP_PORT"
        ;;
    dev)
        exec "$JAVA" -javaagent:"$PLAY_JAR" -noverify -Dfile.encoding=utf-8 \
            -Xdebug -Xrunjdwp:transport=dt_socket,address="$JPDA_PORT",server=y,suspend=n \
            -Dplay.debug=yes \
            -classpath "$(build_classpath 'docviewer')" \
            -Dapplication.path="$APP_HOME" -Dplay.id= \
            play.server.Server --http.port="$HTTP_PORT"
        ;;
    test)
        server_cmd test 'docviewer testrunner' \
            -Xdebug -Xrunjdwp:transport=dt_socket,address="$JPDA_PORT",server=y,suspend=n \
            -Dplay.debug=yes
        ;;
    auto-test)
        # Equivalent of `play auto-test` for the Java tests: clean tmp, boot
        # in test mode, then drive the testrunner module over HTTP with curl
        # (the same endpoints FirePhoque uses: /@tests.list, /@tests/init,
        # /@tests/<Test>.class, /@tests/end). Selenium .test.html tests are
        # reported as skipped: they need the old HtmlUnit/FirePhoque runner,
        # and their home-page assertion is covered by ApplicationTest.
        cd "$APP_HOME"
        rm -rf tmp test-result
        mkdir -p logs
        server_cmd test 'docviewer testrunner' \
            -Xdebug -Xrunjdwp:transport=dt_socket,address="$JPDA_PORT",server=y,suspend=n \
            -Dplay.debug=yes > logs/system.out 2>&1 &
        server_pid=$!
        trap 'kill "$server_pid" 2>/dev/null || true' EXIT INT TERM

        waited=0
        until grep -q 'Server is up and running' logs/system.out 2>/dev/null; do
            if ! kill -0 "$server_pid" 2>/dev/null; then
                echo "Application failed to start:" >&2
                cat logs/system.out >&2
                exit 1
            fi
            waited=$((waited + 1))
            if [ "$waited" -gt 120 ]; then
                echo "Timed out waiting for the application to start:" >&2
                cat logs/system.out >&2
                exit 1
            fi
            sleep 1
        done
        cat logs/system.out

        base="http://127.0.0.1:$HTTP_PORT"
        # First request starts (and compiles) the application.
        tests_list=$(curl -fs --noproxy '*' "$base/@tests.list")
        curl -fs --noproxy '*' "$base/@tests/init" > /dev/null

        passed=0
        failed=0
        skipped=0
        # /@tests.list: "---", test-result dir, selenium path, then one test per line
        for test in $(printf '%s\n' "$tests_list" | tail -n +4); do
            case "$test" in
                *.class)
                    curl -fs --noproxy '*' "$base/@tests/$test" > /dev/null || true
                    if [ -f "test-result/$test.passed.html" ]; then
                        echo "~ $test PASSED"
                        passed=$((passed + 1))
                    else
                        echo "~ $test FAILED (see test-result/$test.failed.html)" >&2
                        failed=$((failed + 1))
                    fi
                    ;;
                *)
                    echo "~ $test SKIPPED (selenium)"
                    skipped=$((skipped + 1))
                    ;;
            esac
        done

        if [ "$failed" -eq 0 ] && [ "$passed" -gt 0 ]; then
            result=passed
        else
            result=failed
        fi
        curl -fs --noproxy '*' "$base/@tests/end?result=$result" > /dev/null || true
        echo "~ Tests: $passed passed, $failed failed, $skipped skipped"

        kill "$server_pid" 2>/dev/null || true
        trap - EXIT INT TERM

        if [ "$result" = passed ]; then
            echo "All tests passed"
            exit 0
        fi
        echo "Some tests have failed. See test-result/ for results" >&2
        exit 1
        ;;
    *)
        echo "Usage: $0 [run|dev|test|auto-test]" >&2
        exit 2
        ;;
esac
