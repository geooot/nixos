"""Expose aggregate Jellyfin metrics without viewer or media identifiers."""

import json
import os
from collections import Counter
from pathlib import Path
from threading import Event
from urllib.request import Request, urlopen

from prometheus_client import CollectorRegistry, start_http_server
from prometheus_client.core import GaugeMetricFamily


KEY = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "api-key").read_text().strip()


def fetch(endpoint):
    request = Request(
        f"http://127.0.0.1:8096/{endpoint}",
        headers={"Authorization": f'MediaBrowser Token="{KEY}"'},
    )
    with urlopen(request, timeout=5) as response:
        return json.load(response)


class Jellyfin:
    def collect(self):
        streams = Counter()
        for session in fetch("Sessions"):
            if session.get("NowPlayingItem"):
                state = session.get("PlayState") or {}
                method = state.get("PlayMethod")
                if state.get("IsPaused"):
                    method = "Paused"
                elif method not in ("DirectPlay", "DirectStream", "Transcode"):
                    method = "Other"
                streams[method] += 1

        playback = GaugeMetricFamily("jellyfin_streams", "Current playback sessions", labels=["method"])
        for method in ("DirectPlay", "DirectStream", "Transcode", "Paused", "Other"):
            playback.add_metric([method], streams[method])
        yield playback

        counts = fetch("Items/Counts")
        library = GaugeMetricFamily("jellyfin_library_items", "Items in Jellyfin", labels=["kind"])
        for kind in ("Movie", "Series", "Episode", "Song", "Book"):
            library.add_metric([kind], counts[kind + "Count"])
        yield library


if __name__ == "__main__":
    registry = CollectorRegistry()
    registry.register(Jellyfin())
    start_http_server(9712, addr="127.0.0.1", registry=registry)
    Event().wait()
