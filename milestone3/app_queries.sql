-- Every query the app (app.py) sends to the database, in the same order as the sidebar menu

-- What this file is:
--   1. The SQL of each feature copied out of app.py so it can be run and shown on its own
--   2. Each %s is replaced by an example value from the data (the app fills them in from what the user picks)
--   3. The pieces app.py adds with f-strings (PRICE, LISTING_COLUMNS etc) are written out in full

-- The app doesn't read this file -> app.py has its own copy of each query
-- so if a query changes in app.py it has to be changed here too

-- Run using: MySQL Workbench connected to Aiven (or any MySQL client), one query at a time or the whole file
-- The INSERTs are inside a transaction that ends with ROLLBACK, so running the file doesn't change any data

USE properties;


-- Reused pieces from the top of app.py
-- PRICE           = (p.down_payment + p.remaining_amount)
-- PRICE_PER_SQM   = ((p.down_payment + p.remaining_amount) / p.area_sqm)
-- LISTING_COLUMNS = the 11 columns shown for each listing (Ref, Project, Type etc)
-- LISTINGS_FROM   = FROM property p LEFT JOIN development d ON d.development_id = p.development_id


-- Lists for the dropdowns (the load_ functions in app.py)

-- load_areas(): every area, for the focus-area picker when registering
SELECT area_name FROM location ORDER BY area_name;

-- load_developments(): every project with its area, for the project pickers
SELECT development_id, project_name, area_name FROM development ORDER BY project_name;

-- load_types(): every property type with its number of listings
SELECT type, COUNT(*) AS listings FROM property GROUP BY type ORDER BY listings DESC;

-- load_listing_areas(): every area that has listings, with its number of listings
SELECT area_name, COUNT(*) AS listings FROM property GROUP BY area_name ORDER BY listings DESC;

-- load_amenities(): every amenity with its number of listings
-- HAVING COUNT(*) > 1 leaves out the 2 bits of description that ended up in the amenities list
SELECT amenity, COUNT(*) AS listings
FROM property_amenity
GROUP BY amenity
HAVING COUNT(*) > 1
ORDER BY listings DESC;


-- 1 and 2. Register a user and add a review
-- Both are in one transaction that is rolled back at the end, so the example user and review aren't saved
-- -> in the app, registering is its own transaction (run_changes in db.py) and the review is committed on its own (run_change)

START TRANSACTION;

-- Register: the user first, then one row per focus area (the foreign key needs the user to exist first)
INSERT INTO app_user (email, username, gender, birthdate) VALUES ('demo_user@example.com', 'demo_user', 'Female', '2004-05-14');
INSERT INTO user_focuses_location (email, area_name) VALUES ('demo_user@example.com', 'التجمع الخامس');
INSERT INTO user_focuses_location (email, area_name) VALUES ('demo_user@example.com', 'الشيخ زايد');

-- Read the new user back through v_user to show the age the database worked out
SELECT username, age FROM v_user WHERE email = 'demo_user@example.com';

-- Add a review: check the email is registered first
SELECT username FROM app_user WHERE email = 'demo_user@example.com';

-- Then save the review (4546 is Capital Gardens in العاصمة الإدارية الجديدة)
INSERT INTO review (rating, review_text, development_id, email) VALUES (8, 'Great location, good value', 4546, 'demo_user@example.com');

-- Undo all of the above (COMMIT here would save it instead)
ROLLBACK;


-- 3. View reviews of a project (4546 = Capital Gardens)

-- The projects that have reviews, for the "only list projects that have reviews" checkbox
SELECT DISTINCT development_id FROM review;

-- The project's developer and area, plus its review count and average rating
-- LEFT JOIN so a project with no reviews still comes back (with 0 reviews)
SELECT d.project_name, d.area_name, d.developer_name,
       COUNT(r.review_id) AS reviews,
       ROUND(AVG(r.rating), 1) AS avg_rating
FROM development d
LEFT JOIN review r ON r.development_id = d.development_id
WHERE d.development_id = 4546
GROUP BY d.development_id;

-- The reviews themselves, newest first, with the username and not the email
SELECT u.username, r.rating, r.review_text, r.posted_at
FROM review r
JOIN app_user u ON u.email = r.email
WHERE r.development_id = 4546
ORDER BY r.posted_at DESC;


-- 4. Top 10 projects by property type (شقة = apartment)

-- Highest resale inventory = the most listings of this type
SELECT d.project_name AS `Project`, d.area_name AS `Area`, d.developer_name AS `Developer`,
       COUNT(*) AS `Listings`
FROM property p
JOIN development d ON d.development_id = p.development_id
WHERE p.type = 'شقة'
GROUP BY d.development_id
ORDER BY `Listings` DESC, d.project_name
LIMIT 10;

-- Highest resale amount = the total price of the project's listings of this type
SELECT d.project_name AS `Project`, d.area_name AS `Area`, d.developer_name AS `Developer`,
       SUM((p.down_payment + p.remaining_amount)) AS `Resale amount (EGP)`,
       COUNT(*) AS `Listings`
FROM property p
JOIN development d ON d.development_id = p.development_id
WHERE p.type = 'شقة'
GROUP BY d.development_id
ORDER BY `Resale amount (EGP)` DESC, d.project_name
LIMIT 10;

-- Highest gain over market value = the highest average gain per listing
-- HAVING COUNT(*) >= 3 is the "Minimum listings per project" control on the page (3 by default)
SELECT d.project_name AS `Project`, d.area_name AS `Area`, d.developer_name AS `Developer`,
       ROUND(AVG(p.gain_amount)) AS `Avg gain (EGP)`,
       COUNT(*) AS `Listings with a market price`
FROM property p
JOIN development d ON d.development_id = p.development_id
WHERE p.type = 'شقة' AND p.gain_amount IS NOT NULL
GROUP BY d.development_id
HAVING COUNT(*) >= 3
ORDER BY `Avg gain (EGP)` DESC, d.project_name
LIMIT 10;


-- 5. Development details (40 = مدينتي, the project with the most listings)

-- The project's location and developer, plus its total number of listings
SELECT d.project_name, d.area_name, d.developer_name, COUNT(p.listing_ref) AS listings
FROM development d
LEFT JOIN property p ON p.development_id = d.development_id
WHERE d.development_id = 40
GROUP BY d.development_id;

-- Average price per m2 and number of listings for each unit type (type_summary in app.py)
SELECT p.type AS `Unit type`,
       COUNT(*) AS `Listings`,
       ROUND(AVG(((p.down_payment + p.remaining_amount) / p.area_sqm))) AS `Avg price / m² (EGP)`
FROM property p
WHERE p.development_id = 40
GROUP BY p.type
ORDER BY `Listings` DESC;


-- 6. Properties in an area (التجمع الخامس)

-- Average price per m2 for each unit type (the same type_summary query, with an area instead of a project)
SELECT p.type AS `Unit type`,
       COUNT(*) AS `Listings`,
       ROUND(AVG(((p.down_payment + p.remaining_amount) / p.area_sqm))) AS `Avg price / m² (EGP)`
FROM property p
WHERE p.area_name = 'التجمع الخامس'
GROUP BY p.type
ORDER BY `Listings` DESC;

-- Every listing in the area, cheapest first
SELECT p.listing_ref AS `Ref`,
       d.project_name AS `Project`,
       p.type AS `Type`,
       p.area_sqm AS `Area (m²)`,
       p.bedrooms AS `Beds`,
       p.bathrooms AS `Baths`,
       (p.down_payment + p.remaining_amount) AS `Price (EGP)`,
       ROUND(((p.down_payment + p.remaining_amount) / p.area_sqm)) AS `Price / m² (EGP)`,
       p.down_payment AS `Down payment (EGP)`,
       p.contract_year AS `Contract year`,
       p.listing_url AS `Listing`
FROM property p
LEFT JOIN development d ON d.development_id = p.development_id
WHERE p.area_name = 'التجمع الخامس'
ORDER BY `Price (EGP)`;


-- 7. Search by area, price and amenities (التجمع الخامس, 5M to 10M, with a lift and 24 hour security)

-- The area's cheapest and most expensive listing, used as the starting price range
SELECT MIN((p.down_payment + p.remaining_amount)) AS low, MAX((p.down_payment + p.remaining_amount)) AS high
FROM property p
WHERE p.area_name = 'التجمع الخامس';

-- The listings in the area and price range that have ALL the picked amenities
-- The subquery finds the listings that have any of them, then HAVING COUNT(*) = 2 keeps the ones that have both
-- -> 2 is the number of amenities picked, the app adds one %s per amenity
SELECT p.listing_ref AS `Ref`,
       d.project_name AS `Project`,
       p.type AS `Type`,
       p.area_sqm AS `Area (m²)`,
       p.bedrooms AS `Beds`,
       p.bathrooms AS `Baths`,
       (p.down_payment + p.remaining_amount) AS `Price (EGP)`,
       ROUND(((p.down_payment + p.remaining_amount) / p.area_sqm)) AS `Price / m² (EGP)`,
       p.down_payment AS `Down payment (EGP)`,
       p.contract_year AS `Contract year`,
       p.listing_url AS `Listing`
FROM property p
LEFT JOIN development d ON d.development_id = p.development_id
WHERE p.area_name = 'التجمع الخامس' AND (p.down_payment + p.remaining_amount) BETWEEN 5000000 AND 10000000
  AND p.listing_ref IN (
      SELECT pa.listing_ref
      FROM property_amenity pa
      WHERE pa.amenity IN ('مصعد', 'أمن 24 ساعة')
      GROUP BY pa.listing_ref
      HAVING COUNT(*) = 2
  )
ORDER BY `Price (EGP)`;


-- 8. Top 5 developers

SELECT d.developer_name AS `Developer`,
       COUNT(*) AS `Listings`,
       ROUND(AVG(((p.down_payment + p.remaining_amount) / p.area_sqm))) AS `Avg price / m² (EGP)`,
       ROUND(AVG(p.down_payment)) AS `Avg down payment (EGP)`,
       ROUND(AVG(p.gain_amount)) AS `Avg gain (EGP)`
FROM property p
JOIN development d ON d.development_id = p.development_id
WHERE d.developer_name IS NOT NULL
GROUP BY d.developer_name
ORDER BY `Listings` DESC, d.developer_name
LIMIT 5;


-- 9. Properties by area, type and contract year (الساحل الشمالي, شاليه = chalet, 2024)

-- The contract years that appear in the data, for the year dropdown
SELECT DISTINCT contract_year FROM property WHERE contract_year IS NOT NULL ORDER BY contract_year DESC;

-- The listings that match all 3 filters
-- In the app each filter is optional -> a filter left empty is left out of the WHERE, and with no filters there's no WHERE at all
SELECT p.listing_ref AS `Ref`,
       d.project_name AS `Project`,
       p.type AS `Type`,
       p.area_sqm AS `Area (m²)`,
       p.bedrooms AS `Beds`,
       p.bathrooms AS `Baths`,
       (p.down_payment + p.remaining_amount) AS `Price (EGP)`,
       ROUND(((p.down_payment + p.remaining_amount) / p.area_sqm)) AS `Price / m² (EGP)`,
       p.down_payment AS `Down payment (EGP)`,
       p.contract_year AS `Contract year`,
       p.listing_url AS `Listing`
FROM property p
LEFT JOIN development d ON d.development_id = p.development_id
WHERE p.area_name = 'الساحل الشمالي' AND p.type = 'شاليه' AND p.contract_year = 2024
ORDER BY p.area_name, p.type, p.contract_year DESC, `Price (EGP)`;


-- 10. Averages by area and development project (التجمع الخامس)
-- In the app the area is optional -> with no area picked the WHERE line is left out and every area is shown

SELECT p.area_name AS `Area`,
       d.project_name AS `Project`,
       COUNT(*) AS `Properties`,
       ROUND(AVG(p.installment_amount)) AS `Avg installment (EGP)`,
       ROUND(AVG(p.down_payment)) AS `Avg down payment (EGP)`,
       ROUND(AVG((p.market_price - (p.down_payment + p.remaining_amount)) / NULLIF(p.market_price, 0) * 100), 1) AS `Avg discount over market (%)`,
       ROUND(AVG(YEAR(CURDATE()) - p.contract_year), 1) AS `Avg contract age (years)`,
       ROUND(AVG(p.market_price)) AS `Avg market price (EGP)`
FROM property p
LEFT JOIN development d ON d.development_id = p.development_id
WHERE p.area_name = 'التجمع الخامس'
GROUP BY p.area_name, d.development_id, d.project_name
ORDER BY p.area_name, `Properties` DESC, d.project_name;
