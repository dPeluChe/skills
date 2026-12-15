# Ports, Docker resources and processes (CS-16 to CS-18)

## Contents

- Port blocks
- Compose
- Outside compose
- Cleanup
- Processes

## Port blocks

The finding is a tool's default port, or no port set (which falls back to the default). A
project already on non-default ports keeps them, inside the scheme or not: do not ask to move
them. New projects, and any port leaving a default, get one block of 100 ports from 7100 up,
recorded in a single registry the owner keeps (a table: block, project, services). Inside the
block:

| Offset | Service |
|---|---|
| +00 | web / frontend dev server |
| +01 | API / backend |
| +02 | worker or second app |
| +10 to +19 | databases and caches published to the host (Postgres, Redis...) |
| +20 and up | anything else the project needs |

Example, project on block 7300: web 7300, API 7301, Postgres 7310, Redis 7311.

Why not the defaults: two projects on 3000 or 5432 cannot run side by side, and the second one
to start either fails or, worse, connects to the other project's database.

How to set them, by stack:
- Vite: `server.port` and `strictPort: true` in `vite.config`, so it fails instead of drifting
  to the next free port.
- Next: `next dev -p 7300` in the `dev` script.
- Astro: `server.port` in `astro.config`.
- Compose: `ports: ["7310:5432"]`: the host side moves to the block, the container keeps its
  default.
- `.env.example` carries the URLs with the block's ports, so a fresh clone works.

Finding the block: the repo's CLAUDE.md names it (`ports_block: 7300` in the preship config
block) or the registry lists it. Only a repo with a default port to move needs one: propose the
next free block; assigning it is the owner's call, with the registry updated in the same
change.

## Compose

```yaml
name: orders            # the project, so `docker compose ls` and volumes say whose they are
services:
  db:
    image: postgres:17
    ports: ["7310:5432"]
    labels:
      project: orders
    volumes: ["pgdata:/var/lib/postgresql/data"]
volumes:
  pgdata:
    labels:
      project: orders
```

- `name:` fixes the compose project name; without it the folder name is used and two clones
  called `app` collide. Compose prefixes named volumes and networks with it (`orders_pgdata`).
- An anonymous volume (`- /var/lib/postgresql/data` with no name) gets a hash for a name and
  is left behind with no owner on every `up` that recreates the container.
- Labels let a person or a cleanup script select exactly one project's resources.
- Stopping: `docker compose stop` keeps volumes and restarts fast; `down -v` deletes data and is
  never part of a routine script.

## Outside compose

```sh
docker build -t orders/api:dev --label project=orders .
docker run -d --name orders-api --label project=orders -p 7301:8000 orders/api:dev
docker volume create --label project=orders orders-cache
docker network create --label project=orders orders-net
```

A one-shot `docker run --rm` needs no name: the container is gone when the command ends.

## Cleanup

Remove only what the project created, selected by its label or name:

```sh
docker compose down                                    # this project's containers and network
docker image prune -a --filter label=project=orders    # its images, nothing else
docker volume prune -a --filter label=project=orders   # its volumes, when the data can go
```

Compose also labels what it creates with `com.docker.compose.project=<name>`, which works as a
filter for a project that set `name:`. `volume prune` skips named volumes unless `-a`.

Findings: `docker system prune`, `docker volume prune` or `docker image prune -a` without the
project filter, `docker rm -f $(docker ps -aq)`, `docker rmi $(docker images -q)`. Each one
reaches resources other projects and people created on the same machine. A resource with no
name or label whose owner is unknown is listed for its owner to decide, never removed.

## Processes

The start target records the PID; the stop target kills that PID and nothing else.

```make
run: ## start the server, recording its PID
	@echo $$$$ > .run.pid; exec cargo run
stop: ## stop the server this repo started, then the containers
	-@if [ -f .run.pid ]; then kill $$(cat .run.pid) 2>/dev/null; rm -f .run.pid; fi
	docker compose stop
```

`.run.pid` goes in `.gitignore`. `exec` makes the recorded shell PID become the server's PID.

Findings: `lsof -ti :PORT | xargs kill`, `kill $(lsof ...)`, `pkill -f`, `killall`, `fuser -k`
in any script or Makefile. Each one can kill a process another session or person started on
the same port or with a similar name.
