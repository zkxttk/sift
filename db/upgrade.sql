-- Run from db/ in the original SIFT schema after stopping the old application.
-- Adds no business rows and never recreates existing tables. DDL auto-commits.
SET NAMES utf8mb4;
SET @idx_sql=IF(EXISTS(SELECT 1 FROM information_schema.statistics
 WHERE table_schema=DATABASE() AND table_name='judge_job' AND index_name='idx_job_claim'),
 'DO 0','ALTER TABLE judge_job ADD INDEX idx_job_claim(status,queued_at,submit_id)');
PREPARE add_index FROM @idx_sql;
EXECUTE add_index;
DEALLOCATE PREPARE add_index;
SOURCE 02_views_extra.sql
SOURCE 03_procedures.sql
SOURCE 04_triggers.sql
