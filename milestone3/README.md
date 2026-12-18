# Milestone III: Application Layer

A Streamlit web app that works as an interface to the `properties` database, which was hosted on a remote MySQL server (Aiven), not on localhost.

**Status:** the app ran on Streamlit Community Cloud at https://resale-properties.streamlit.app/ until December 2026. It's offline now because Aiven retired its free MySQL plan and switched the database off. The [screenshots](../README.md#screenshots) show it, and it still runs on your own computer (see below).

Libraries: Streamlit (web interface), `mysql.connector` (talking to MySQL).

## How to run

To run it on your own computer, you need Python 3.11 or newer, a MySQL server with the database loaded and a `.env` file with its settings in the project folder (see "Running against a local database"). Then double-click the launcher:

- **Mac:** `milestone3/run_app.command` (if macOS blocks it the first time, right-click it, then Open, then Open)
- **Windows:** `milestone3/run_app.bat`

The first time, the launcher creates `.venv` and installs the libraries (a minute or two). After that it starts the app straight away, and the app opens in the browser at http://localhost:8501. Closing the launcher's window stops the app.

Or run the same steps by hand:

```bash
# one-time setup (from the project folder)
python3 -m venv .venv
.venv/bin/pip install -r milestone3/requirements.txt

# start the app, then open the link it prints (http://localhost:8501)
# the database settings are read from .env automatically (see "Running against a local database")
.venv/bin/streamlit run milestone3/app.py
```

### Running against a local database

With the Aiven server gone, load the latest dump into a MySQL 8 server on your own computer:

```bash
mysql -u root -p < milestone3/properties_dump.sql
```

`db.py` only makes encrypted connections and checks the server's certificate, so `DB_SSL_CA` has to point at the local server's CA certificate. MySQL creates one, `ca.pem`, in its data folder the first time it starts. With Homebrew on a Mac that's `/opt/homebrew/var/mysql/ca.pem`. The `.env` file then looks like this:

```bash
export DB_HOST=127.0.0.1
export DB_PORT=3306
export DB_USER=<a MySQL user that can read the properties database>
export DB_PASSWORD=<its password>
export DB_SSL_CA=/opt/homebrew/var/mysql/ca.pem
```

The screenshots in the main README were taken this way in December 2026.

## Files

| File | What it does |
|---|---|
| `app.py` | The web app: a sidebar menu with one page per feature |
| `db.py` | Connects to MySQL and runs queries for the app |
| `app_queries.sql` | Every query the app runs, in menu order, with example values in place of each `%s`, so they can be run on their own (e.g. in MySQL Workbench). The INSERTs are rolled back, so running it changes nothing. The app doesn't read this file, so a query changed in `app.py` has to be changed here too |
| `run_app.command` / `run_app.bat` | Double-click launchers for Mac / Windows that install the libraries the first time, then start the app |
| `merge_developers.py` | One-time fix that merged the different spellings of the top developers (see `ASSUMPTIONS.txt`). Runs as a dry run unless given `--apply` |
| `ca.pem` | Aiven's CA certificate, used to verify the encrypted connection |
| `requirements.txt` | The Python libraries the app needs |
| `ASSUMPTIONS.txt` | Every assumption made in this milestone (deliverable) |
| `properties_dump.sql` | Latest dump of the database, taken from Aiven (deliverable) |
| `screenshots/` | Screenshots of the app, shown in the main README now that the live app is offline |

## Connecting to the database

`db.py` reads the connection settings from the `.env` file in the project folder, so the password is never stored in the code. Settings that are already environment variables take priority over the file (this is how they are given on a hosting service such as Streamlit Cloud). All five are required. If any is missing, the app shows which one instead of trying to connect.

| Variable | Meaning |
|---|---|
| `DB_HOST` | Server address |
| `DB_PORT` | Server port |
| `DB_USER` | MySQL user |
| `DB_PASSWORD` | MySQL password |
| `DB_SSL_CA` | Path to the server's CA certificate, relative to the project folder or absolute (the app only makes encrypted connections) |

The app keeps a small pool of connections open and reuses them, because Streamlit reruns the script on every click. All values typed into the app are passed to MySQL as `%s` parameters, never pasted into the SQL text, to prevent SQL injection.

## Hosting on Aiven (until December 2026)

The database was hosted on a free Aiven MySQL 8.4 server until Aiven retired its free MySQL plan in December 2026. The rest of this section is kept as a record of how it was set up. Aiven only accepts encrypted connections, so the app checks the server against Aiven's CA certificate, `ca.pem`. The certificate is public (it only proves the server is really Aiven's), so it is committed. The password is not.

The connection settings live in a `.env` file in the project root, which git ignores:

```bash
export DB_HOST=<host from the Aiven Overview page>
export DB_PORT=<port from the Aiven Overview page>
export DB_USER=avnadmin
export DB_PASSWORD=<password from the Aiven Overview page>
export DB_SSL_CA=milestone3/ca.pem
```

The Milestone II dump was imported into Aiven with:

```bash
source .env
sed -E 's/DEFINER=`[^`]+`@`[^`]+`//' milestone2/properties_dump.sql | \
  mysql --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" --password="$DB_PASSWORD" \
        --ssl-ca="$DB_SSL_CA" --ssl-mode=VERIFY_CA --default-character-set=utf8mb4
```

`sed` removes `DEFINER=root@localhost` from the `v_user` view. mysqldump records that the view was created by `root@localhost`, but Aiven has no `root` user and does not let `avnadmin` create objects on another user's behalf, so the import would fail. Without it, the view belongs to `avnadmin`. The dump file itself is left unchanged.

After the import, every table had the same number of rows as its Milestone II CSV (e.g. 8,574 properties, 4,551 developments, 31,649 amenity rows).

### The `grader` user

To let someone run the app locally without the `avnadmin` password (which has full control of the database), there is a second MySQL user with only the permissions the app needs:

```sql
CREATE USER 'grader'@'%' IDENTIFIED BY '<password>';
GRANT SELECT ON properties.* TO 'grader'@'%';
GRANT INSERT ON properties.app_user TO 'grader'@'%';
GRANT INSERT ON properties.user_focuses_location TO 'grader'@'%';
GRANT INSERT ON properties.review TO 'grader'@'%';
```

It can read every table and register users and add reviews, but it can't change or delete anything. Its `.env` file is included with the submission, not in the repository. When tested, every page worked and `DELETE`, `UPDATE` and `DROP` were all refused (MySQL error 1142). The server is offline now, so this login no longer works.

## Deployment (until December 2026)

The app was deployed on Streamlit Community Cloud at https://resale-properties.streamlit.app/, so it could be used from any browser without installing anything. It's offline now that the Aiven database is gone, and this section is kept as a record of how it was set up.

| Setting | Value |
|---|---|
| Repository / branch | `FaridaRagheb05/database_project` (since renamed to `resale-properties-database`) / `main` |
| Main file path | `milestone3/app.py` |
| Python version | 3.11 |
| Libraries | Installed from `milestone3/requirements.txt` |

The five `DB_` settings are entered in the app's **Secrets** on Streamlit Cloud, not in the repository:

```toml
DB_HOST = "<host from the Aiven Overview page>"
DB_PORT = "<port>"
DB_USER = "avnadmin"
DB_PASSWORD = "<password>"
DB_SSL_CA = "milestone3/ca.pem"
```

Streamlit Cloud passed these to the app as environment variables, which `db.py` reads in the same way as the `.env` file locally. Every push to `main` redeployed the app automatically.

## Database dump

`properties_dump.sql` is the latest dump, taken from Aiven:

```bash
source .env
mysqldump --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" -p --ssl-ca="$DB_SSL_CA" --ssl-mode=VERIFY_CA \
  --databases properties --routines --triggers --default-character-set=utf8mb4 \
  --set-gtid-purged=OFF --single-transaction --no-tablespaces > milestone3/properties_dump.sql
sed -i '' -E 's/DEFINER=`[^`]+`@`[^`]+`//' milestone3/properties_dump.sql
```

- `--no-tablespaces` is needed because Aiven doesn't give `avnadmin` the permission to read tablespace information.
- `sed` removes `DEFINER=avnadmin@%` from the `v_user` view, so the dump can be imported on a server that has no `avnadmin` user (e.g. `mysql -u root -p < milestone3/properties_dump.sql`).

To check the dump, it was imported into a temporary database on Aiven: every table had the same row count as the live database and `v_user` worked. The temporary database was then deleted.

## Features

| Feature | Page | How it works |
|---|---|---|
| Register a user | Register a user | Inserts into `app_user` and one row per focus area into `user_focuses_location`, as one transaction (all saved or none). The age is read back from the `v_user` view |
| Add a new user review on a project | Add a review | Checks the email is registered, then inserts into `review` |
| View existing reviews of a project | View reviews of a project | Shows the project's developer and area, its review count and average rating (`COUNT` / `AVG` with a `LEFT JOIN`), and its reviews newest first |
| Top 10 projects with highest resale inventory, resale amount and gain over market value by property type | Top 10 projects by property type | Pick a type to get three top-10 lists of projects (`GROUP BY` development): most listings (`COUNT`), highest total price (`SUM`) and highest average gain per listing (`AVG(gain_amount)`). The gain list only ranks projects with at least a chosen number of listings (`HAVING COUNT(*) >= n`, 3 by default) |
| Location of a development, with avg price / m² and number of listings for each unit type | Development details | Shows the project's area and developer, then `COUNT` and `AVG(price / area_sqm)` grouped by unit type |
| All properties in an area, with avg price / m² for each unit type | Properties in an area | The same per-type summary for the area, then every listing in it, cheapest first |
| Properties in an area in a price range with a set of amenities | Search by area, price and amenities | Filters by area and `price BETWEEN min AND max`. For amenities, a subquery on `property_amenity` with `GROUP BY listing_ref HAVING COUNT(*) = <number picked>` keeps only listings that have all of them |
| Top 5 developers by resale listings, with avg price / m², avg down payment and gain over market value | Top 5 developers | Joins property to development and groups by `developer_name`, ordered by `COUNT(*)` |
| All properties by area, property type and contract year | Properties by area, type and contract year | Three optional filters. Only the picked ones are added to the `WHERE` clause |
| Avg installment, avg down payment, number of properties, avg discount over market price, avg contract age and avg market price by area and development project | Averages by area and project | Groups by area and project. Discount is `(market_price − price) / market_price × 100` and contract age is `YEAR(CURDATE()) − contract_year`. An optional area filter narrows it to one area |

Price is `down_payment + remaining_amount` and price / m² is price ÷ `area_sqm` (see `ASSUMPTIONS.txt`). Listing tables link to each listing's page on AqarExit.

### Show SQL

The **Show SQL** switch in the sidebar (off by default) adds a "SQL used" box under every table and after every insert. It shows the query exactly as MySQL received it, with the values that were picked or typed already filled in. `db.py` saves each statement after running it (mysql-connector's `cursor.statement`), and `app.py` only lines it up for reading, so what's shown is always the query that really ran. Typed values appear quoted and escaped (e.g. `it's` becomes `'it\'s'`), which shows the `%s` parameters keeping them out of the SQL itself.

## Assumptions

All the assumptions for this milestone (hosting, users and reviews, and how terms like price per m² and gain over market value are calculated) are in [`ASSUMPTIONS.txt`](ASSUMPTIONS.txt).
