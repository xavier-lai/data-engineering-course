"""Read `gcloud run services list --format=json` on stdin, print "<name> <region>" for every
service except the names given as arguments (services managed by Terraform)."""

import json
import sys

keep = set(sys.argv[1:])

for service in json.load(sys.stdin):
    meta = service["metadata"]
    region = meta.get("labels", {}).get("cloud.googleapis.com/location")
    if region is None:
        print(f"skipped {meta['name']}: unknown region", file=sys.stderr)
        continue
    if meta["name"] not in keep:
        print(meta["name"], region)
