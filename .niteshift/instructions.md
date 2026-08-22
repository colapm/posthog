# Working on PostHog in a Niteshift sandbox

## The dev stack belongs to `ns`

`ns services` owns four services: `stack` (the Docker infrastructure and the two Caddy front
doors), `backend` (Django), `frontend` (the Vite dev server), and `worker` (Celery). The app is
at <http://localhost:8010>, and the seeded account is `test@posthog.com` / `12345678`.

Do not start the dev stack the way the handbook describes. `hogli start`, `hogli up`, and
`bin/start` drive phrocs, a terminal UI that needs a TTY this sandbox does not have, and they
would launch a second copy of everything `ns` already supervises. `hogli` is still the right tool
for everything else it does, tests included. Reach for `ns services restart <name>` and
`ns services logs <name>` rather than `docker compose` for the same reason.

## Event capture and ingestion do not run

Postgres, ClickHouse, Kafka, Redis, object storage, feature flags, and personhog are all up, so
reading and writing through the app works. What is missing is the path that turns an incoming
event into a row: the capture services and the Node ingestion consumers. `/e/` and `/i/...`
answer 502, and the app's own self-capture reports that in the browser console. Treat those
console errors as expected.

So an event sent from a browser or an SDK will not turn up in the UI. Work that depends on newly
ingested events needs another route to the data: the demo project seeded during setup already
carries a month of events, and writing rows into ClickHouse directly is usually faster than
bringing ingestion up.

## Verification

Exercise every user-visible change in the running app before calling it done, and read the
service log when a change does not show up. Tests, typechecks, and lint do not stand in for that.

Attach screenshots of changed screens to the pull request.
