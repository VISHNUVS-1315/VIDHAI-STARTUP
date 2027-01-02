# VALANJI AI setup (all in the browser)

1. **Supabase** (login + database): create a project. Authentication -> URL
   configuration: add `com.valanji.app://login-callback`.
2. **Modal** (modal.com): create an account. Under Secrets create one named
   `valanji` with `DATABASE_URL` (Supabase *session pooler* string),
   `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and `SUPABASE_JWT_SECRET` only
   if the project signs with HS256. Under Settings -> API tokens create a token.
   Set a spending limit under billing.
3. **GitHub** -> Settings -> Secrets and variables -> Actions -> *Secrets*:
   `MODAL_TOKEN_ID`, `MODAL_TOKEN_SECRET`. Then Actions -> Deploy AI -> re-run.
   The log prints the API address (`...modal.run`).
4. Same page, *Variables*: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_URL` (that
   address). Actions -> CI -> re-run, then install the new APK and sign up.

Never commit or share any of these keys.

The first question after a quiet spell waits for the GPU to start (a few
minutes, longest the very first time). Each farmer may send 20 messages in 10
minutes and 100 a day. Add verified notes in `knowledge/`.
