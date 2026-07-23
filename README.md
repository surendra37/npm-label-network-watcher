# Docker NPM Label Network Watcher

An automated, event-driven network attacher for **Nginx Proxy Manager** (or any proxy container).

It monitors Docker container lifecycle events to dynamically connect your proxy container to application networks when labeled containers start up—and cleanly detaches the proxy when containers are removed, preventing dangling network endpoints.

## Key Features

* **Automated Network Binding:** Listens for container `start` events with a specific label (e.g., `npm.connect=true`) and connects your target proxy container to their networks automatically.
* **Smart Teardown (`destroy` only):** Disconnects your proxy **only when containers are destroyed** (`docker rm` / `docker compose down`). Simple container stops (`docker stop`) or restarts will keep the network intact.
* **No "Active Endpoints" Errors:** Prevents `docker compose down` from failing due to your proxy remaining attached to temporary app networks.
* **Lightweight & Dependable:** Built on official `alpine:latest` and the native Docker CLI—no third-party dependencies or abandoned libraries.