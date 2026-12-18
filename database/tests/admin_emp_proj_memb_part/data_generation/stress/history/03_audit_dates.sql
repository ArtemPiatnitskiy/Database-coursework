-- Синтетические даты только нового стрессового набора, не изменение реального аудита.
UPDATE admin_assignment_audit
SET changed_at = timestamptz '2026-01-01 00:00:00+00'
                 + (audit_id - 1) * interval '1 minute';
