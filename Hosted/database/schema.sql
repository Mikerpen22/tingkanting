-- Everything the app's data job knows. Phones never read this: they get the files the job makes from it.

CREATE TABLE incidents (
  id TEXT PRIMARY KEY,
  company TEXT NOT NULL,
  organisation TEXT,
  date TEXT NOT NULL CHECK (date LIKE '____-__-__T__:__:__+08:00'),
  summary TEXT NOT NULL CHECK (length(summary) <= 60),
  exposed TEXT NOT NULL CHECK (json_type(exposed) = 'array'),
  denies_leak INTEGER NOT NULL CHECK (denies_leak IN (0, 1)),
  source TEXT NOT NULL CHECK (source LIKE 'https://%'),
  -- 1 when the owner wrote it by hand. No proposal changes it after that.
  final INTEGER NOT NULL DEFAULT 0 CHECK (final IN (0, 1))
) STRICT;

-- What the exchanges published. They only keep the latest day.
CREATE TABLE filings (
  id TEXT PRIMARY KEY,
  filed TEXT NOT NULL CHECK (filed LIKE '____-__-__'),
  company TEXT NOT NULL,
  original TEXT NOT NULL CHECK (json_valid(original))
) STRICT;
CREATE INDEX filings_by_day ON filings (filed);

-- Incidents and filings we got wrong. Adding an id here removes it from every phone.
CREATE TABLE withdrawals (
  id TEXT PRIMARY KEY,
  why TEXT NOT NULL,
  at TEXT NOT NULL DEFAULT (datetime('now'))
) STRICT;

-- What the morning task proposed, and what we decided: waiting, published, or why not. What it says never changes.
CREATE TABLE proposals (
  -- The day it came and the incident's id: 2026-12-24/ikea-20261111.
  name TEXT PRIMARY KEY,
  content TEXT NOT NULL,
  verdict TEXT NOT NULL,
  at TEXT NOT NULL DEFAULT (datetime('now'))
) STRICT;
-- A busy day has about four. More would keep the data job from finishing.
CREATE TRIGGER too_many_proposals AFTER INSERT ON proposals
WHEN (SELECT count(*) FROM proposals WHERE name LIKE substr(new.name, 1, 11) || '%') > 20 BEGIN
  SELECT RAISE(ABORT, 'No more than 20 proposals a day.');
END;

-- When the morning task last finished, quiet days too. One row. If it stays the same, the task has stopped.
CREATE TABLE last_check (at TEXT NOT NULL) STRICT;
INSERT INTO last_check VALUES (datetime('now'));

-- Every earlier version of an incident, so a mistake can be traced and undone.
CREATE TABLE history (
  at TEXT NOT NULL DEFAULT (datetime('now')),
  id TEXT NOT NULL,
  before TEXT NOT NULL
) STRICT;
CREATE TRIGGER incident_changed BEFORE UPDATE ON incidents BEGIN
  INSERT INTO history (id, before) VALUES (old.id, json_object('company', old.company, 'organisation', old.organisation,
    'date', old.date, 'summary', old.summary, 'exposed', json(old.exposed), 'denies_leak', old.denies_leak, 'source', old.source));
END;
CREATE TRIGGER incident_deleted BEFORE DELETE ON incidents BEGIN
  SELECT RAISE(ABORT, 'Incidents stay. To take one back, add it to withdrawals.');
END;
