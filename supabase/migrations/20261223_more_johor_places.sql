-- =============================================================================
-- LoraGuide: more official Johor attractions, across every category
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run,
-- after 20261210_real_user_data.sql, 20261214_ai_review.sql and
-- 20261217_official_places.sql. Safe to run again: a place is skipped if one
-- with the same title already exists.
--
-- Shared with everyone: approved, owned by no user (user_id is null) and
-- credited to "LoraGuide Team", so every explorer sees them on Home and the
-- Map. GPS pins are close to each place but approximate; adjust any pin in
-- the Table Editor if it sits slightly off. Photos can be added in image_url.
-- =============================================================================

insert into public.discoveries
  (title, category, location, description, latitude, longitude, contributor,
   cultural_significance, is_approved, user_id)
select v.title, v.category, v.location, v.description, v.latitude, v.longitude,
       'LoraGuide Team', v.cultural_significance, true, null
from (values
  -- ------------------------------------------------------------------ Food
  ('Muar Mee Bandung & Otak-Otak', 'food',
   'Muar town centre, Muar, Johor, Malaysia',
   'Muar''s two signature dishes: mee bandung, yellow noodles in a thick beef and prawn gravy topped with an egg, and otak-otak, spiced fish paste grilled in coconut leaves.',
   2.0453, 102.5689,
   'Both dishes grew out of Muar''s Malay and Peranakan kitchens and draw food lovers from across Malaysia and Singapore.'),
  ('Pontian Wantan Mee', 'food',
   'Pontian Kecil, Pontian, Johor, Malaysia',
   'Springy egg noodles tossed in a sweet-savoury dark sauce, served with char siu and dumplings, in the style made famous in Pontian.',
   1.4870, 103.3900,
   'Pontian wantan mee is one of Johor''s best-known noodle styles, with family recipes handed down for generations.'),
  ('Kukup Floating Seafood Village', 'food',
   'Kukup Laut, Pontian, Johor, Malaysia',
   'Fishing village built on stilts over the water, with seafood restaurants serving chilli crab, steamed fish and fresh shellfish.',
   1.3260, 103.4420,
   'A living Chinese fishing settlement where houses, jetties and kelong fish farms stand over the sea.'),
  -- -------------------------------------------------------------- Heritage
  ('Johor Bahru Chinese Heritage Museum', 'heritage',
   'Jalan Ibrahim, Johor Bahru, Johor, Malaysia',
   'Four-storey museum in a restored shophouse telling the story of Chinese pioneers in Johor, from gambier and pepper farming to the clan associations.',
   1.4631, 103.7625,
   'It records how the Kangchu system and Chinese settlers helped build early Johor Bahru.'),
  ('Kota Johor Lama Fort', 'heritage',
   'Kampung Johor Lama, Kota Tinggi, Johor, Malaysia',
   'Remains of a 16th-century earth fort on the bank of the Johor River, once the royal capital of the Johor-Riau sultanate.',
   1.5690, 104.0130,
   'The fort was the heart of the sultanate after the fall of Melaka and was besieged by the Portuguese and the Acehnese.'),
  ('Tomb of Sultan Mahmud Mangkat Dijulang', 'heritage',
   'Kampung Makam, Kota Tinggi, Johor, Malaysia',
   'Royal tomb of Sultan Mahmud Shah II, the last sultan of the Melaka-Johor line, set in a quiet village by the Johor River.',
   1.7420, 103.8960,
   'The sultan''s death in 1699 while being carried on a royal litter gave him the name "Mangkat Dijulang" and ended the Melaka royal line.'),
  ('Sultan Ibrahim Jamek Mosque, Muar', 'heritage',
   'Jalan Petri, Muar, Johor, Malaysia',
   'Riverside mosque completed in 1930, mixing Malay, Moorish and colonial styles with a tall minaret beside the Muar River.',
   2.0518, 102.5632,
   'A landmark of Muar, the royal town of Johor, and one of the state''s finest pre-war mosques.'),
  ('Batu Pahat Dataran Penggaram', 'heritage',
   'Jalan Rahmat, Batu Pahat, Johor, Malaysia',
   'Town square in old Batu Pahat with its landmark clock tower, surrounded by pre-war shophouses and coffee shops.',
   1.8500, 102.9330,
   'Penggaram, the old name of Batu Pahat, recalls the town''s early salt-making trade.'),
  -- ---------------------------------------------------------------- Murals
  ('Jalan Dhoby Heritage Murals', 'murals',
   'Jalan Dhoby, Johor Bahru, Johor, Malaysia',
   'Colourful murals in the old Johor Bahru heritage quarter showing trishaw riders, traditional trades and daily life in the old town.',
   1.4627, 103.7629,
   'The paintings bring back memories of the washermen (dhoby) and small trades that gave the street its name.'),
  ('Muar Old Town Murals', 'murals',
   'Jalan Maharani, Muar, Johor, Malaysia',
   'Wall paintings scattered around Muar''s old town showing local food, river life and playful scenes from the royal town.',
   2.0475, 102.5665,
   'The murals celebrate Muar''s identity as Bandar Maharani, the royal town of Johor.'),
  -- ---------------------------------------------------------------- Crafts
  ('Muar Furniture & Woodcraft Centres', 'crafts',
   'Bakri, Muar, Johor, Malaysia',
   'Workshops and showrooms around Muar where craftsmen carve, join and finish wooden furniture by hand and machine.',
   2.0520, 102.6370,
   'Muar is known as Malaysia''s furniture town, with woodworking skills passed down through family businesses.'),
  ('Johor Art Gallery (Galeri Seni Johor)', 'crafts',
   'Jalan Petrie, Johor Bahru, Johor, Malaysia',
   'Gallery in a heritage building showing paintings, batik, textiles and handicrafts by Johor artists, with changing exhibitions.',
   1.4653, 103.7585,
   'It supports local artists and keeps Johor''s traditional crafts such as batik and songket visible to new audiences.'),
  -- ----------------------------------------------------------------- Other
  ('Zoo Johor', 'other',
   'Jalan Gertak Merah, Johor Bahru, Johor, Malaysia',
   'One of the oldest zoos in Malaysia, opened in 1928 as the Sultan''s private animal garden next to the Istana Besar grounds.',
   1.4596, 103.7540,
   'Built by Sultan Ibrahim of Johor, it was later opened to the public and remains a family favourite.'),
  ('Tanjung Piai National Park', 'other',
   'Tanjung Piai, Pontian, Johor, Malaysia',
   'Mangrove park with boardwalks leading to the southernmost tip of mainland Asia, with views of passing ships.',
   1.2667, 103.5110,
   'A protected Ramsar wetland where local fishing communities have lived with the mangroves for generations.'),
  ('Kota Tinggi Waterfalls', 'other',
   'Lombong, Kota Tinggi, Johor, Malaysia',
   'Cascading waterfalls at the foot of Gunung Muntahak with cool pools for a swim and chalets nearby.',
   1.8340, 103.8380,
   'A popular retreat for Johor families since colonial times, close to the old royal town of Kota Tinggi.'),
  ('Danga Bay Waterfront', 'other',
   'Danga Bay, Johor Bahru, Johor, Malaysia',
   'Seaside promenade along the Straits of Johor, popular for evening walks, sunset views and local food stalls.',
   1.4728, 103.7208,
   'A gathering place for Johor Bahru families, especially during festivals and weekends.')
) as v(title, category, location, description, latitude, longitude, cultural_significance)
where not exists (select 1 from public.discoveries d where d.title = v.title);
