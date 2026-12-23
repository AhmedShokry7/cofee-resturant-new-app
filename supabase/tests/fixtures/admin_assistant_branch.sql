-- Include inside a rollback-only test transaction on isolated loopback PG.
-- Use generated IDs so the assignment can never alias an existing branch.
insert into core.brands(name_ar, name_en)
values ('علامة اختبار المساعد', 'Assistant fixture brand')
returning id as assistant_brand_id \gset

insert into core.branches(brand_id, code, name_ar, name_en, address, is_active)
values (:'assistant_brand_id', 'AI_TEST_01', 'فرع اختبار المساعد',
        'Assistant fixture branch', 'Test address', true)
returning id as assistant_branch_id \gset
