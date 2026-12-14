#!/usr/bin/env bash
set -euo pipefail

# Riverpod 2 and Isar Community require incompatible analyzer versions.
# Generate the standalone database models in a separate Dart package.
cd "$(dirname "$0")/.."
models=lib/src/data/models
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/$models"
cp "$models"/*_model.dart "$tmp/$models/"
version=$(awk '$1 == "isar_community:" {print $2}' pubspec.yaml)
cat > "$tmp/pubspec.yaml" <<YAML
name: pennypilot
environment:
  sdk: ^3.9.0
dependencies:
  isar_community: $version
dev_dependencies:
  build_runner: ^2.10.0
  isar_community_generator: $version
YAML
(cd "$tmp" && dart pub get && dart run build_runner build)
cp "$tmp/$models"/*.g.dart "$models/"
