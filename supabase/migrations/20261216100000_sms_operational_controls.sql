-- SMS operational controls: privacy-preserving budgets, delivery counters and audited emergency suspension.
CREATE TABLE identity.auth_sms_operational_state (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  suspended boolean NOT NULL DEFAULT false,
  suspension_reason text,
  provider_name text,
  provider_configured boolean,
  provider_availability text NOT NULL DEFAULT 'unknown' CHECK (provider_availability IN ('unknown','available','unavailable')),
  provider_observed_at timestamptz,
  provider_refresh_started_at timestamptz,
  provider_balance numeric(12,4),
  balance_currency text,
  balance_checked_at timestamptz,
  daily_request_limit integer NOT NULL DEFAULT 100 CHECK (daily_request_limit BETWEEN 1 AND 10000),
  updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CONSTRAINT sms_balance_nonnegative CHECK (provider_balance IS NULL OR provider_balance >= 0)
);
INSERT INTO identity.auth_sms_operational_state(singleton) VALUES (true) ON CONFLICT DO NOTHING;
ALTER TABLE identity.auth_sms_operational_state ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_operational_state FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE identity.auth_sms_request_limits (
  subject_hash text NOT NULL,
  subject_kind text NOT NULL CHECK (subject_kind IN ('phone','account','ip','global')),
  window_start timestamptz NOT NULL,
  request_count integer NOT NULL CHECK (request_count > 0),
  PRIMARY KEY(subject_hash, subject_kind, window_start)
);
ALTER TABLE identity.auth_sms_request_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_request_limits FROM PUBLIC, anon, authenticated, service_role;
CREATE INDEX auth_sms_request_limits_window_idx ON identity.auth_sms_request_limits(window_start);

CREATE TABLE identity.auth_sms_phone_cooldowns (
  phone_hash text PRIMARY KEY CHECK (phone_hash ~ '^[a-f0-9]{64}$'),
  last_requested_at timestamptz NOT NULL
);
ALTER TABLE identity.auth_sms_phone_cooldowns ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_phone_cooldowns FROM PUBLIC, anon, authenticated, service_role;
CREATE INDEX auth_sms_phone_cooldowns_last_requested_idx ON identity.auth_sms_phone_cooldowns(last_requested_at);

CREATE TABLE identity.auth_sms_admin_audit (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_user_id uuid NOT NULL DEFAULT auth.uid(),
  action text NOT NULL CHECK (action IN ('suspend','resume','provider_status','usage_limits')),
  reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 3 AND 500),
  created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE identity.auth_sms_admin_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_admin_audit FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_sms_operational_status() RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v identity.auth_sms_operational_state%ROWTYPE;
BEGIN
 IF NOT identity.has_permission('settings.write') THEN RAISE EXCEPTION 'permission denied' USING ERRCODE='42501'; END IF;
 SELECT * INTO v FROM identity.auth_sms_operational_state WHERE singleton;
 RETURN jsonb_build_object(
   'sms_controls_version',1,
   'suspended',v.suspended,
   'selected_provider',coalesce(v.provider_name,'unknown'),
   'configured',v.provider_configured,
   'provider_availability',v.provider_availability,
   'provider_observed_at',v.provider_observed_at,
   'operating_mode',CASE WHEN v.suspended THEN 'suspended' WHEN v.provider_configured AND v.provider_availability='available' THEN 'configured_available' WHEN v.provider_configured THEN 'configured_not_live_verified' ELSE 'unconfigured' END,
   'balance',v.provider_balance,
   'balance_currency',v.balance_currency,
   'balance_checked_at',v.balance_checked_at,
   -- Keep outcome counts separate: provider acceptance is not carrier delivery.
   'delivery_counts',(SELECT coalesce(jsonb_object_agg(state,attempt_count),'{}'::jsonb) FROM (SELECT state,count(*) AS attempt_count FROM identity.auth_sms_delivery_attempts WHERE state <> 'reserved' GROUP BY state) counts),
   'active_submissions',(SELECT count(*) FROM identity.auth_sms_delivery_attempts WHERE state='submitting'),
   'usage_limits',jsonb_build_object('daily_request_limit',v.daily_request_limit,'daily_attempts',coalesce((SELECT request_count FROM identity.auth_sms_request_limits WHERE subject_kind='global' AND subject_hash=repeat('0',64) AND window_start=date_trunc('day',clock_timestamp() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC'),0),'phone_per_hour',5,'account_per_hour',8,'ip_per_hour',30,'phone_resend_cooldown_seconds',30),
   'recent_audit',(SELECT coalesce(jsonb_agg(jsonb_build_object('action',action,'reason',reason,'created_at',created_at) ORDER BY created_at DESC),'[]'::jsonb) FROM (SELECT action,reason,created_at FROM identity.auth_sms_admin_audit ORDER BY created_at DESC LIMIT 20) audit),
   'providers',jsonb_build_array(jsonb_build_object(
     'name',coalesce(v.provider_name,'unknown'),
     'configured',v.provider_configured,
     'availability',v.provider_availability,
     'balance_availability',CASE
       WHEN v.provider_balance IS NOT NULL THEN 'available'
       WHEN v.provider_name='taqnyat' AND v.provider_configured IS TRUE AND v.provider_availability='unknown' THEN 'unknown'
       ELSE 'unavailable'
     END,
     'balance_status',CASE
       WHEN v.provider_balance IS NOT NULL THEN v.provider_balance::text||' '||coalesce(v.balance_currency,'')
       WHEN v.provider_name='taqnyat' AND v.provider_configured IS TRUE AND v.provider_availability='unknown' THEN 'unknown'
       ELSE 'unavailable'
     END,
     'balance_checked_at',v.balance_checked_at
   ))
 );
END; $fn$;
ALTER FUNCTION public.admin_sms_operational_status() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.admin_sms_operational_status() FROM PUBLIC,anon,service_role;
GRANT EXECUTE ON FUNCTION public.admin_sms_operational_status() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_sms_suspension(p_suspended boolean,p_reason text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
 IF NOT identity.has_permission('settings.write') THEN RAISE EXCEPTION 'permission denied' USING ERRCODE='42501'; END IF;
 IF p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 3 AND 500 THEN RAISE EXCEPTION 'invalid reason' USING ERRCODE='22023'; END IF;
 UPDATE identity.auth_sms_operational_state SET suspended=p_suspended,suspension_reason=left(btrim(p_reason),500),updated_at=clock_timestamp() WHERE singleton;
 INSERT INTO identity.auth_sms_admin_audit(action,reason) VALUES (CASE WHEN p_suspended THEN 'suspend' ELSE 'resume' END,left(btrim(p_reason),500));
END; $fn$;
ALTER FUNCTION public.admin_set_sms_suspension(boolean,text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.admin_set_sms_suspension(boolean,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_sms_suspension(boolean,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_sms_daily_request_limit(p_limit integer,p_reason text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
 IF NOT identity.has_permission('settings.write') THEN RAISE EXCEPTION 'permission denied' USING ERRCODE='42501'; END IF;
 IF p_limit NOT BETWEEN 1 AND 10000 OR p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 3 AND 500 THEN RAISE EXCEPTION 'invalid limit or reason' USING ERRCODE='22023'; END IF;
 UPDATE identity.auth_sms_operational_state SET daily_request_limit=p_limit,updated_at=clock_timestamp() WHERE singleton;
 INSERT INTO identity.auth_sms_admin_audit(action,reason) VALUES ('usage_limits',left(btrim(p_reason),500));
END; $fn$;
ALTER FUNCTION public.admin_set_sms_daily_request_limit(integer,text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.admin_set_sms_daily_request_limit(integer,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_sms_daily_request_limit(integer,text) TO authenticated;

-- Provider checks are explicit Admin actions, permission-checked and throttled
-- before any provider API is called. The Edge handler writes its result only
-- after it has authenticated this same staff request.
CREATE OR REPLACE FUNCTION public.admin_begin_sms_provider_status_refresh()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_last timestamptz;
BEGIN
 IF NOT identity.has_permission('settings.write') THEN RAISE EXCEPTION 'permission denied' USING ERRCODE='42501'; END IF;
 SELECT provider_refresh_started_at INTO v_last FROM identity.auth_sms_operational_state WHERE singleton FOR UPDATE;
 IF v_last IS NOT NULL AND v_last>clock_timestamp()-interval '30 seconds' THEN RAISE EXCEPTION 'provider status refresh rate limited' USING ERRCODE='55006'; END IF;
 UPDATE identity.auth_sms_operational_state SET provider_refresh_started_at=clock_timestamp(),updated_at=clock_timestamp() WHERE singleton;
 INSERT INTO identity.auth_sms_admin_audit(action,reason) VALUES('provider_status','Admin requested provider status refresh');
END; $fn$;
ALTER FUNCTION public.admin_begin_sms_provider_status_refresh() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.admin_begin_sms_provider_status_refresh() FROM PUBLIC,anon,service_role;
GRANT EXECUTE ON FUNCTION public.admin_begin_sms_provider_status_refresh() TO authenticated;

CREATE OR REPLACE FUNCTION public.service_finish_sms_provider_status_refresh(
 p_actor_id uuid,p_provider_name text,p_configured boolean,p_availability text,
 p_balance numeric DEFAULT NULL,p_currency text DEFAULT NULL
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_now timestamptz:=clock_timestamp();
BEGIN
 IF current_setting('request.jwt.claim.role',true) IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'service role required' USING ERRCODE='42501'; END IF;
 IF p_actor_id IS NULL OR p_provider_name IS NULL OR p_provider_name NOT IN ('infobip','4jawaly','taqnyat','unknown') OR p_configured IS NULL OR p_availability IS NULL OR p_availability NOT IN ('unknown','available','unavailable') OR (p_balance IS NOT NULL AND p_balance<0) OR (p_balance IS NOT NULL AND (p_currency IS NULL OR p_currency !~ '^[A-Z]{3}$')) OR (p_balance IS NULL AND p_currency IS NOT NULL) THEN RAISE EXCEPTION 'invalid provider observation' USING ERRCODE='22023'; END IF;
 UPDATE identity.auth_sms_operational_state
 SET provider_name=p_provider_name,
     provider_configured=p_configured,
     provider_availability=p_availability,
     provider_observed_at=v_now,
     provider_balance=p_balance,
     balance_currency=CASE WHEN p_balance IS NULL THEN NULL ELSE p_currency END,
     balance_checked_at=CASE
       WHEN p_balance IS NOT NULL THEN v_now
       WHEN p_provider_name='taqnyat' AND p_configured IS TRUE AND p_availability<>'unknown' THEN v_now
       ELSE NULL
     END,
     updated_at=v_now
 WHERE singleton;
 IF NOT FOUND THEN RAISE EXCEPTION 'SMS operational state unavailable' USING ERRCODE='55000'; END IF;
 IF NOT EXISTS(SELECT 1 FROM identity.auth_sms_admin_audit WHERE actor_user_id=p_actor_id AND action='provider_status' AND created_at>(v_now-interval '2 minutes')) THEN RAISE EXCEPTION 'provider refresh was not authorized and audited' USING ERRCODE='42501'; END IF;
END; $fn$;
ALTER FUNCTION public.service_finish_sms_provider_status_refresh(uuid,text,boolean,text,numeric,text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.service_finish_sms_provider_status_refresh(uuid,text,boolean,text,numeric,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.service_finish_sms_provider_status_refresh(uuid,text,boolean,text,numeric,text) TO service_role;

-- Explicit attempt state avoids conflating provider submission with carrier delivery.
CREATE TABLE identity.auth_sms_delivery_attempts (
 webhook_id text PRIMARY KEY REFERENCES identity.auth_sms_hook_delivery_claims(webhook_id),
 state text NOT NULL CHECK(state IN ('reserved','submitting','submitted','delivered','failed','rejected','uncertain')),
 reserved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 updated_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE identity.auth_sms_delivery_attempts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_delivery_attempts FROM PUBLIC,anon,authenticated,service_role;
ALTER TABLE identity.auth_sms_hook_delivery_claims ADD COLUMN outcome text;
ALTER TABLE identity.auth_sms_hook_delivery_claims ADD CONSTRAINT sms_hook_outcome_valid
 CHECK (outcome IS NULL OR outcome IN ('submitted','delivered','failed','rejected','uncertain'));

CREATE OR REPLACE FUNCTION public.reserve_auth_sms_delivery(
 p_webhook_id text,p_phone_hash text,p_account_hash text,p_ip_hash text DEFAULT NULL,
 p_provider_name text DEFAULT NULL,p_provider_configured boolean DEFAULT NULL
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_now timestamptz:=clock_timestamp(); v_n integer; v_last timestamptz; v_daily_limit integer; v_existing_outcome text;
BEGIN
 IF current_setting('request.jwt.claim.role',true) IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'service role required' USING ERRCODE='42501'; END IF;
 IF p_phone_hash !~ '^[a-f0-9]{64}$' OR p_account_hash !~ '^[a-f0-9]{64}$' OR (p_ip_hash IS NOT NULL AND p_ip_hash !~ '^[a-f0-9]{64}$') THEN RAISE EXCEPTION 'invalid budget key' USING ERRCODE='22023'; END IF;
 -- Serialize reservations with the emergency switch and with each other.
 PERFORM 1 FROM identity.auth_sms_operational_state WHERE singleton AND NOT suspended FOR UPDATE;
 IF NOT FOUND THEN RETURN 'suspended'; END IF;
 DELETE FROM identity.auth_sms_request_limits WHERE window_start < date_trunc('hour',v_now)-interval '1 day';
 DELETE FROM identity.auth_sms_phone_cooldowns WHERE last_requested_at < v_now-interval '1 day';
 IF NOT public.claim_auth_sms_hook_delivery(p_webhook_id) THEN
  SELECT outcome INTO v_existing_outcome FROM identity.auth_sms_hook_delivery_claims WHERE webhook_id=p_webhook_id;
  IF v_existing_outcome='rejected' THEN RETURN 'duplicate_rejected'; END IF;
  IF v_existing_outcome IN ('submitted','delivered') THEN RETURN 'duplicate_submitted'; END IF;
  -- In-flight, failed, uncertain and legacy claim rows never become resendable.
  RETURN 'duplicate_uncertain';
 END IF;
 IF p_provider_name IS NOT NULL AND p_provider_name NOT IN ('infobip','4jawaly','taqnyat','unknown') THEN RAISE EXCEPTION 'invalid provider' USING ERRCODE='22023'; END IF;
 INSERT INTO identity.auth_sms_delivery_attempts(webhook_id,state) VALUES(p_webhook_id,'reserved');
 IF p_provider_name IS NOT NULL THEN
  UPDATE identity.auth_sms_operational_state SET provider_name=p_provider_name,provider_configured=p_provider_configured,provider_observed_at=v_now,updated_at=v_now WHERE singleton;
 END IF;
 INSERT INTO identity.auth_sms_phone_cooldowns(phone_hash,last_requested_at) VALUES(p_phone_hash,v_now)
 ON CONFLICT(phone_hash) DO UPDATE SET last_requested_at=EXCLUDED.last_requested_at
 WHERE identity.auth_sms_phone_cooldowns.last_requested_at<=v_now-interval '30 seconds'
 RETURNING last_requested_at INTO v_last;
 IF NOT FOUND THEN
  UPDATE identity.auth_sms_delivery_attempts SET state='rejected',updated_at=v_now WHERE webhook_id=p_webhook_id;
  UPDATE identity.auth_sms_hook_delivery_claims SET outcome='rejected' WHERE webhook_id=p_webhook_id;
  RETURN 'limited';
 END IF;
 INSERT INTO identity.auth_sms_request_limits VALUES(p_phone_hash,'phone',date_trunc('hour',v_now),1) ON CONFLICT(subject_hash,subject_kind,window_start) DO UPDATE SET request_count=identity.auth_sms_request_limits.request_count+1 RETURNING request_count INTO v_n;
 IF v_n>5 THEN
  UPDATE identity.auth_sms_delivery_attempts SET state='rejected',updated_at=v_now WHERE webhook_id=p_webhook_id;
  UPDATE identity.auth_sms_hook_delivery_claims SET outcome='rejected' WHERE webhook_id=p_webhook_id;
  RETURN 'limited';
 END IF;
 INSERT INTO identity.auth_sms_request_limits VALUES(p_account_hash,'account',date_trunc('hour',v_now),1) ON CONFLICT(subject_hash,subject_kind,window_start) DO UPDATE SET request_count=identity.auth_sms_request_limits.request_count+1 RETURNING request_count INTO v_n;
 IF v_n>8 THEN
  UPDATE identity.auth_sms_delivery_attempts SET state='rejected',updated_at=v_now WHERE webhook_id=p_webhook_id;
  UPDATE identity.auth_sms_hook_delivery_claims SET outcome='rejected' WHERE webhook_id=p_webhook_id;
  RETURN 'limited';
 END IF;
 IF p_ip_hash IS NOT NULL THEN
  INSERT INTO identity.auth_sms_request_limits VALUES(p_ip_hash,'ip',date_trunc('hour',v_now),1) ON CONFLICT(subject_hash,subject_kind,window_start) DO UPDATE SET request_count=identity.auth_sms_request_limits.request_count+1 RETURNING request_count INTO v_n;
  IF v_n>30 THEN
   UPDATE identity.auth_sms_delivery_attempts SET state='rejected',updated_at=v_now WHERE webhook_id=p_webhook_id;
   UPDATE identity.auth_sms_hook_delivery_claims SET outcome='rejected' WHERE webhook_id=p_webhook_id;
   RETURN 'limited';
  END IF;
 END IF;
 SELECT daily_request_limit INTO v_daily_limit FROM identity.auth_sms_operational_state WHERE singleton;
 INSERT INTO identity.auth_sms_request_limits VALUES(repeat('0',64),'global',date_trunc('day',v_now AT TIME ZONE 'UTC') AT TIME ZONE 'UTC',1)
 ON CONFLICT(subject_hash,subject_kind,window_start) DO UPDATE SET request_count=identity.auth_sms_request_limits.request_count+1 RETURNING request_count INTO v_n;
 IF v_n>v_daily_limit THEN
  UPDATE identity.auth_sms_delivery_attempts SET state='rejected',updated_at=v_now WHERE webhook_id=p_webhook_id;
  UPDATE identity.auth_sms_hook_delivery_claims SET outcome='rejected' WHERE webhook_id=p_webhook_id;
  RETURN 'limited';
 END IF;
 UPDATE identity.auth_sms_operational_state SET provider_name=coalesce(provider_name,'unknown'), updated_at=v_now WHERE singleton;
 RETURN 'reserved';
END; $fn$;
ALTER FUNCTION public.reserve_auth_sms_delivery(text,text,text,text,text,boolean) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.reserve_auth_sms_delivery(text,text,text,text,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_auth_sms_delivery(text,text,text,text,text,boolean) TO service_role;

-- Recheck the emergency switch at the final database boundary before provider
-- submission. This linearizes Admin suspension against submission authorization
-- and exposes already-authorized in-flight sends in operational status.
CREATE OR REPLACE FUNCTION public.begin_auth_sms_delivery(p_webhook_id text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
 IF current_setting('request.jwt.claim.role',true) IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'service role required' USING ERRCODE='42501'; END IF;
 IF p_webhook_id IS NULL OR p_webhook_id !~ '^[A-Za-z0-9._-]{8,128}$' THEN RAISE EXCEPTION 'invalid webhook id' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM identity.auth_sms_operational_state WHERE singleton AND NOT suspended FOR UPDATE;
 IF NOT FOUND THEN RETURN 'suspended'; END IF;
 UPDATE identity.auth_sms_delivery_attempts SET state='submitting',updated_at=clock_timestamp()
  WHERE webhook_id=p_webhook_id AND state='reserved';
 IF NOT FOUND THEN RETURN 'not_reserved'; END IF;
 RETURN 'authorized';
END; $fn$;
ALTER FUNCTION public.begin_auth_sms_delivery(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.begin_auth_sms_delivery(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.begin_auth_sms_delivery(text) TO service_role;

CREATE OR REPLACE FUNCTION public.finish_auth_sms_delivery(p_webhook_id text,p_state text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
 IF current_setting('request.jwt.claim.role',true) IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'service role required' USING ERRCODE='42501'; END IF;
 IF p_state NOT IN ('submitted','delivered','failed','rejected','uncertain') THEN RAISE EXCEPTION 'invalid state' USING ERRCODE='22023'; END IF;
 UPDATE identity.auth_sms_delivery_attempts SET state=p_state,updated_at=clock_timestamp() WHERE webhook_id=p_webhook_id AND state IN ('reserved','submitting');
 IF NOT FOUND THEN RAISE EXCEPTION 'attempt not reservable' USING ERRCODE='22023'; END IF;
 UPDATE identity.auth_sms_hook_delivery_claims SET outcome=p_state WHERE webhook_id=p_webhook_id;
 UPDATE identity.auth_sms_operational_state SET updated_at=clock_timestamp() WHERE singleton;
END; $fn$;
ALTER FUNCTION public.finish_auth_sms_delivery(text,text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.finish_auth_sms_delivery(text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.finish_auth_sms_delivery(text,text) TO service_role;
