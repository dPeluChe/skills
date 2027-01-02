`project-review` lists the public functions of a Convex backend one by one (session, role and owner of the row), says which Convex commands never run against production, how to check telemetry without sending an event, and when to use `repokit gate --all`.

`deps-review` also reads the advisories that a package publishes in its own repository, which an audit may not have yet, for the direct runtime dependencies and the ones pinned by `overrides`.
