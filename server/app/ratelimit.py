"""Xabar tekshiruvi uchun xotiradagi limitlar."""
import threading
import time
from collections import deque

from .config import limit

DAY = 86400


class RateLimiter:
    def __init__(self):
        self.per_ip: dict[str, deque] = {}
        self.total: deque = deque()
        self.lock = threading.Lock()

    def allow(self, ip: str, now: float | None = None) -> bool:
        now = time.time() if now is None else now
        with self.lock:
            while self.total and now - self.total[0] >= DAY:
                self.total.popleft()
            if len(self.per_ip) > 5000:  # xotira cheksiz o'smasin
                self.per_ip = {k: v for k, v in self.per_ip.items() if v and now - v[-1] < DAY}
            hits = self.per_ip.setdefault(ip, deque())
            while hits and now - hits[0] >= DAY:
                hits.popleft()
            recent = sum(1 for t in hits if now - t < 600)
            if (recent >= limit("REKS_LIMIT_IP_10MIN", 5)
                    or len(hits) >= limit("REKS_LIMIT_IP_DAY", 30)
                    or len(self.total) >= limit("REKS_LIMIT_TOTAL_DAY", 300)):
                return False
            hits.append(now)
            self.total.append(now)
            return True
