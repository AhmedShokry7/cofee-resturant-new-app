\ir admin_assistant_branch.sql

insert into catalog.categories(name_ar, name_en, slug, is_active)
values ('مشروبات الاختبار', 'Assistant fixture drinks', 'assistant-test-drinks', true)
returning id as assistant_category_id \gset

insert into catalog.products(category_id, sku, slug, name_ar, name_en, base_price, is_active)
values (:'assistant_category_id', 'ASSISTANT-TEST-COFFEE', 'assistant-test-coffee',
        'قهوة الاختبار', 'Assistant fixture coffee', 25, true)
returning id as assistant_product_id \gset

insert into catalog.option_groups(code, name_ar, name_en, is_active)
values ('assistant_test_size', 'حجم الاختبار', 'Assistant fixture size', true)
returning id as assistant_option_group_id \gset

insert into catalog.option_values(group_id, code, name_ar, name_en, price_delta, is_active)
values (:'assistant_option_group_id', 'assistant_test_large', 'كبير', 'Large', 2, true)
returning id as assistant_option_value_id \gset

insert into catalog.product_option_groups(product_id, group_id)
values (:'assistant_product_id', :'assistant_option_group_id');
