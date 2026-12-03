-- =============================================================================
-- Zusaid · Migration 0004 · Launch categories (founder-approved, 3 Dec 2026)
--
-- Pilot sectors: Fashion & beauty, Food & catering, Tech & digital services,
-- Agriculture & agro-processing. This is genuine reference data, not sample
-- data. Sub-categories are deliberately modest and can be extended by staff
-- (service_role) without a migration.
-- =============================================================================

with roots (slug, name, position) as (
  values
    ('fashion-beauty',        'Fashion & beauty',                1),
    ('food-catering',         'Food & catering',                 2),
    ('tech-digital-services', 'Tech & digital services',         3),
    ('agriculture-agro',      'Agriculture & agro-processing',   4)
)
insert into public.categories (slug, name, position)
select slug, name, position from roots
on conflict (slug) do nothing;

with subs (parent_slug, slug, name, position) as (
  values
    ('fashion-beauty', 'tailoring-clothing',   'Tailoring & clothing',     1),
    ('fashion-beauty', 'textiles-fabrics',     'Textiles & fabrics',       2),
    ('fashion-beauty', 'cosmetics-skincare',   'Cosmetics & skincare',     3),
    ('fashion-beauty', 'salons-barbers',       'Salons & barbers',         4),
    ('food-catering',  'restaurants-eateries', 'Restaurants & eateries',   1),
    ('food-catering',  'catering-events',      'Catering & events',        2),
    ('food-catering',  'bakery-confectionery', 'Bakery & confectionery',   3),
    ('food-catering',  'food-vendors',         'Food vendors & packaged food', 4),
    ('tech-digital-services', 'software-apps',        'Software & apps',          1),
    ('tech-digital-services', 'design-branding',      'Design & branding',        2),
    ('tech-digital-services', 'digital-marketing',    'Digital marketing',        3),
    ('tech-digital-services', 'it-support-hardware',  'IT support & hardware',    4),
    ('agriculture-agro', 'crop-farming',         'Crop farming',               1),
    ('agriculture-agro', 'livestock-poultry',    'Livestock & poultry',        2),
    ('agriculture-agro', 'agro-processing',      'Agro-processing',            3),
    ('agriculture-agro', 'inputs-equipment',     'Farm inputs & equipment',    4),
    ('agriculture-agro', 'produce-distribution', 'Produce distribution',       5)
)
insert into public.categories (parent_id, slug, name, position)
select p.id, s.slug, s.name, s.position
from subs s
join public.categories p on p.slug = s.parent_slug
on conflict (slug) do nothing;
