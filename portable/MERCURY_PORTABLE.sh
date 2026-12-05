#!/bin/bash

set -euo pipefail

mkdir -p ./USER_DATA &&

./mercury/mercury --profile "${PWD}/USER_DATA"
