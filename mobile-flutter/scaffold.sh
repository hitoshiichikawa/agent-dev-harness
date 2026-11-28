#!/bin/sh
# Assemble the same starter for developers and the clean-project CI check.
set -eu
if [ "$#" -ne 1 ]; then
  echo "usage: $0 NEW_PROJECT_DIRECTORY" >&2
  exit 2
fi
pattern=$(CDPATH='' cd "$(dirname "$0")" && pwd)
project=$1
# A previously created project may contain user files with the same names.
mkdir "$project"
cd "$project"
flutter create --no-pub --empty --project-name my_app --org com.example --platforms ios,android .
cp -R "$pattern"/template/* .
cat "$pattern/template/.gitignore" >> .gitignore
cp "$pattern/CLAUDE.md" .
cp -R "$pattern/.claude" .
cp -R "$pattern/../common/.claude/hooks" .claude/hooks/common
cp "$pattern/../common/CLAUDE.md" .claude/CLAUDE.common.md
mkdir -p openapi
cp "$pattern/../web/template/openapi/openapi.yaml" openapi/
git init -q
make setup
