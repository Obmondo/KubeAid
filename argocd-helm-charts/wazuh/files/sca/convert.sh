#!/bin/bash
# Converts a Wazuh 5.x SCA policy to the format the 4.x agent reads, stdin to stdout:
#
#   curl -fsSL https://raw.githubusercontent.com/wazuh/wazuh/v5.0.0/ruleset/sca/ubuntu/cis_ubuntu26-04.yml \
#     | ./convert.sh > cis_ubuntu26-04.yml
#
# 4.x calls the name of the requirements and of each check "title", wants compliance as a
# list, and does not read the mitre block. The rules themselves are the same. The output is
# plain ASCII, because the chart cuts the file into ConfigMaps at byte offsets.
set -euo pipefail

awk '
  /^[a-z]/ { section = $1 }
  /^    [a-z_]+:/ { block = $1 }
  section == "requirements:" && /^  name:/ { sub(/name:/, "title:") }
  section == "checks:" {
    if (/^    name:/) sub(/name:/, "title:")
    if (/^  - id:|^$|^  #/) block = ""
    if (block == "mitre:") next
    if (block == "compliance:" && /^      [a-z0-9_]+:/) sub(/^      /, "      - ")
  }
  # Hold comments and blank lines until the next line of content: the ones after the last check, notes
  # on checks that are not implemented, fail yamllint.
  /^  #/ || /^$/ { held = held $0 "\n"; next }
  { printf "%s", held; held = ""; print }
' | sed "s/’/'/g"
