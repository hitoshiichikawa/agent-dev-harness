#!/bin/sh
set -eu
version=7.27.0
digest=db9c4b738727698748746144394cb7ee96512fe50166555baaeeca9311ee1dba
jar=".tooling/openapi-generator-cli-$version.jar"
mkdir -p .tooling
if [ ! -f "$jar" ]; then
  download=$(mktemp "$jar.XXXXXX")
  trap 'rm -f "$download"' EXIT
  curl -fsSL "https://repo.maven.apache.org/maven2/org/openapitools/openapi-generator-cli/$version/openapi-generator-cli-$version.jar" -o "$download"
  echo "$digest  $download" | shasum -a 256 -c -
  mv "$download" "$jar"
fi
echo "$digest  $jar" | shasum -a 256 -c -
java -jar "$jar" generate -c openapi-generator.yaml \
  --global-property apiTests=false,modelTests=false,apiDocs=false,modelDocs=false
cd lib/generated/api_client
dart pub get
dart run build_runner build
