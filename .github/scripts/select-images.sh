#!/usr/bin/env bash

set -euo pipefail

ensure_commit() {
  local sha=$1
  local repository=$2

  if ! git cat-file -e "$sha^{commit}" 2> /dev/null; then
    git fetch --no-tags "https://github.com/$repository.git" "$sha"
  fi
}

resolve_range() {
  base_sha=$PUSH_BEFORE_SHA
  head_sha=$PUSH_HEAD_SHA

  if [ "$EVENT_NAME" = pull_request ]; then
    base_sha=$PR_BASE_SHA
    head_sha=$PR_HEAD_SHA
    if [ "$EVENT_ACTION" = synchronize ]; then
      response=$(curl --silent --fail \
        "https://api.github.com/repos/$BASE_REPOSITORY/actions/workflows/build.yml/runs?event=pull_request&status=success&per_page=100" || true)
      if [ -z "$response" ]; then
        response='{}'
      fi
      previous_sha=$(jq -r --arg number "$PR_NUMBER" '
        [.workflow_runs[]?
          | select(any(.pull_requests[]?; .number == ($number | tonumber)))
          | .head_sha][0] // empty
      ' <<< "$response")

      if [[ "$previous_sha" =~ ^[0-9a-f]{40}$ ]]; then
        base_sha=$previous_sha
      fi
    fi

    ensure_commit "$base_sha" "$BASE_REPOSITORY"
  fi
}

read_changed_files() {
  if [[ "$base_sha" =~ ^0+$ ]]; then
    git ls-tree -r --name-only "$head_sha"
  else
    ensure_commit "$head_sha" "$HEAD_REPOSITORY"
    git diff --name-only "$base_sha" "$head_sha"
  fi
}

select_names() {
  local build_all=false
  local name
  local path

  selected_names=()
  while IFS= read -r path; do
    case "$path" in
      .github/workflows/build.yml)
        build_all=true
        ;;
      images/*/*)
        name=${path#images/}
        selected_names+=("${name%%/*}")
        ;;
    esac
  done <<< "$changed_files"

  if [ "$build_all" = true ]; then
    selected_names=()
    for dockerfile in images/*/Dockerfile; do
      [ -f "$dockerfile" ] || continue
      name=${dockerfile#images/}
      selected_names+=("${name%/Dockerfile}")
    done
  fi

  names=$(printf '%s\n' "${selected_names[@]}" | sed '/^$/d' | sort -u)
}

write_matrix() {
  local include='[]'
  local name
  local dockerfile
  local version

  while IFS= read -r name; do
    [ -n "$name" ] || continue
    dockerfile="images/$name/Dockerfile"
    [ -f "$dockerfile" ] || continue
    version=$(sed -n 's/^ARG IMAGE_VERSION=//p' "$dockerfile" | head -n 1)
    if [ -z "$version" ]; then
      echo "ARG IMAGE_VERSION not found in $dockerfile" >&2
      exit 1
    fi
    include=$(jq -c --arg name "$name" --arg context "images/$name" --arg version "$version" \
      '. + [{name: $name, context: $context, version: $version}]' <<< "$include")
  done <<< "$names"

  if [ "$include" = '[]' ]; then
    echo 'has-images=false' >> "$GITHUB_OUTPUT"
    include='[{"skip":true}]'
  else
    echo 'has-images=true' >> "$GITHUB_OUTPUT"
  fi
  echo "matrix={\"include\":$include}" >> "$GITHUB_OUTPUT"
}

resolve_range
changed_files=$(read_changed_files)
select_names
write_matrix
