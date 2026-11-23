#!/usr/bin/env bash
# Proves the AWS resources of this lab are gone. Run with: ./teardown-check.sh
# Needs the AWS CLI with your normal ADMIN credentials (or run it in AWS CloudShell).
set -uo pipefail
command -v aws >/dev/null || { echo "The AWS CLI is not installed. Run this in AWS CloudShell (the >_ icon in the console)." >&2; exit 1; }
ACCOUNT=$(aws sts get-caller-identity --query Account --output text 2>/dev/null) || { echo "No working AWS credentials. Use your admin profile, or AWS CloudShell." >&2; exit 1; }
H=$(bash "$(dirname "$0")/.lab/handle.sh") || exit 1
echo "Checking account $ACCOUNT, handle $H"
pass=0; failn=0
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then echo "PASS  $d"; pass=$((pass+1)); else echo "FAIL  $d"; failn=$((failn+1)); fi; }
no_user()   { ! aws iam get-user --user-name "$1" >/dev/null 2>&1; }
no_group()  { ! aws iam get-group --group-name "$1" >/dev/null 2>&1; }
no_policy() { [ -z "$(aws iam list-policies --scope Local --query "Policies[?PolicyName=='$1'].PolicyName" --output text)" ]; }
# your buckets are named <prefix><handle>-<4 digits>; a classmate's is not yours
no_my_buckets() { ! aws s3api list-buckets --query "Buckets[].Name" --output text | tr '\t' '\n' | grep -Eq "^$1$H-[0-9]{4}\$"; }
no_budget() { ! aws budgets describe-budget --account-id "$ACCOUNT" --budget-name "$1" >/dev/null 2>&1; }

check "budget clippy-monthly-$H is deleted" no_budget clippy-monthly-$H
check "policy clippy-deny-delete-$H is deleted" no_policy clippy-deny-delete-$H
check "IAM user sam-intern-$H is deleted" no_user sam-intern-$H
check "IAM group Clippy-Developers-$H is deleted" no_group Clippy-Developers-$H
check "policy ClippyDeveloperPolicy-$H is deleted" no_policy ClippyDeveloperPolicy-$H
check "no cost anomaly monitor clippy-$H-anomaly is left" bash -c "[ -z \"\$(aws ce get-anomaly-monitors --query \"AnomalyMonitors[?MonitorName=='clippy-$H-anomaly'].MonitorName\" --output text 2>/dev/null)\" ]"
check "no S3 bucket clippy-uploads-$H-NNNN or clippy-finance-$H-NNNN is left" bash -c "$(declare -f no_my_buckets); H=$H; no_my_buckets clippy-uploads- && no_my_buckets clippy-finance-"

echo
if [ "$failn" -eq 0 ]; then echo "TEARDOWN VERIFIED ($pass/$pass) in account $ACCOUNT"; else echo "NOT CLEAN: $failn leftover(s). Delete them (console or CLI) and run this again."; fi
exit "$failn"
