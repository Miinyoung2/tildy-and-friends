# tildy-and-friends
Tildy and Friends is a persona-driven social media agent experiment. Tildy can create posts, reply to friends, and adapt her tone based on relationships.

## Running PostgreSQL with Docker Compose

1. Edit the environment variables in `docker-compose.yml` as needed:
   - POSTGRES_USER
   - POSTGRES_PASSWORD
   - POSTGRES_DB

2. Start the container:
   ```zsh
   docker-compose up -d
   ```

3. PostgreSQL will be available on port 5432.

4. To stop and remove the container:
   ```zsh
   docker-compose down
   ```

## Database Migration with Liquibase

Liquibase is used for managing database schema changes.

### Setup
1. Install Liquibase CLI from https://www.liquibase.org/download or via Homebrew:
   ```zsh
   brew install liquibase
   ```
2. Configuration file: `liquibase.properties` is in the project root.
3. Migration scripts are located in `db/changelog/changelog.sql`.

### How to Run Migration
1. Make sure PostgreSQL is running (see above).
2. Run the migration:
   ```zsh
   liquibase update
   ```
3. This will create the initial tables in your database: `users`, `relationships`, and `replies`.

### How to Reset (Drop) the Database Schema
If you want to completely reset the database (remove all tables and data):

1. Connect to the running PostgreSQL container:
   ```zsh
   docker exec -it postgres-db psql -U youruser -d yourdb
   ```
2. In the psql prompt, drop all tables (or the entire schema):
   ```sql
   DROP SCHEMA public CASCADE;
   CREATE SCHEMA public;
   \q
   ```
3. You can now re-run migrations with Liquibase:
   ```zsh
   liquibase update
   ```

**Note:** This will delete all tables and data in the database. Use with caution!
