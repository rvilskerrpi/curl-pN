#!/usr/bin/env bash
# Run curl in parallel over a list of URLs and print timing data as CSV.
# Requires curl 7.75 or later (for %{exitcode}).
set -euo pipefail

usage() {
    echo "Usage:   $0 <file-with-urls> <num-of-parallel-curls>"
    echo "Example: $0 URLs_PerLine_List.dat 100 > results.csv"
    echo "Optional environment: CONNECT_TIMEOUT (default 5), MAX_TIME (default 30), in seconds"
}

die() { echo "Error: $*" >&2; exit 2; }

if [[ $# -ne 2 ]]; then
    usage >&2
    exit 2
fi

url_file=$1
parallel=$2

[[ -f $url_file && -r $url_file ]] || die "cannot read URL file: $url_file"
[[ $parallel =~ ^[1-9][0-9]*$ ]] || die "parallel count must be a positive integer: $parallel"

fields=(http_code exitcode size_request size_upload size_download
        time_namelookup time_connect time_appconnect time_pretransfer
        time_redirect time_starttransfer time_total)

# Build the header and the curl format from one list so they cannot drift apart.
header='' format=''
for f in "${fields[@]}"; do
    header+="$f,"
    format+="%{$f},"
done
echo "${header}url"

# Strip CRs and surrounding spaces, skip blank lines and # comments, escape
# double quotes, then pass each line to curl as exactly one URL.
# xargs exits 123 if any curl failed; see the exitcode column for which.
sed -e 's/\r$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
    -e '/^$/d' -e '/^#/d' -e 's/"/%22/g' "$url_file" |
    tr '\n' '\0' |
    xargs -0 -n 1 -P "$parallel" \
        curl --silent --globoff --output /dev/null \
             --connect-timeout "${CONNECT_TIMEOUT:-5}" \
             --max-time "${MAX_TIME:-30}" \
             --write-out "${format}\"%{url}\"\n" \
             --url
