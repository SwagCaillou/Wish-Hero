#!/bin/bash
# Runs a command. When it fails, its error lines are shown on the run's summary
# page, so nobody has to dig through the whole log.
log="$(mktemp)"
"$@" 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
if [ "$status" -ne 0 ]; then
  grep -E "error:|ERROR:|Error Domain|SCRIPT ERROR|FAIL:|requires|not found|denied|expired|agreement" "$log" | sort -u | tail -n 8 | while IFS= read -r line; do
    echo "::error::${line:0:700}"
  done
fi
exit "$status"
