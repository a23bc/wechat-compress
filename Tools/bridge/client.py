#!/usr/bin/env python3
"""Windows-side client for the WeChatCompress wireless debug bridge.

The app runs an in-device HTTP bridge on the LAN; this client connects over the
same WiFi. Manual IP for MVP (mDNS auto-discovery is a later enhancement).

Examples:
  python client.py status --host 192.168.1.20 --token changeme-token
  python client.py scan   --host 192.168.1.20 --token changeme-token
  python client.py file   --host 192.168.1.20 --token changeme-token --path /var/mobile/... --head 16
  python client.py log    --host 192.168.1.20 --token changeme-token --tail 50
"""
import argparse
import json
import os
import sys

try:
    import requests
except ImportError:
    print("need requests: pip install requests", file=sys.stderr)
    sys.exit(1)


def base_url(args):
    host = args.host or os.environ.get("BRIDGE_HOST")
    port = args.port or int(os.environ.get("BRIDGE_PORT", "45678"))
    if not host:
        print("need --host (phone IP on the same LAN) or BRIDGE_HOST env", file=sys.stderr)
        sys.exit(1)
    return "http://" + str(host) + ":" + str(port)


def headers(args):
    token = args.token or os.environ.get("BRIDGE_TOKEN", "")
    return {"X-Bridge-Token": token}


def main():
    p = argparse.ArgumentParser(description="WeChatCompress wireless bridge client")
    p.add_argument("cmd", choices=["status", "scan", "file", "log", "compress"])
    p.add_argument("--host")
    p.add_argument("--port", type=int)
    p.add_argument("--token")
    p.add_argument("--path", default="")
    p.add_argument("--head", type=int, default=0)
    p.add_argument("--tail", type=int, default=50)
    a = p.parse_args()

    url = base_url(a) + "/" + a.cmd
    params = {}
    if a.cmd == "scan" and a.path:
        params["path"] = a.path
    if a.cmd == "file":
        params["path"] = a.path
        if a.head:
            params["head"] = a.head
    if a.cmd == "log":
        params["tail"] = a.tail

    r = requests.get(url, params=params, headers=headers(a), timeout=10)
    try:
        print(json.dumps(r.json(), ensure_ascii=False, indent=2))
    except Exception:
        print(r.text)


if __name__ == "__main__":
    main()
