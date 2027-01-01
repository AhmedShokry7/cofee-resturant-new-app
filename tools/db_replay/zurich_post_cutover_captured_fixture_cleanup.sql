-- Remove only the two synthetic design rows inserted by the captured-state
-- Zurich fixture after their migration precondition has been exercised.
delete from core.app_settings
 where (key = 'app_design_draft'
        and description = 'Captured pre-cutover design draft')
    or (key = 'app_design_published'
        and description = 'Captured pre-cutover published design');
