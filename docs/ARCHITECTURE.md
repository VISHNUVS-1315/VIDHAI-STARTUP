# Architecture

App -> Supabase Auth (sign in) -> FastAPI (Bearer token) -> PostgreSQL.
A modular monolith. The app never touches the database directly.

- Ownership is enforced twice: every query filters by user, and each transaction runs as
  `valanji_api` with row level security.
- Ids for farms and tasks are created on the phone, so retried creates do not duplicate.
- Land area is stored in square metres and shown in the farmer's unit.
- API docs (OpenAPI) are served at `/docs`.

## Assumptions
- One farmer per account; other roles come with the admin phase.
- Without server settings the app keeps data on the phone only. That data is not moved to
  the cloud when a server is configured later.
