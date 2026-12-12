#!/usr/bin/env python3
"""Application Health Checker.

Checks one or more URLs and reports each as UP or DOWN based on the HTTP status code.
UP   = response received with status 200-399 (or a code listed via --ok-codes)
DOWN = 4xx/5xx status, timeout, DNS failure, connection refused, TLS error, etc.

Usage:
    ./app_health_checker.py https://example.com http://localhost:8080
    ./app_health_checker.py https://wisecow.local --insecure --interval 10 --count 3
Exit code: 0 if every URL is UP, 1 if any is DOWN.
"""
import argparse
import logging
import ssl
import sys
import time
import urllib.error
import urllib.request


def check(url, timeout, ok_codes, ctx):
    start = time.monotonic()
    try:
        # Don't follow redirects so a 301/302 is judged on its own status code
        class NoRedirect(urllib.request.HTTPRedirectHandler):
            def redirect_request(self, *a, **k):
                return None

        opener = urllib.request.build_opener(NoRedirect, urllib.request.HTTPSHandler(context=ctx))
        with opener.open(urllib.request.Request(url, headers={"User-Agent": "health-checker/1.0"}), timeout=timeout) as r:
            code = r.status
    except urllib.error.HTTPError as e:      # server answered with 3xx/4xx/5xx
        code = e.code
    except Exception as e:                   # unreachable, timeout, DNS, TLS...
        return "DOWN", None, time.monotonic() - start, f"{type(e).__name__}: {getattr(e, 'reason', e)}"
    elapsed = time.monotonic() - start
    up = code in ok_codes if ok_codes else 200 <= code < 400
    return ("UP" if up else "DOWN"), code, elapsed, ""


def main():
    ap = argparse.ArgumentParser(description="HTTP application uptime checker")
    ap.add_argument("urls", nargs="+")
    ap.add_argument("--timeout", type=float, default=5, help="seconds (default 5)")
    ap.add_argument("--interval", type=float, default=0, help="seconds between rounds")
    ap.add_argument("--count", type=int, default=1, help="number of rounds (default 1)")
    ap.add_argument("--ok-codes", type=int, nargs="*", help="status codes treated as UP")
    ap.add_argument("--insecure", action="store_true", help="skip TLS verification (self-signed certs)")
    ap.add_argument("--log", help="also append results to this file")
    a = ap.parse_args()

    handlers = [logging.StreamHandler()]
    if a.log:
        handlers.append(logging.FileHandler(a.log))
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s", handlers=handlers)

    ctx = ssl.create_default_context()
    if a.insecure:
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE

    any_down = False
    for i in range(a.count):
        for url in a.urls:
            status, code, secs, err = check(url, a.timeout, a.ok_codes, ctx)
            any_down |= status == "DOWN"
            detail = f"HTTP {code}" if code else err
            logging.info("%-4s %s (%s, %.0f ms)", status, url, detail, secs * 1000)
        if i < a.count - 1:
            time.sleep(a.interval)
    sys.exit(1 if any_down else 0)


if __name__ == "__main__":
    main()
