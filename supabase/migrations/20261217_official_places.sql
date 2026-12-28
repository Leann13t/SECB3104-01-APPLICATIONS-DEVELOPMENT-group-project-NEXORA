-- =============================================================================
-- LoraGuide: more official attractions from the LoraGuide Team
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run,
-- after 20261210_real_user_data.sql and 20261214_ai_review.sql.
-- Safe to run again: a place is skipped if one with the same title exists.
--
-- These rows are shared with everyone: they are approved, owned by no user
-- (user_id is null) and credited to "LoraGuide Team". Every user, logged in
-- or guest, sees them on Home and the Map, next to approved user posts.
-- GPS points are close to each place; fine-tune them in the Table Editor
-- if a pin sits slightly off. Photos can be added later in image_url.
-- =============================================================================

insert into public.discoveries
  (title, category, location, description, latitude, longitude, contributor,
   cultural_significance, is_approved, user_id)
select v.title, v.category, v.location, v.description, v.latitude, v.longitude,
       'LoraGuide Team', v.cultural_significance, true, null
from (values
  -- ---------------------------------------------------------------- Johor
  ('Sultan Abu Bakar State Mosque', 'heritage',
   'Jalan Gertak Merah, Johor Bahru, Johor, Malaysia',
   'Hilltop mosque completed in 1900 that blends Victorian and Moorish architecture, with four minarets shaped like British clock towers and a view across the Straits of Johor.',
   1.4572, 103.7516,
   'Built by Sultan Abu Bakar, the father of modern Johor, it shows how the state mixed Malay Islamic tradition with colonial-era design.'),
  ('Royal Abu Bakar Museum (Istana Besar)', 'heritage',
   'Jalan Ibrahim, Johor Bahru, Johor, Malaysia',
   'The former Grand Palace of the Johor sultanate, set in landscaped gardens by the sea, displaying royal regalia, ceremonial costumes and gifts from foreign courts.',
   1.4578, 103.7560,
   'The palace has hosted royal coronations and state ceremonies since 1866 and keeps the history of the Johor royal family.'),
  ('Johor Bahru Old Chinese Temple', 'heritage',
   'Jalan Trus, Johor Bahru, Johor, Malaysia',
   'Small but richly decorated temple from the 1870s, home to the five deities of the Chinese clans that founded early Johor Bahru.',
   1.4620, 103.7639,
   'It unites the Teochew, Hokkien, Hakka, Cantonese and Hainanese communities and starts the yearly Chingay parade, a national heritage event.'),
  ('Arulmigu Sri Rajakaliamman Glass Temple', 'heritage',
   'Jalan Tun Abdul Razak, Johor Bahru, Johor, Malaysia',
   'Hindu temple whose walls, pillars and ceiling are covered with hundreds of thousands of pieces of coloured glass and mirror mosaic.',
   1.4704, 103.7577,
   'A unique piece of Malaysian Indian craftsmanship that welcomes visitors of every faith.'),
  ('Sultan Ibrahim Building', 'heritage',
   'Bukit Timbalan, Johor Bahru, Johor, Malaysia',
   'Grand 1940 government building on Bukit Timbalan with a 64-metre tower, mixing British colonial and Saracenic styles.',
   1.4586, 103.7618,
   'Once the seat of the Johor state government and a lookout post during the Second World War.'),
  ('Hiap Joo Bakery & Biscuit Factory', 'food',
   'Jalan Tan Hiok Nee, Johor Bahru, Johor, Malaysia',
   'Family bakery running since 1919 that still bakes its famous banana cake and coconut buns in a charcoal-fired wood oven.',
   1.4629, 103.7620,
   'One of the oldest working bakeries in Johor Bahru, keeping a traditional Hainanese baking method alive.'),
  ('Kam Long Ah Zai Curry Fish Head', 'food',
   'Jalan Wong Ah Fook, Johor Bahru, Johor, Malaysia',
   'Busy coffee-shop stall known for its rich, tangy curry fish head with tofu puffs, long beans and eggplant.',
   1.4619, 103.7643,
   'A taste of Johor Bahru''s Chinese-Malaysian curry tradition that draws long queues every lunchtime.'),
  ('Kluang Rail Coffee', 'food',
   'Kluang Railway Station, Kluang, Johor, Malaysia',
   'Old-style coffee shop on the railway platform, open since 1938, serving charcoal-toasted kaya bread, half-boiled eggs and strong kopi.',
   2.0323, 103.3189,
   'A favourite stop for travellers for over 80 years and a symbol of Malaysian kopitiam culture.'),
  -- ---------------------------------------------------------- Sarawak
  ('Borneo Cultures Museum', 'heritage',
   'Jalan Tun Abang Haji Openg, Kuching, Sarawak, Malaysia',
   'Five-storey museum whose design is inspired by Orang Ulu motifs, showing the art, crafts and traditions of Sarawak''s many ethnic groups.',
   1.5545, 110.3440,
   'It carries on the collection of the Sarawak Museum, started in 1891, one of the oldest museums in Borneo.'),
  ('Tua Pek Kong Temple Kuching', 'heritage',
   'Jalan Padungan, Kuching, Sarawak, Malaysia',
   'Colourful riverside temple, thought to be the oldest Chinese temple in Kuching, facing the Sarawak River.',
   1.5577, 110.3470,
   'A centre of the Chinese community''s festivals in Kuching, including the Wang Kang ceremony.'),
  ('Fort Margherita', 'heritage',
   'Kampung Boyan, Kuching, Sarawak, Malaysia',
   'White fort built in 1879 by Rajah Charles Brooke on the north bank of the Sarawak River, reached by a short sampan ride.',
   1.5612, 110.3489,
   'Named after Ranee Margaret Brooke, it recalls the century of White Rajah rule in Sarawak.'),
  ('Main Bazaar Handicraft Shops', 'crafts',
   'Main Bazaar, Kuching, Sarawak, Malaysia',
   'Row of old shophouses along the waterfront selling pua kumbu textiles, beadwork, rattan baskets, wood carvings and pottery.',
   1.5583, 110.3460,
   'The oldest street in Kuching and the best place to see crafts made by Iban, Bidayuh and Orang Ulu artisans.'),
  ('Choon Hui Cafe Sarawak Laksa', 'food',
   'Jalan Ban Hock, Kuching, Sarawak, Malaysia',
   'Old coffee shop famous for Sarawak laksa: rice vermicelli in a spicy sambal and coconut broth with prawns, omelette strips and chicken.',
   1.5530, 110.3540,
   'Sarawak laksa is the state''s best-loved breakfast and a symbol of Kuching''s food heritage.'),
  ('Sarawak Cultural Village', 'heritage',
   'Pantai Damai, Santubong, Kuching, Sarawak, Malaysia',
   'Living museum at the foot of Mount Santubong with traditional longhouses and houses of the Iban, Bidayuh, Orang Ulu, Melanau, Malay and Chinese communities.',
   1.7440, 110.3165,
   'Craftspeople demonstrate weaving, carving and music here, and it hosts the yearly Rainforest World Music Festival.')
) as v(title, category, location, description, latitude, longitude, cultural_significance)
where not exists (select 1 from public.discoveries d where d.title = v.title);
