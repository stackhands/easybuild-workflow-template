#!/usr/bin/env bash
# elan reads formal/lean-toolchain when lean runs in formal/.
set -euo pipefail
cd "$(dirname "$0")"
version="$(lean --version)"
printf '%s\n' "$version"
case "$version" in
  *"version 4.34.1,"*) ;;
  *) echo "lean --version did not report Lean version 4.34.1" >&2; exit 1 ;;
esac
lean_ok() {
  lean "$1"
}
lean_broken() {
  local out status
  set +e
  out="$(lean "$1" 2>&1)"
  status=$?
  set -e
  printf '%s\n' "$out"
  if [ "$status" -eq 0 ]; then
    echo "broken Lean file $1 was accepted" >&2
    return 1
  fi
  case "$out" in
    *"is false"*) ;;
    *) echo "broken Lean file $1 did not report is false" >&2; return 1 ;;
  esac
}
lean_ok StackSelect.lean
lean_broken broken/TargetParent.lean
lean_broken broken/TargetTrim.lean
lean_broken broken/TargetWhitespace.lean
lean_broken broken/Threads.lean
lean_broken broken/SmokeCommand.lean
lean_broken broken/Sources.lean
lean_broken broken/LockWait.lean
lean_broken broken/SmokeChoice.lean
lean_broken broken/Targets.lean
lean_broken broken/NeedsKept.lean
lean_broken broken/Order.lean
lean_broken broken/Modules.lean
lean_broken broken/Identity.lean
cd ..
jar="${TLA2TOOLS:-tla2tools.jar}"
mkdir -p .formal-tlc
tlc_ok() {
  local out status
  set +e
  out="$(java -cp "$jar" tlc2.TLC -workers 1 -nowarning -noGenerateSpecTE -metadir ".formal-tlc/$2" -config "formal/$1" "formal/WorkflowSteps.tla" 2>&1)"
  status=$?
  set -e
  printf '%s\n' "$out"
  if [ "$status" -ne 0 ]; then
    echo "Temporal Logic of Actions check $1 failed" >&2
    return 1
  fi
  case "$out" in
    *"Model checking completed. No error has been found."*) ;;
    *) echo "Temporal Logic of Actions check $1 did not finish" >&2; return 1 ;;
  esac
}
tlc_broken() {
  local out status
  set +e
  out="$(java -cp "$jar" tlc2.TLC -workers 1 -nowarning -noGenerateSpecTE -metadir ".formal-tlc/$3" -config "formal/$1" "formal/WorkflowSteps.tla" 2>&1)"
  status=$?
  set -e
  printf '%s\n' "$out"
  if [ "$status" -eq 0 ]; then
    echo "broken Temporal Logic of Actions config $1 was accepted" >&2
    return 1
  fi
  case "$out" in
    *"Invariant $2 is violated."*) ;;
    *) echo "broken Temporal Logic of Actions config $1 did not report Invariant $2 is violated." >&2; return 1 ;;
  esac
}
tlc_ok WorkflowSteps.cfg WorkflowSteps
tlc_broken WorkflowSteps-broken-tools.cfg ToolsFirst WorkflowSteps-broken-tools
tlc_broken WorkflowSteps-broken-smoke.cfg SmokeAfterInstall WorkflowSteps-broken-smoke
tlc_broken WorkflowSteps-broken-export.cfg ExportAfterSmoke WorkflowSteps-broken-export
tlc_broken WorkflowSteps-broken-ledger.cfg LedgerAfterExport WorkflowSteps-broken-ledger
tlc_broken WorkflowSteps-broken-publish.cfg PublishAfterSmoke WorkflowSteps-broken-publish
tlc_broken WorkflowSteps-broken-needs.cfg NeedsFirst WorkflowSteps-broken-needs
tlc_broken WorkflowSteps-broken-serial.cfg OneInstall WorkflowSteps-broken-serial
tlc_broken WorkflowSteps-broken-stacksmoke.cfg StackSmokeAfterInstall WorkflowSteps-broken-stacksmoke
