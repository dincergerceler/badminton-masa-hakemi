-- ============================================================================
-- BADMİNTON MASA HAKEMİ — SUPABASE CANLI YAYIN TABLO ŞEMASI (PostgreSQL)
-- Kurulum: Supabase Dashboard > SQL Editor > New Query içine yapıştırıp çalıştırın.
-- ============================================================================

-- 1) Turnuva ve Kategori Özeti (Tek sorguda canlı pano ve son durum)
CREATE TABLE IF NOT EXISTS public.live_tournaments (
  broadcast_key         TEXT PRIMARY KEY,
  tournament_code       TEXT NOT NULL,
  tournament_name       TEXT NOT NULL,
  mode                  TEXT NOT NULL,
  mode_label            TEXT NOT NULL,
  category              TEXT NOT NULL,
  category_slug         TEXT NOT NULL,
  venue                 TEXT NOT NULL DEFAULT '',
  event_date            TEXT NOT NULL DEFAULT '',
  head_referee          TEXT NOT NULL DEFAULT '',
  organization          TEXT NOT NULL DEFAULT '',
  n_groups              INTEGER NOT NULL DEFAULT 1,
  group_size            INTEGER NOT NULL DEFAULT 4,
  is_direct_knockout    BOOLEAN NOT NULL DEFAULT FALSE,
  direct_knockout_stage TEXT NOT NULL DEFAULT '',
  total_matches         INTEGER NOT NULL DEFAULT 0,
  completed_matches     INTEGER NOT NULL DEFAULT 0,
  final_ranking         JSONB NOT NULL DEFAULT '[]'::jsonb,
  groups_snapshot       JSONB NOT NULL DEFAULT '{}'::jsonb,
  matches_snapshot      JSONB NOT NULL DEFAULT '[]'::jsonb,
  payload_hash          TEXT NOT NULL DEFAULT '',
  broadcast_secret_hash TEXT NOT NULL DEFAULT '',
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Mevcut kurulumlarda eksikse yayın gizli anahtarı hash sütununu ekle
ALTER TABLE public.live_tournaments
  ADD COLUMN IF NOT EXISTS broadcast_secret_hash TEXT NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS idx_live_tournaments_code
  ON public.live_tournaments (tournament_code, mode);

-- 2) Normalize Edilmiş Maç Skorları (Kort / Eleme / Takım alt maçları)
CREATE TABLE IF NOT EXISTS public.live_matches (
  match_id          TEXT PRIMARY KEY,
  broadcast_key     TEXT NOT NULL REFERENCES public.live_tournaments(broadcast_key) ON DELETE CASCADE,
  tournament_code   TEXT NOT NULL,
  mode              TEXT NOT NULL,
  category          TEXT NOT NULL,
  match_no          INTEGER NOT NULL,
  stage             TEXT NOT NULL,
  stage_label       TEXT NOT NULL DEFAULT '',
  group_code        TEXT NOT NULL DEFAULT '',
  side_a_code       TEXT NOT NULL DEFAULT '',
  side_a_name       TEXT NOT NULL DEFAULT '',
  side_a_club       TEXT NOT NULL DEFAULT '',
  side_b_code       TEXT NOT NULL DEFAULT '',
  side_b_name       TEXT NOT NULL DEFAULT '',
  side_b_club       TEXT NOT NULL DEFAULT '',
  sets              JSONB NOT NULL DEFAULT '[]'::jsonb,
  score_text        TEXT NOT NULL DEFAULT '',
  winner_side       TEXT,
  winner_name       TEXT,
  is_bye            BOOLEAN NOT NULL DEFAULT FALSE,
  is_walkover       BOOLEAN NOT NULL DEFAULT FALSE,
  status            TEXT NOT NULL DEFAULT 'pending',
  court             TEXT NOT NULL DEFAULT '',
  referee           TEXT NOT NULL DEFAULT '',
  start_time        TEXT NOT NULL DEFAULT '',
  end_time          TEXT NOT NULL DEFAULT '',
  team_sub_matches  JSONB,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_live_matches_lookup
  ON public.live_matches (tournament_code, mode, category, match_no);

-- 3) Normalize Edilmiş Grup Puan Tabloları
CREATE TABLE IF NOT EXISTS public.live_group_standings (
  standing_id       TEXT PRIMARY KEY,
  broadcast_key     TEXT NOT NULL REFERENCES public.live_tournaments(broadcast_key) ON DELETE CASCADE,
  tournament_code   TEXT NOT NULL,
  mode              TEXT NOT NULL,
  category          TEXT NOT NULL,
  group_code        TEXT NOT NULL,
  rank_order        INTEGER NOT NULL,
  kura              TEXT NOT NULL,
  player_name       TEXT NOT NULL,
  club_name         TEXT NOT NULL DEFAULT '',
  played            INTEGER NOT NULL DEFAULT 0,
  won               INTEGER NOT NULL DEFAULT 0,
  lost              INTEGER NOT NULL DEFAULT 0,
  set_diff          INTEGER NOT NULL DEFAULT 0,
  point_diff        INTEGER NOT NULL DEFAULT 0,
  points            INTEGER NOT NULL DEFAULT 0,
  group_done        BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_live_standings_lookup
  ON public.live_group_standings (tournament_code, mode, category, group_code, rank_order);

-- 4) Supabase Realtime Yayını (Web / Mobil seyirci ekranları için anlık akış)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_tournaments'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_tournaments;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_matches'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_matches;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_group_standings'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_group_standings;
  END IF;
END $$;

-- 5) Data API Rol İzinleri (anon & authenticated için açık GRANT)
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  public.live_tournaments,
  public.live_matches,
  public.live_group_standings
TO anon, authenticated;

-- 6) Row Level Security (RLS) Politikaları
ALTER TABLE public.live_tournaments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.live_matches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.live_group_standings ENABLE ROW LEVEL SECURITY;

-- Herkese açık okuma (Seyirci web/mobil canlı skor panosu için)
DROP POLICY IF EXISTS "live_tournaments_public_read" ON public.live_tournaments;
CREATE POLICY "live_tournaments_public_read"
  ON public.live_tournaments FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "live_matches_public_read" ON public.live_matches;
CREATE POLICY "live_matches_public_read"
  ON public.live_matches FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "live_standings_public_read" ON public.live_group_standings;
CREATE POLICY "live_standings_public_read"
  ON public.live_group_standings FOR SELECT TO anon, authenticated USING (true);

-- Masa Hakemi uygulamasından yazma (INSERT / UPDATE / DELETE)
-- Yayın Gizli Anahtarı Doğrulaması:
--   * Turnuva gizli anahtarsız yayınlandıysa (broadcast_secret_hash = '') güncelleme serbesttir.
--   * Turnuva gizli anahtarla yayınlandıysa yalnızca eşleşen `x-broadcast-secret-hash`
--     başlığını gönderen istemci güncelleme veya silme yapabilir.
DROP POLICY IF EXISTS "live_tournaments_write" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_insert" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_update" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_delete" ON public.live_tournaments;

CREATE POLICY "live_tournaments_insert"
  ON public.live_tournaments FOR INSERT TO anon, authenticated
  WITH CHECK (
    NOT EXISTS (
      SELECT 1 FROM public.live_tournaments existing
      WHERE existing.tournament_code = tournament_code
        AND existing.broadcast_secret_hash <> ''
        AND existing.broadcast_secret_hash <> coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
    )
  );

CREATE POLICY "live_tournaments_update"
  ON public.live_tournaments FOR UPDATE TO anon, authenticated
  USING (
    broadcast_secret_hash = ''
    OR broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
  )
  WITH CHECK (true);

CREATE POLICY "live_tournaments_delete"
  ON public.live_tournaments FOR DELETE TO anon, authenticated
  USING (
    broadcast_secret_hash = ''
    OR broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
  );

DROP POLICY IF EXISTS "live_matches_write" ON public.live_matches;
CREATE POLICY "live_matches_write"
  ON public.live_matches FOR ALL TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_matches.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_matches.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  );

DROP POLICY IF EXISTS "live_standings_write" ON public.live_group_standings;
CREATE POLICY "live_standings_write"
  ON public.live_group_standings FOR ALL TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_group_standings.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_group_standings.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  );

-- ============================================================================
-- 7) CİHAZLAR ARASI EŞZAMANLAMA (Telefon <-> Bilgisayar)
--    Turnuvanın tam yedeği (kategoriler, sporcular, kuralar, skorlar, hakemler)
--    burada tutulur. Hakem TC / IBAN / telefon bilgisi içerdiği için tablo
--    HERKESE KAPALIDIR: yalnızca aynı "Yayın Gizli Anahtarı" ile türetilen
--    `x-device-sync-token` başlığını gönderen cihazlar okuyup yazabilir.
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.device_sync_state (
  sync_key        TEXT PRIMARY KEY,
  tournament_code TEXT NOT NULL,
  mode            TEXT NOT NULL,
  revision        BIGINT NOT NULL DEFAULT 1,
  device_id       TEXT NOT NULL DEFAULT '',
  device_label    TEXT NOT NULL DEFAULT '',
  payload         JSONB NOT NULL DEFAULT '{}'::jsonb,
  payload_hash    TEXT NOT NULL DEFAULT '',
  sync_token      TEXT NOT NULL,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.device_sync_state TO anon, authenticated;
ALTER TABLE public.device_sync_state ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "device_sync_select" ON public.device_sync_state;
CREATE POLICY "device_sync_select"
  ON public.device_sync_state FOR SELECT TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_insert" ON public.device_sync_state;
CREATE POLICY "device_sync_insert"
  ON public.device_sync_state FOR INSERT TO anon, authenticated
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_update" ON public.device_sync_state;
CREATE POLICY "device_sync_update"
  ON public.device_sync_state FOR UPDATE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  )
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_delete" ON public.device_sync_state;
CREATE POLICY "device_sync_delete"
  ON public.device_sync_state FOR DELETE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

-- ============================================================================
-- 8) BULUT YEDEK KASASI (Tek Tıkla Yedekle / Geri Yükle - Telefon <-> Bilgisayar)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.cloud_backups (
  id              TEXT PRIMARY KEY,
  tournament_code TEXT NOT NULL,
  mode            TEXT NOT NULL,
  label           TEXT NOT NULL DEFAULT '',
  is_auto         BOOLEAN NOT NULL DEFAULT FALSE,
  device_label    TEXT NOT NULL DEFAULT '',
  payload         JSONB NOT NULL DEFAULT '{}'::jsonb,
  sync_token      TEXT NOT NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cloud_backups_lookup
  ON public.cloud_backups (tournament_code, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.cloud_backups TO anon, authenticated;
ALTER TABLE public.cloud_backups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "cloud_backups_select" ON public.cloud_backups;
CREATE POLICY "cloud_backups_select"
  ON public.cloud_backups FOR SELECT TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "cloud_backups_insert" ON public.cloud_backups;
CREATE POLICY "cloud_backups_insert"
  ON public.cloud_backups FOR INSERT TO anon, authenticated
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "cloud_backups_delete" ON public.cloud_backups;
CREATE POLICY "cloud_backups_delete"
  ON public.cloud_backups FOR DELETE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

NOTIFY pgrst, 'reload schema';