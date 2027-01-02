# VALANJI (வளஞ்சி)

Farm companion for Indian farmers, starting with Tamil Nadu. Team project of VIDHAI-STARTUP.

    mobile/          Flutter app (Tamil + English)
    backend/         FastAPI
    database/        PostgreSQL migrations
    infrastructure/  Dockerfile
    docs/            architecture, status, security

## Get the APK
Every push runs CI (Actions tab). Download the `valanji-apk` artifact from a green run.
With no variables set the app runs in **phone-only mode**: real saving on the device, no login.

## Cloud setup
1. Create a Supabase project. Enable Email (and Google) sign-in.
2. Authentication -> URL configuration: add `com.valanji.app://login-callback`.
3. Deploy `infrastructure/Dockerfile` on an HTTPS host with
   `DATABASE_URL` (the Supabase *session pooler* connection string), `SUPABASE_URL`,
   `SUPABASE_SERVICE_ROLE_KEY`, and `SUPABASE_JWT_SECRET` if the project uses HS256.
4. GitHub -> Settings -> Secrets and variables -> Actions -> **Variables**:
   `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_URL`. Re-run CI.

## Local development
    cp .env.example .env
    docker compose up --build          # API docs: http://localhost:8000/docs

    cd backend && pip install -r requirements-dev.txt
    TEST_DATABASE_URL=postgresql://... pytest   # use a disposable database

    cd mobile
    flutter create . --platforms=android --project-name valanji --org com.valanji
    flutter pub get && flutter test && flutter run

For a manual Android build also apply the manifest edits shown in `.github/workflows/ci.yml`.

## AI assistant
Qwen3-14B-AWQ on Modal, answering signed-in users only. Setup: `ai/README.md`.
