#!/usr/bin/env bash

set -eu -o pipefail

if [ ! -f "template_config.yml" ]
then
  echo "No template_config.yml detected."
  exit 1
fi

PLUGIN_NAME="$(python ../plugin_template/scripts/get_template_config_value.py plugin_name)"

../plugin_template/plugin-template --github "$PLUGIN_NAME"

if [[ $(git status --porcelain) ]]; then
  git add -A
  git commit -m "Update CI files"
else
  echo "No updates needed"
fi

# Check that the pulpcore lower bound is set to a supported branch.
if [[ "$PLUGIN_NAME" != "pulpcore" ]]; then
  python ../plugin_template/scripts/update_core_lowerbound.py
  if [[ $(git status --porcelain) ]]; then
    git add -A
    git commit -m "Bump pulpcore lowerbounds to supported branch"
  fi
fi
