#!/usr/bin/env bash
# Reviews the entries that a proposal brings, and says what a person should look at. Names of files come from strangers,
# so they are only ever passed on as arguments.
set -euo pipefail

belay="$(cd .. && pwd)/belay/bin/belay"
summary="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
base="${BASE:-$(git rev-parse HEAD^)}"
failed=0
entries=()

while IFS= read -r -d '' file; do
  if [[ "$file" =~ ^plugins/[a-z0-9-]+/[0-9][0-9A-Za-z.-]*\.yml$ ]]; then
    entries+=("$file")
  else
    printf -- '- A person has to look at this one, it is not an entry: %q\n' "$file" >>"$summary"
  fi
done < <(git diff -z --name-only --diff-filter=AMR "$base"...HEAD)

# What was published stays as it is.
while IFS= read -r -d '' file; do
  printf -- '- **Refused:** %q was published already. A new version is a new file.\n' "$file" >>"$summary"
  failed=1
done < <(git diff -z --name-only --diff-filter=MDR "$base"...HEAD -- plugins)

for entry in "${entries[@]}"; do
  owner="$(sed -nE 's#^source: https://github\.com/([A-Za-z0-9-]+)/.*#\1#p' "$entry")"
  if [[ -n "${AUTHOR:-}" && "${owner,,}" != "${AUTHOR,,}" ]]; then
    printf -- '- The files of %q do not come from a repository of the one who proposes it. Ask why.\n' "$entry" >>"$summary"
  fi
  if grep -qE '^review:' "$entry"; then
    printf -- '- %q says itself how it was reviewed. Only the keepers write that line.\n' "$entry" >>"$summary"
  fi
  "$belay" registry review . "$entry" --markdown >>"$summary" || failed=1
done

[[ ${#entries[@]} -gt 0 ]] || echo "No entry in this change." >>"$summary"
exit "$failed"
