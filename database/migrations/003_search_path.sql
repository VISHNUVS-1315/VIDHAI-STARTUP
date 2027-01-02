-- Supabase advisor: pin the search path of the row-security helper.
alter function current_app_user() set search_path = '';
