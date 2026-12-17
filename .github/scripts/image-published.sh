#!/usr/bin/env bash
# Exit 0 when <image>:<tag> (the exact tag) can be pulled anonymously from
# cgx.jfrog.io/coralogix-docker-images, the public registry for the supervised images.
# Usage: image-published.sh <image-name> <tag>
set -euo pipefail

image="$1"
tag="$2"
token=$(curl -fsS "https://cgx.jfrog.io/artifactory/api/docker/coralogix-docker-images/v2/token?service=cgx.jfrog.io&scope=repository:${image}:pull" |
  sed -E 's/.*"token" *: *"([^"]+)".*/\1/')

code=$(curl -sS -o /dev/null -w '%{http_code}' -I -H "Authorization: Bearer $token" \
  -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json' \
  "https://cgx.jfrog.io/v2/coralogix-docker-images/${image}/manifests/${tag}")
[ "$code" = 200 ]
