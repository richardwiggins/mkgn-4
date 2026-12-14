# MK Geek Night

Craft CMS 3 site serving mkgeeknight.co.uk. Read `README.md` first: it covers the folder layout, local setup, the front-end build, copying live content down, deploying and known issues.

## Writing

- UK English, sentence case headings, Oxford comma, and no em or en dashes as punctuation. This applies to docs, commit messages and code comments.

## Local environment

- Craft 3.9 needs PHP 8.2 or older. Homebrew's `php` is 8.5 and won't work. Call MAMP's PHP and Composer by full path, for example `/Applications/MAMP/bin/php/php8.2.35/bin/php craft …`. Check which versions exist in `/Applications/MAMP/bin/php/` before assuming one.
- MAMP's MySQL is socket only. Use `--socket=/Applications/MAMP/tmp/mysql/mysql.sock` with the `mysql` client; `craft/.env` uses `DB_DSN`.
- The local database is a copy of live, including its mail settings, so Freeform forms submitted locally can email real people.

## The server

- Reached with `ssh mkgn`. The Craft project is the home folder and `public_html` is the web root. PHP there is 7.4, Composer is 1.10 and the database is MariaDB.
- The same server hosts the user's other sites, each as its own cPanel user with its own alias (`allflows`, `protospace`, `pooleyvillecity`, `pooleyville`, `faraday`). Only use `mkgn` from this project.
- Deploy with `./deploy.sh` from `Reverted-Nav`. Preview with `./deploy.sh --dry-run` first.

### Rules

- **Ask the user before any command that changes the server**: `./deploy.sh`, `php craft up`, `composer install`, or anything that writes files or the database. Read-only checks (`ls`, `cat`, `php craft project-config/diff`) and `./deploy.sh --dry-run` are fine.
- **Never edit files on the server.** Change them here and deploy. That includes short-link redirects in `craft/web/.htaccess`. If live has changed outside git, bring the change into git before deploying.
- **Check the project config before deploying it.** Live allows admin changes, so compare with `ssh mkgn 'php craft project-config/diff'` if `craft/config/project/` has changed. Items with the same handle but a different UID would be deleted and recreated, losing their content.
- **Never update Craft or plugins on live.** Update locally and deploy the composer files and project config.
- Never commit `.env`, `license.key`, database dumps, or anything from `uploads`.

## Changing the site

- Sections, fields and plugin settings are project config in `craft/config/project/`. Change them in the local control panel, then commit the YAML. `craft up` applies it on live.
- Commit compiled CSS and JS with the source change that produced them.
