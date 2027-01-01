# Feature status

## Completed (tested in CI / pytest; not yet tried on a real phone by the team)
- Auth code (needs Supabase), onboarding, multiple farms, manual tasks, Tamil/English
- Expenses, harvest, sales, profit and loss, pending payments, cost per kg
- Account export and deletion, row level security
- Official logo and app icon, glass navigation, animated sky/field/soil (code-drawn), off switch

## Completed, untested against the live service
- Weather (Open-Meteo). Tests use a mock; no live call has been verified.

## Blocked
- Cloud login and sync: needs a Supabase project and a deployed API
- AI Farm Manager: needs an LLM API key and verified knowledge documents
- Crop recommendation: needs verified regional crop data (TNAU / ICAR) and permission to use it
- Market prices: needs an AGMARKNET / data.gov.in key and licence check

## Pending (Phase 1)
Crop cycles and growth timeline, smart calendar, voice diary, offline sync in cloud mode,
in-app feedback, notifications, reports (PDF/CSV), charts beyond category bars, dark mode,
font size setting, AI and Market tabs in the navigation bar, extra onboarding fields
(experience, ownership, irrigation method, challenges, budget).

## Phase 2 / 3
Not started.

## Known limitations
- The scene is drawn in code, not photographic video. It changes with time of day, not weather.
- The logo file has a white background; a transparent version would look better.
- Weather needs the place name in English.
- **Open-Meteo's free API is for non-commercial use only.** Buy a plan or change provider before
  any commercial launch.
- Phone-only data is not moved to the cloud later. CI APKs use a debug key.
- Tamil text has not been reviewed by farmers.
