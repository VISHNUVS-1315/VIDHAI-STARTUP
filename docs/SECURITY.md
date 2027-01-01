# Security checklist

- [x] Tokens verified on the server (signature, expiry, audience)
- [x] Row level security plus per-user queries
- [x] Parameterised SQL, request validation
- [x] No secrets in the repository; service role key is server only
- [x] Data export and account deletion
- [ ] HTTPS (set up by the host)
- [ ] Shared rate limiting when running more than one instance
- [ ] Database backups and a restore drill (`pg_dump` / `pg_restore`, or Supabase backups)
- [ ] Dependency monitoring, audit logging (admin phase)
- [ ] Own Android signing key before any Play Store release (CI builds use a debug key)
- [ ] Privacy policy and Play data safety form
